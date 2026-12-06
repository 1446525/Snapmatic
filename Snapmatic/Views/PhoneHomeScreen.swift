//
//  PhoneHomeScreen.swift
//  Snapmatic
//

import SwiftUI

/// Minimal stand-in for the phone's home screen, shown after EXIT:
/// just the camera app icon on a dark wallpaper. Tap the icon to reopen the camera.
struct PhoneHomeScreen: View {
    let onOpen: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(white: 0.09), Color(white: 0.04)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 8) {
                Button(action: onOpen) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color(white: 0.07))
                            .frame(width: 66, height: 66)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.15), lineWidth: 1)
                            )

                        VStack(spacing: 3) {
                            HStack(spacing: 2) {
                                Rectangle().fill(Color(red: 1.0, green: 0.35, blue: 0.55))
                                Rectangle().fill(Color(red: 1.0, green: 0.8, blue: 0.25))
                                Rectangle().fill(Color(red: 0.25, green: 0.65, blue: 1.0))
                            }
                            .frame(width: 34, height: 4)
                            .clipShape(Capsule())

                            Circle()
                                .fill(Color(white: 0.16))
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(0.85), lineWidth: 3)
                                )
                                .overlay(
                                    Circle()
                                        .fill(Color.white.opacity(0.25))
                                        .frame(width: 10, height: 10)
                                        .offset(x: -5, y: -5)
                                )
                        }
                    }
                }
                .buttonStyle(.plain)

                Text("CAMERA")
                    .font(.system(size: 10, weight: .bold)).fontWidth(.condensed)
                    .kerning(1.5)
                    .foregroundStyle(.white.opacity(0.85))

                Spacer()
            }
            .padding(.top, 120)
        }
    }
}
