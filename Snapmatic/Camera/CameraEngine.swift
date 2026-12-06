//
//  CameraEngine.swift
//  Snapmatic
//

import AVFoundation
import CoreImage
import UIKit

final class CameraEngine: NSObject, ObservableObject {
    let session = AVCaptureSession()

    @Published var isFront = true
    @Published var zoom: CGFloat = 1.0
    @Published var torchOn = false
    @Published var gridOn = false
    @Published var filterIndex = 0
    @Published var permissionDenied = false

    /// Called on the main thread with the filtered JPEG data of the shot.
    var onPhotoCaptured: ((Data) -> Void)?

    private let sessionQueue = DispatchQueue(label: "Snapmatic.SessionQueue")
    private let photoOutput = AVCapturePhotoOutput()
    private let ciContext = CIContext()
    private var currentInput: AVCaptureDeviceInput?
    private var inFlightPhoto = false

    // MARK: - Lifecycle

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            sessionQueue.async { self.reconfigure(running: false) }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted {
                    self.sessionQueue.async { self.reconfigure(running: false) }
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
            self.sessionQueue.async { self.reconfigure(running: true) }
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

    func takePhoto() {
        sessionQueue.async {
            guard !self.inFlightPhoto else { return }
            self.inFlightPhoto = true
            let settings = AVCapturePhotoSettings()
            settings.photoQualityPrioritization = .quality
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: - Configuration

    private func reconfigure(running: Bool) {
        do {
            session.beginConfiguration()
            session.sessionPreset = .photo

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

            if !session.outputs.contains(photoOutput) {
                guard session.canAddOutput(photoOutput) else {
                    throw CameraError.configurationFailed
                }
                session.addOutput(photoOutput)
            }

            if let connection = photoOutput.connection(with: .video) {
                if #available(iOS 17.0, *) {
                    if connection.isVideoRotationAngleSupported(90) {
                        connection.videoRotationAngle = 90
                    }
                } else if connection.isVideoOrientationSupported {
                    connection.videoOrientation = .portrait
                }
                if connection.isVideoMirroringSupported {
                    connection.isVideoMirrored = isFront
                }
            }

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

    private func applyTorch() {
        guard let device = currentInput?.device, device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = torchOn ? .on : .off
        device.unlockForConfiguration()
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

        let filtered = PhotoFilter.allCases[filterIndex].apply(to: raw)
        guard let cg = ciContext.createCGImage(filtered, from: filtered.extent) else { return }
        let jpeg = UIImage(cgImage: cg).jpegData(compressionQuality: 0.92) ?? Data()
        DispatchQueue.main.async { self.onPhotoCaptured?(jpeg) }
    }
}
