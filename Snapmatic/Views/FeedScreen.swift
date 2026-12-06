//
//  FeedScreen.swift
//  Snapmatic
//

import SwiftUI
import UIKit

struct FeedScreen: View {
    @ObservedObject var photoStore: PhotoStore
    @ObservedObject var feedStore: SnapmaticFeedStore
    @Binding var route: AppRoute

    @State private var selectedTab: FeedTab = .forYou
    @State private var activeSheet: FeedSheet?

    private var visiblePosts: [SnapmaticFeedStore.Post] {
        switch selectedTab {
        case .forYou:
            return feedStore.posts
        case .following:
            return feedStore.posts.filter { $0.isFollowing }
        }
    }

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.04, blue: 0.045).ignoresSafeArea()

            VStack(spacing: 0) {
                header
                tabs

                ScrollView {
                    LazyVStack(spacing: 20) {
                        ForEach(visiblePosts) { post in
                            FeedPostCard(
                                post: post,
                                galleryImage: photoStore.photo(withID: post.galleryFilename)?.image,
                                onLike: { feedStore.toggleLike(post.id) },
                                onComment: { activeSheet = .comments(post.id) },
                                onFollow: { feedStore.toggleFollow(post.id) }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .comments(let postID):
                FeedCommentsSheet(feedStore: feedStore, postID: postID)
                    .presentationDetents([.medium, .large])
            case .compose:
                FeedComposer(photoStore: photoStore) { photo, caption in
                    feedStore.addPost(from: photo, caption: caption)
                    activeSheet = nil
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                route = .camera
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(Color.white.opacity(0.08), in: Circle())
            }
            .accessibilityLabel("Back to camera")

            VStack(alignment: .leading, spacing: 1) {
                Text("SNAPMATIC")
                    .font(.system(size: 23, weight: .black, design: .rounded).italic())
                    .tracking(-0.7)
                    .foregroundStyle(.white)
                Text("LEONIDA SOCIAL")
                    .font(.system(size: 9, weight: .bold)).fontWidth(.condensed)
                    .tracking(2.1)
                    .foregroundStyle(Color(red: 1.0, green: 0.68, blue: 0.37))
            }

            Spacer()

            Button {
                activeSheet = .compose
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 42, height: 42)
                    .background(Color(red: 1.0, green: 0.72, blue: 0.4), in: Circle())
            }
            .accessibilityLabel("Post a gallery photo")
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 14)
    }

    private var tabs: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ForEach(FeedTab.allCases) { tab in
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { selectedTab = tab }
                    } label: {
                        Text(tab.title)
                            .font(.system(size: 11, weight: .heavy)).fontWidth(.condensed)
                            .tracking(1.6)
                            .foregroundStyle(selectedTab == tab ? Color.black : Color.white.opacity(0.72))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background {
                                Capsule().fill(selectedTab == tab ? Color.white : Color.white.opacity(0.07))
                            }
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Text("LOCAL FEED")
                    .font(.system(size: 9, weight: .bold)).fontWidth(.condensed)
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.38))
            }

            Text("Trailer 1 captions · sample likes, comments and artwork")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.42))
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 4)
    }
}

private enum FeedTab: String, CaseIterable, Identifiable {
    case forYou
    case following

    var id: String { rawValue }
    var title: String { self == .forYou ? "FOR YOU" : "FOLLOWING" }
}

private enum FeedSheet: Identifiable {
    case comments(String)
    case compose

    var id: String {
        switch self {
        case .comments(let postID): return "comments-\(postID)"
        case .compose: return "compose"
        }
    }
}

private struct FeedPostCard: View {
    let post: SnapmaticFeedStore.Post
    let galleryImage: UIImage?
    let onLike: () -> Void
    let onComment: () -> Void
    let onFollow: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                FeedArtwork(artwork: post.artwork, image: galleryImage)

                VStack(alignment: .leading, spacing: 8) {
                    if post.isLive {
                        Button(action: onFollow) {
                            FollowPill(isFollowing: post.isFollowing)
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, 2)
                    }

                    HStack(spacing: 8) {
                        FeedAvatar(artwork: post.artwork)
                        Text(post.handle)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        if post.isLive {
                            Text("LIVE")
                                .font(.system(size: 9, weight: .black)).fontWidth(.condensed)
                                .tracking(0.5)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Color(red: 0.83, green: 0.1, blue: 0.16), in: RoundedRectangle(cornerRadius: 5))
                        } else if !post.handle.hasPrefix("@") {
                            Button(action: onFollow) {
                                FollowPill(isFollowing: post.isFollowing)
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer(minLength: 0)
                    }

                    if !post.caption.isEmpty {
                        Text(post.caption)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineLimit(3)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .background(
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.82)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                )

                HStack(spacing: 18) {
                    Button(action: onComment) {
                        Image(systemName: "bubble.right")
                            .font(.system(size: 21, weight: .medium))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.75), radius: 4, y: 2)
                    }
                    .accessibilityLabel("Open comments")

                    Button(action: onLike) {
                        Image(systemName: post.isLiked ? "heart.fill" : "heart")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(post.isLiked ? Color.red : Color.white)
                            .shadow(color: .black.opacity(0.75), radius: 4, y: 2)
                    }
                    .accessibilityLabel(post.isLiked ? "Unlike post" : "Like post")
                }
                .buttonStyle(.plain)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
            .frame(height: 340)
            .clipped()

            HStack(spacing: 20) {
                Button(action: onLike) {
                    HStack(spacing: 7) {
                        Image(systemName: post.isLiked ? "heart.fill" : "heart")
                            .foregroundStyle(post.isLiked ? Color.red : Color.white)
                        Text(FeedCount.string(post.likes))
                            .foregroundStyle(.white)
                    }
                }
                .accessibilityLabel("\(post.likes) likes")

                Button(action: onComment) {
                    HStack(spacing: 7) {
                        Image(systemName: "bubble.right")
                        Text(FeedCount.string(post.commentsCount))
                    }
                    .foregroundStyle(.white)
                }
                .accessibilityLabel("\(post.commentsCount) comments")

                Spacer()

                Text(post.isTrailerPost ? "TRAILER 1" : "YOUR POST")
                    .font(.system(size: 9, weight: .bold)).fontWidth(.condensed)
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.38))
            }
            .font(.system(size: 12, weight: .semibold))
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            if post.isTrailerPost {
                Text("ENGAGEMENT COUNTS AND COMMENTS ARE DEMO DATA")
                    .font(.system(size: 8, weight: .bold)).fontWidth(.condensed)
                    .tracking(1.15)
                    .foregroundStyle(.white.opacity(0.27))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
        .background(Color(red: 0.085, green: 0.09, blue: 0.095))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
        }
    }
}

private struct FollowPill: View {
    let isFollowing: Bool

    var body: some View {
        Text(isFollowing ? "Following" : "Follow")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.24), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.75), lineWidth: 0.8))
    }
}

private struct FeedAvatar: View {
    let artwork: String

    private var symbol: String {
        switch artwork {
        case "pool": return "leaf.fill"
        case "vice-day": return "sun.max.fill"
        case "gas-station": return "person.fill"
        case "roadside": return "burst.fill"
        case "pickup": return "music.note"
        case "live-stream": return "theatermasks.fill"
        case "high-rollerz": return "crown.fill"
        default: return "sailboat.fill"
        }
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(Color(red: 0.89, green: 0.46, blue: 0.25), in: Circle())
            .overlay(Circle().strokeBorder(Color.white.opacity(0.8), lineWidth: 1.2))
    }
}

private struct FeedArtwork: View {
    let artwork: String
    let image: UIImage?

    private var scene: (background: Color, accent: Color, symbol: String, location: String) {
        switch artwork {
        case "yacht":
            return (Color(red: 0.08, green: 0.32, blue: 0.43), Color(red: 0.31, green: 0.8, blue: 0.78), "sailboat.fill", "VICE BEACHES")
        case "pool":
            return (Color(red: 0.08, green: 0.36, blue: 0.42), Color(red: 0.51, green: 0.82, blue: 0.69), "drop.fill", "POOL PARTY PATROL")
        case "vice-day":
            return (Color(red: 0.53, green: 0.25, blue: 0.3), Color(red: 1.0, green: 0.73, blue: 0.39), "car.side.fill", "OCEAN DRIVE")
        case "gas-station":
            return (Color(red: 0.22, green: 0.32, blue: 0.31), Color(red: 0.86, green: 0.76, blue: 0.43), "fuelpump.fill", "LEONIDA HIGHWAY")
        case "roadside":
            return (Color(red: 0.3, green: 0.26, blue: 0.32), Color(red: 0.96, green: 0.56, blue: 0.29), "car.side.fill", "PORT VC")
        case "pickup":
            return (Color(red: 0.04, green: 0.34, blue: 0.25), Color(red: 0.46, green: 0.8, blue: 0.48), "truck.pickup.side.fill", "HAMLET")
        case "live-stream":
            return (Color(red: 0.42, green: 0.23, blue: 0.16), Color(red: 1.0, green: 0.76, blue: 0.49), "theatermasks.fill", "HAMLET LIVE")
        case "high-rollerz":
            return (Color(red: 0.11, green: 0.12, blue: 0.17), Color(red: 0.89, green: 0.69, blue: 0.33), "crown.fill", "HIGH ROLLERZ")
        default:
            return (Color(red: 0.18, green: 0.29, blue: 0.3), Color(red: 0.89, green: 0.63, blue: 0.38), "camera.fill", "YOUR MOMENT")
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                } else {
                    scene.background

                    Circle()
                        .fill(scene.accent.opacity(0.82))
                        .frame(width: geo.size.width * 0.38)
                        .position(x: geo.size.width * 0.78, y: geo.size.height * 0.25)

                    RoundedRectangle(cornerRadius: 100)
                        .fill(scene.accent.opacity(0.24))
                        .frame(width: geo.size.width * 1.25, height: geo.size.height * 0.25)
                        .rotationEffect(.degrees(-9))
                        .position(x: geo.size.width * 0.4, y: geo.size.height * 0.69)

                    Image(systemName: scene.symbol)
                        .font(.system(size: min(geo.size.width, geo.size.height) * 0.43, weight: .light))
                        .foregroundStyle(.white.opacity(0.76))
                        .shadow(color: .black.opacity(0.25), radius: 14, y: 7)
                        .position(x: geo.size.width * 0.5, y: geo.size.height * 0.45)

                    Text(scene.location)
                        .font(.system(size: 10, weight: .heavy)).fontWidth(.condensed)
                        .tracking(2.3)
                        .foregroundStyle(.white.opacity(0.64))
                        .position(x: geo.size.width * 0.5, y: geo.size.height * 0.16)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

private enum FeedCount {
    static func string(_ value: Int) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", Double(value) / 1_000_000)
        }
        if value >= 1_000 {
            return String(format: "%.1fK", Double(value) / 1_000)
        }
        return "\(value)"
    }
}

private struct FeedCommentsSheet: View {
    @ObservedObject var feedStore: SnapmaticFeedStore
    let postID: String

    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""

    private var post: SnapmaticFeedStore.Post? { feedStore.post(withID: postID) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("COMMENTS")
                    .font(.system(size: 16, weight: .black)).fontWidth(.condensed)
                    .tracking(1.5)
                    .foregroundStyle(.white)
                Spacer()
                Button("DONE") { dismiss() }
                    .font(.system(size: 11, weight: .bold)).fontWidth(.condensed)
                    .tracking(1.1)
                    .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.4))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)

            if let post {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(post.comments) { comment in
                            HStack(alignment: .top, spacing: 10) {
                                Circle()
                                    .fill(Color.white.opacity(0.12))
                                    .frame(width: 30, height: 30)
                                    .overlay(Image(systemName: "person.fill").font(.system(size: 12)).foregroundStyle(.white.opacity(0.75)))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(comment.handle)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                    Text(comment.text)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.white.opacity(0.72))
                                }
                                Spacer(minLength: 0)
                            }
                        }

                        if post.comments.isEmpty {
                            Text("No comments yet. Be the first to say something.")
                                .font(.system(size: 13))
                                .foregroundStyle(.white.opacity(0.55))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Text("COMMENTS ARE LOCAL PREVIEW CONTENT")
                            .font(.system(size: 8, weight: .bold)).fontWidth(.condensed)
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.3))
                    }
                    .padding(20)
                }
            }

            HStack(spacing: 10) {
                TextField("Add a comment…", text: $draft, axis: .vertical)
                    .font(.system(size: 14))
                    .lineLimit(1...3)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.08), in: Capsule())
                    .foregroundStyle(.white)

                Button {
                    feedStore.addComment(to: postID, text: draft)
                    draft = ""
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.4))
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send comment")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(red: 0.055, green: 0.06, blue: 0.065).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

private struct FeedComposer: View {
    @ObservedObject var photoStore: PhotoStore
    let onShare: (PhotoStore.Photo, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhotoID: String?
    @State private var caption = ""

    private var photos: [PhotoStore.Photo] {
        photoStore.photos.filter { !$0.isVideo }
    }

    private var selectedPhoto: PhotoStore.Photo? {
        photos.first { $0.id == selectedPhotoID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button("CANCEL") { dismiss() }
                    .font(.system(size: 11, weight: .bold)).fontWidth(.condensed)
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.72))
                Spacer()
                Text("NEW POST")
                    .font(.system(size: 15, weight: .black)).fontWidth(.condensed)
                    .tracking(1.5)
                    .foregroundStyle(.white)
                Spacer()
                Button("SHARE") {
                    guard let selectedPhoto else { return }
                    onShare(selectedPhoto, caption)
                }
                .font(.system(size: 11, weight: .black)).fontWidth(.condensed)
                .tracking(1)
                .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.4))
                .disabled(selectedPhoto == nil)
            }
            .padding(.top, 12)

            if photos.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 27))
                        .foregroundStyle(.white.opacity(0.45))
                    Text("TAKE A PHOTO FIRST")
                        .font(.system(size: 12, weight: .bold)).fontWidth(.condensed)
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.65))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(photos) { photo in
                            Button {
                                selectedPhotoID = photo.id
                            } label: {
                                if let image = photo.image {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 112, height: 136)
                                        .clipped()
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 12)
                                                .strokeBorder(
                                                    selectedPhotoID == photo.id ? Color(red: 1.0, green: 0.72, blue: 0.4) : Color.clear,
                                                    lineWidth: 3
                                                )
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Select gallery photo")
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .frame(height: 142)

                TextField("Write a caption for Leonida…", text: $caption, axis: .vertical)
                    .font(.system(size: 14))
                    .lineLimit(2...4)
                    .padding(14)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(.white)

                Text("Posts stay on this device in this recreation.")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
        .background(Color(red: 0.055, green: 0.06, blue: 0.065).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
