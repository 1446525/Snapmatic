//
//  CameraScreen.swift
//  Snapmatic
//

import SwiftUI
import UIKit

struct CameraScreen: View {
    @ObservedObject var camera: CameraEngine
    @ObservedObject var store: PhotoStore
    @Binding var route: AppRoute

    @State private var poseIndex = 0
    @State private var expressionIndex = 0
    @State private var hint: String?
    @State private var flashOpacity: Double = 0
    @State private var originalBrightness: CGFloat = 0.5
    @State private var hintTask: Task<Void, Never>?

    private static let poses = ["CHILL", "PEACE", "FLEX", "POINT", "HEART", "THUMBS UP"]
    private static let expressions = ["NEUTRAL", "SMILE", "GRIN", "FROWN", "SHOCK", "WINK", "SMIRK"]
    private static let zoomSteps: [CGFloat] = [1, 2, 3, 5]

    var body: some View {
        GeometryReader { geo in
            let windowWidth = geo.size.width * 0.66
            let bandWidth = (geo.size.width - windowWidth) / 2

            ZStack {
                CameraPreview(session: camera.session, isFront: camera.isFront)
                    .ignoresSafeArea()

                HStack(spacing: 0) {
                    Rectangle().fill(.ultraThinMaterial).frame(width: bandWidth)
                    Color.clear
                    Rectangle().fill(.ultraThinMaterial).frame(width: bandWidth)
                }
                .ignoresSafeArea()

                if camera.gridOn && !camera.isFront {
                    GridOverlay(windowWidth: windowWidth)
                        .ignoresSafeArea()
                }

                CornerTicks()
                    .frame(width: windowWidth * 0.26, height: geo.size.height * 0.075)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.55)

                if let hint {
                    Text(hint)
                        .font(.system(size: 14, weight: .bold)).fontWidth(.condensed)
                        .kerning(1.8)
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.85), radius: 2, x: 0, y: 1)
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.86)
                }

                Color.white.opacity(flashOpacity)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                rail
                    .frame(width: geo.size.width, alignment: .trailing)
                    .padding(.trailing, geo.size.width * 0.035)
                    .allowsHitTesting(camera.permissionDenied == false)

                if camera.permissionDenied {
                    permissionDeniedView
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .onAppear {
            originalBrightness = UIScreen.main.brightness
            camera.onPhotoCaptured = { data in store.save(data) }
            camera.start()
        }
    }

    // MARK: - Rail

    private var rail: some View {
        VStack(alignment: .trailing, spacing: 20) {
            ForEach(rows) { RailRow(row: $0) }
        }
        .frame(maxHeight: .infinity, alignment: .center)
    }

    private var rows: [RailRowData] {
        var result: [RailRowData] = [
            RailRowData(title: "TAKE PHOTO", accessory: .keycap("R2")) { takePhoto() },
            RailRowData(
                title: camera.torchOn ? "LIGHT ON" : "LIGHT OFF",
                accessory: .keycap("L1")
            ) { toggleLight() },
        ]

        if camera.isFront {
            result += [
                RailRowData(title: "PARTNER POSE", accessory: .keycap("L3"), enabled: false),
                RailRowData(title: "REAR CAMERA", accessory: .keycap("R3")) { camera.flipCamera() },
                RailRowData(title: "POSE (\(poseIndex + 1)/\(Self.poses.count))", accessory: .dpad) {
                    cyclePose()
                },
                RailRowData(
                    title: "EXPRESSION (\(expressionIndex + 1)/\(Self.expressions.count))",
                    accessory: .dpad
                ) { cycleExpression() },
            ]
        } else {
            result += [
                RailRowData(
                    title: camera.gridOn ? "HIDE GRID" : "SHOW GRID",
                    accessory: .keycap("L3")
                ) {
                    camera.setGrid(!camera.gridOn)
                },
                RailRowData(title: "ZOOM \(String(format: "%.0f", camera.zoom))X", accessory: .dpad) {
                    cycleZoom()
                },
                RailRowData(
                    title: "FILTER \(PhotoFilter.allCases[camera.filterIndex].label)",
                    accessory: .dpad
                ) { cycleFilter() },
            ]
        }

        result += [
            RailRowData(
                title: "GALLERY (\(store.photos.count)/\(PhotoStore.capacity))",
                accessory: .triangle
            ) { route = .gallery },
            RailRowData(title: "EXIT", accessory: .circle) { route = .home },
        ]

        return result
    }

    // MARK: - Actions

    private func takePhoto() {
        camera.takePhoto()
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.easeOut(duration: 0.07)) { flashOpacity = 0.9 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
            withAnimation(.easeIn(duration: 0.3)) { flashOpacity = 0 }
        }
    }

    private func toggleLight() {
        camera.toggleLight()
        if camera.isFront {
            UIScreen.main.brightness = camera.torchOn ? 1.0 : originalBrightness
        }
    }

    private func cyclePose() {
        poseIndex = (poseIndex + 1) % Self.poses.count
        showHint("POSE: \(Self.poses[poseIndex])")
    }

    private func cycleExpression() {
        expressionIndex = (expressionIndex + 1) % Self.expressions.count
        showHint("EXPRESSION: \(Self.expressions[expressionIndex])")
    }

    private func cycleZoom() {
        let next = Self.zoomSteps.first { $0 > camera.zoom } ?? Self.zoomSteps[0]
        camera.setZoom(next)
        showHint(String(format: "ZOOM %.0fX", next))
    }

    private func cycleFilter() {
        let nextIndex = (camera.filterIndex + 1) % PhotoFilter.allCases.count
        camera.filterIndex = nextIndex
        showHint("FILTER \(PhotoFilter.allCases[nextIndex].label)")
    }

    private func showHint(_ text: String) {
        hintTask?.cancel()
        withAnimation(.easeIn(duration: 0.1)) { hint = text }
        hintTask = Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) { hint = nil }
        }
    }

    // MARK: - Permission

    private var permissionDeniedView: some View {
        ZStack {
            Color.black.opacity(0.85).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("NO CAMERA ACCESS")
                    .font(.system(size: 18, weight: .bold)).fontWidth(.condensed)
                    .kerning(2)
                    .foregroundStyle(.white)
                Text("Snapmatic needs the camera to take photos.")
                    .font(.system(size: 13)).fontWidth(.condensed)
                    .foregroundStyle(.white.opacity(0.7))
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text("OPEN SETTINGS")
                        .font(.system(size: 13, weight: .bold)).fontWidth(.condensed)
                        .kerning(1.6)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white))
                }
            }
        }
    }
}

// MARK: - Overlays

struct CornerTicks: View {
    var body: some View {
        GeometryReader { geo in
            let a = min(geo.size.width, geo.size.height) * 0.38
            let w = geo.size.width
            let h = geo.size.height
            Path { p in
                p.move(to: CGPoint(x: 0, y: a))
                p.addLine(to: CGPoint(x: 0, y: 0))
                p.addLine(to: CGPoint(x: a, y: 0))

                p.move(to: CGPoint(x: w - a, y: 0))
                p.addLine(to: CGPoint(x: w, y: 0))
                p.addLine(to: CGPoint(x: w, y: a))

                p.move(to: CGPoint(x: 0, y: h - a))
                p.addLine(to: CGPoint(x: 0, y: h))
                p.addLine(to: CGPoint(x: a, y: h))

                p.move(to: CGPoint(x: w - a, y: h))
                p.addLine(to: CGPoint(x: w, y: h))
                p.addLine(to: CGPoint(x: w, y: h - a))
            }
            .stroke(.white, style: StrokeStyle(lineWidth: 1.2, lineCap: .square))
            .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
        }
    }
}

struct GridOverlay: View {
    var windowWidth: CGFloat

    var body: some View {
        GeometryReader { geo in
            let w = windowWidth
            let x0 = (geo.size.width - w) / 2
            Path { path in
                for i in 1...2 {
                    let x = x0 + w * CGFloat(i) / 3
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: geo.size.height))
                }
                for i in 1...2 {
                    let y = geo.size.height * CGFloat(i) / 3
                    path.move(to: CGPoint(x: x0, y: y))
                    path.addLine(to: CGPoint(x: x0 + w, y: y))
                }
            }
            .stroke(Color.white.opacity(0.35), lineWidth: 0.7)
        }
        .allowsHitTesting(false)
    }
}
