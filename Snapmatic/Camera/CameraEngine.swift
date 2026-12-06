//
//  CameraEngine.swift
//  Snapmatic
//

import AVFoundation
import CoreImage
import CoreVideo
import UIKit

final class CameraEngine: NSObject, ObservableObject {
    let session = AVCaptureSession()
    let previewFrames = CameraPreviewFrames()

    @Published var isFront = true
    @Published var zoom: CGFloat = 1.0
    @Published var torchOn = false
    @Published var gridOn = false
    @Published private(set) var filterIndex = 0
    @Published var permissionDenied = false
    @Published private(set) var isPreparingRecording = false
    @Published private(set) var isRecording = false
    @Published private(set) var recordingDuration: TimeInterval = 0

    /// Called on the main thread with filtered JPEG data or a completed video clip.
    var onPhotoCaptured: ((Data) -> Void)?
    var onVideoCaptured: ((URL, TimeInterval) -> Void)?

    private let sessionQueue = DispatchQueue(label: "Snapmatic.SessionQueue")
    private let videoQueue = DispatchQueue(label: "Snapmatic.VideoQueue")
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let ciContext = CIContext()
    private let filterLock = NSLock()
    private let recordingLock = NSLock()
    private var currentInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var inFlightPhoto = false
    private var selectedFilterIndex = 0
    private var lastPreviewFrameTime: TimeInterval = 0
    private var recordingRequestToken = UUID()
    private var recordingStartedAt: Date?
    private var recordingTimer: Timer?

    override init() {
        super.init()
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
    }

    // MARK: - Lifecycle

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            sessionQueue.async { self.reconfigure() }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted {
                    self.sessionQueue.async { self.reconfigure() }
                } else {
                    DispatchQueue.main.async { self.permissionDenied = true }
                }
            }
        default:
            permissionDenied = true
        }
    }

    // MARK: - Controls

    func flipCamera() {
        DispatchQueue.main.async {
            self.isFront.toggle()
            self.zoom = 1.0
            self.torchOn = false
            self.sessionQueue.async { self.reconfigure() }
        }
    }

    func toggleLight() {
        torchOn.toggle()
        sessionQueue.async { self.applyTorch() }
    }

    func setGrid(_ on: Bool) {
        gridOn = on
    }

    func setZoom(_ value: CGFloat) {
        zoom = min(5, max(1, value))
        let factor = zoom
        sessionQueue.async {
            guard let device = self.currentInput?.device else { return }
            try? device.lockForConfiguration()
            device.videoZoomFactor = factor
            device.unlockForConfiguration()
        }
    }

    func setFilterIndex(_ index: Int) {
        let count = PhotoFilter.allCases.count
        let safeIndex = (index % count + count) % count
        filterLock.lock()
        selectedFilterIndex = safeIndex
        filterLock.unlock()

        if Thread.isMainThread {
            filterIndex = safeIndex
        } else {
            DispatchQueue.main.async { self.filterIndex = safeIndex }
        }
    }

    func takePhoto() {
        sessionQueue.async {
            guard !self.inFlightPhoto else { return }
            self.inFlightPhoto = true
            let settings = AVCapturePhotoSettings()
            settings.photoQualityPrioritization = .quality
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func startRecording() {
        guard !isPreparingRecording, !isRecording else { return }
        isPreparingRecording = true
        let token = UUID()
        recordingLock.lock()
        recordingRequestToken = token
        recordingLock.unlock()

        let requestAndRecord: (Bool) -> Void = { [weak self] hasMicrophoneAccess in
            guard let self else { return }
            self.sessionQueue.async {
                guard self.isCurrentRecordingRequest(token) else { return }
                if hasMicrophoneAccess {
                    self.addAudioInputIfNeeded()
                }
                guard self.session.isRunning else {
                    DispatchQueue.main.async { self.isPreparingRecording = false }
                    return
                }
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("Snapmatic-\(UUID().uuidString)")
                    .appendingPathExtension("mov")
                self.movieOutput.startRecording(to: url, recordingDelegate: self)
            }
        }

        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            requestAndRecord(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                requestAndRecord(granted)
            }
        default:
            requestAndRecord(false)
        }
    }

    func stopRecording() {
        guard isPreparingRecording || isRecording else { return }
        recordingLock.lock()
        recordingRequestToken = UUID()
        recordingLock.unlock()
        isPreparingRecording = false
        sessionQueue.async {
            if self.movieOutput.isRecording {
                self.movieOutput.stopRecording()
            }
        }
    }

    // MARK: - Configuration

    private func reconfigure() {
        do {
            session.beginConfiguration()
            session.sessionPreset = .high

            if let input = currentInput {
                session.removeInput(input)
                currentInput = nil
            }

            guard let device = Self.bestDevice(position: isFront ? .front : .back) else {
                throw CameraError.configurationFailed
            }
            let input = try AVCaptureDeviceInput(device: device)
            guard session.canAddInput(input) else {
                throw CameraError.configurationFailed
            }
            session.addInput(input)
            currentInput = input

            for output in [photoOutput, videoOutput, movieOutput] where !session.outputs.contains(output) {
                guard session.canAddOutput(output) else {
                    throw CameraError.configurationFailed
                }
                session.addOutput(output)
            }

            applyPortraitOrientation(to: photoOutput.connection(with: .video), mirrored: isFront)
            applyPortraitOrientation(to: videoOutput.connection(with: .video), mirrored: isFront)
            applyPortraitOrientation(to: movieOutput.connection(with: .video), mirrored: isFront)

            try? device.lockForConfiguration()
            device.videoZoomFactor = max(1, zoom)
            device.unlockForConfiguration()

            session.commitConfiguration()

            if !session.isRunning {
                session.startRunning()
            }
            applyTorch()
        } catch {
            session.commitConfiguration()
            DispatchQueue.main.async { self.permissionDenied = true }
        }
    }

    private func applyPortraitOrientation(to connection: AVCaptureConnection?, mirrored: Bool) {
        guard let connection else { return }
        if #available(iOS 17.0, *) {
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        } else if connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = mirrored
        }
    }

    private func addAudioInputIfNeeded() {
        guard audioInput == nil,
              let device = AVCaptureDevice.default(for: .audio),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.beginConfiguration()
        session.addInput(input)
        audioInput = input
        session.commitConfiguration()
    }

    private func applyTorch() {
        guard let device = currentInput?.device, device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = torchOn ? .on : .off
        device.unlockForConfiguration()
    }

    private func selectedFilter() -> PhotoFilter {
        filterLock.lock()
        let index = selectedFilterIndex
        filterLock.unlock()
        return PhotoFilter.allCases[index]
    }

    private func isCurrentRecordingRequest(_ token: UUID) -> Bool {
        recordingLock.lock()
        defer { recordingLock.unlock() }
        return recordingRequestToken == token
    }

    private static func bestDevice(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? AVCaptureDevice.default(for: .video)
    }

    enum CameraError: Error {
        case configurationFailed
    }
}

// MARK: - Capture

extension CameraEngine: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        defer { inFlightPhoto = false }
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let raw = CIImage(data: data) else { return }

        let filtered = selectedFilter().apply(to: raw)
        guard let cg = ciContext.createCGImage(filtered, from: filtered.extent) else { return }
        let jpeg = UIImage(cgImage: cg).jpegData(compressionQuality: 0.92) ?? Data()
        DispatchQueue.main.async { self.onPhotoCaptured?(jpeg) }
    }
}

extension CameraEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastPreviewFrameTime >= 1.0 / 24.0,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastPreviewFrameTime = now

        let raw = CIImage(cvPixelBuffer: pixelBuffer)
        let filtered = selectedFilter().apply(to: raw)
        guard let cgImage = ciContext.createCGImage(filtered, from: filtered.extent) else { return }
        let image = UIImage(cgImage: cgImage)
        DispatchQueue.main.async { self.previewFrames.image = image }
    }
}

extension CameraEngine: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didStartRecordingTo fileURL: URL,
        from connections: [AVCaptureConnection]
    ) {
        DispatchQueue.main.async {
            self.isPreparingRecording = false
            self.isRecording = true
            self.recordingDuration = 0
            self.recordingStartedAt = Date()
            self.recordingTimer?.invalidate()
            self.recordingTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                guard let self, let startedAt = self.recordingStartedAt else { return }
                self.recordingDuration = Date().timeIntervalSince(startedAt)
            }
        }
    }

    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        let duration = output.recordedDuration.seconds
        DispatchQueue.main.async {
            self.recordingTimer?.invalidate()
            self.recordingTimer = nil
            self.recordingStartedAt = nil
            self.isPreparingRecording = false
            self.isRecording = false
            self.recordingDuration = max(0, duration)
            if error == nil {
                self.onVideoCaptured?(outputFileURL, duration)
            }
        }
    }
}
