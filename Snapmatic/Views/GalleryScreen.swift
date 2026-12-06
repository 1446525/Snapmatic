//
//  GalleryScreen.swift
//  Snapmatic
//

import AVKit
import SwiftUI

struct GalleryScreen: View {
    @ObservedObject var store: PhotoStore
    @Binding var route: AppRoute

    @State private var viewerPhoto: PhotoStore.Photo?

    var body: some View {
        ZStack {
            Color(white: 0.05).ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button {
                        route = .camera
                    } label: {
                        HStack(spacing: 6) {
                            Text("EXIT")
                                .font(.system(size: 13, weight: .bold)).fontWidth(.condensed)
                                .kerning(1.6)
                            Image(systemName: "circle")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(.white)
                    }
                    Spacer()
                    Text("GALLERY (\(store.photos.count)/\(PhotoStore.capacity))")
                        .font(.system(size: 13, weight: .bold)).fontWidth(.condensed)
                        .kerning(1.6)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)

                if store.photos.isEmpty {
                    Spacer()
                    Text("NO PHOTOS OR CLIPS YET")
                        .font(.system(size: 15, weight: .bold)).fontWidth(.condensed)
                        .kerning(2)
                        .foregroundStyle(.white.opacity(0.4))
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 2), GridItem(.flexible(), spacing: 2), GridItem(.flexible(), spacing: 2)],
                            spacing: 2
                        ) {
                            ForEach(store.photos) { photo in
                                thumbnail(photo)
                            }
                        }
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .fullScreenCover(item: $viewerPhoto) { photo in
            PhotoViewer(store: store, photo: photo) {
                viewerPhoto = nil
            }
        }
    }

    private func thumbnail(_ photo: PhotoStore.Photo) -> some View {
        Button {
            viewerPhoto = photo
        } label: {
            ZStack(alignment: .bottomTrailing) {
                if photo.isVideo {
                    Rectangle()
                        .fill(Color(white: 0.13))
                        .overlay {
                            Image(systemName: "play.fill")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                } else if let image = photo.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Rectangle().fill(Color(white: 0.15))
                }

                if photo.isVideo {
                    Text(photo.durationLabel ?? "VIDEO")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .padding(6)
                }
            }
            .frame(height: 124)
            .frame(maxWidth: .infinity)
            .clipped()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct PhotoViewer: View {
    @ObservedObject var store: PhotoStore
    let photo: PhotoStore.Photo
    let onClose: () -> Void

    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if photo.isVideo {
                VideoPlayer(player: player)
                    .onAppear {
                        guard player == nil else { return }
                        let newPlayer = AVPlayer(url: photo.url)
                        player = newPlayer
                        newPlayer.play()
                    }
                    .onDisappear { player?.pause() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let image = photo.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onTapGesture { onClose() }
            } else {
                Color(white: 0.1)
            }

            VStack {
                HStack {
                    Button(action: onClose) {
                        HStack(spacing: 6) {
                            Text("EXIT")
                                .font(.system(size: 13, weight: .bold)).fontWidth(.condensed)
                                .kerning(1.6)
                            Image(systemName: "circle")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(.white)
                    }
                    Spacer()
                    Button {
                        store.delete(photo)
                        onClose()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("Delete from gallery")
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                Spacer()
            }
        }
    }
}
