//
//  SnapmaticFeedStore.swift
//  Snapmatic
//

import Foundation

final class SnapmaticFeedStore: ObservableObject {
    struct Comment: Identifiable, Codable {
        let id: String
        let handle: String
        let text: String
    }

    struct Post: Identifiable, Codable {
        let id: String
        let handle: String
        let caption: String
        let artwork: String
        var likes: Int
        var commentsCount: Int
        var comments: [Comment]
        var isLiked: Bool
        var isFollowing: Bool
        var isLive: Bool
        var isTrailerPost: Bool
        var galleryFilename: String?
    }

    @Published private(set) var posts: [Post]

    private let persistenceKey = "snapmatic.feed.posts.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: persistenceKey),
           let savedPosts = try? JSONDecoder().decode([Post].self, from: data) {
            posts = savedPosts
        } else {
            posts = Self.trailerPosts
            persist()
        }
    }

    func post(withID id: String) -> Post? {
        posts.first { $0.id == id }
    }

    func toggleLike(_ id: String) {
        updatePost(id) { post in
            post.isLiked.toggle()
            post.likes = max(0, post.likes + (post.isLiked ? 1 : -1))
        }
    }

    func toggleFollow(_ id: String) {
        updatePost(id) { $0.isFollowing.toggle() }
    }

    func addComment(to id: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updatePost(id) { post in
            post.comments.append(Comment(id: UUID().uuidString, handle: "YOU", text: trimmed))
            post.commentsCount += 1
        }
    }

    func addPost(from photo: PhotoStore.Photo, caption: String) {
        let trimmed = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let post = Post(
            id: UUID().uuidString,
            handle: "YOU",
            caption: trimmed.isEmpty ? "A moment in Leonida." : trimmed,
            artwork: "gallery",
            likes: 0,
            commentsCount: 0,
            comments: [],
            isLiked: false,
            isFollowing: true,
            isLive: false,
            isTrailerPost: false,
            galleryFilename: photo.id
        )
        posts.insert(post, at: 0)
        persist()
    }

    private func updatePost(_ id: String, mutate: (inout Post) -> Void) {
        guard let index = posts.firstIndex(where: { $0.id == id }) else { return }
        mutate(&posts[index])
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(posts) else { return }
        UserDefaults.standard.set(data, forKey: persistenceKey)
    }

    private static func trailerPost(
        id: String,
        handle: String,
        caption: String,
        artwork: String,
        likes: Int,
        commentsCount: Int,
        following: Bool = false,
        live: Bool = false,
        replies: [(handle: String, text: String)]
    ) -> Post {
        let comments = replies.enumerated().map { item in
            Comment(id: "\(id)-comment-\(item.offset)", handle: item.element.handle, text: item.element.text)
        }
        return Post(
            id: id,
            handle: handle,
            caption: caption,
            artwork: artwork,
            likes: likes,
            commentsCount: commentsCount,
            comments: comments,
            isLiked: false,
            isFollowing: following,
            isLive: live,
            isTrailerPost: true,
            galleryFilename: nil
        )
    }

    /// Captions and handles transcribed from the official GTA VI Trailer 1 feed shots.
    /// Metrics and local preview comments are illustrative because trailer counts are not legible.
    private static let trailerPosts: [Post] = [
        trailerPost(
            id: "dadbod-squad",
            handle: "DadBodSquad",
            caption: "Ay Papi! Save some sugar baby for the rest of us!",
            artwork: "yacht",
            likes: 24100,
            commentsCount: 643,
            replies: [
                ("BeachSideRegular", "Somebody's having a better day than me."),
                ("PalmettoPat", "The marina is awake now."),
            ]
        ),
        trailerPost(
            id: "official-poach",
            handle: "OfficialPOACH",
            caption: "Stay Alert VC! Remember to check for uninvited guests before the pool party",
            artwork: "pool",
            likes: 1800,
            commentsCount: 94,
            following: true,
            replies: [
                ("PoolsidePete", "That gator got the invite first."),
                ("VCNeighbor", "Not the pool party patrol."),
            ]
        ),
        trailerPost(
            id: "have-a-vice-day",
            handle: "have.a.vice.day",
            caption: "Someone call the department of transport on this dumptruck 👀 #have.a.vice.day",
            artwork: "vice-day",
            likes: 38400,
            commentsCount: 1200,
            following: true,
            replies: [
                ("OceanDriveLocal", "Traffic is moving at its own pace."),
                ("SunsetSnapper", "Vice City never misses a moment."),
            ]
        ),
        trailerPost(
            id: "planet-leonida-man",
            handle: "PlanetLeonidaMan",
            caption: "Usually gotta hit the strip club to see jiggle like that fr",
            artwork: "gas-station",
            likes: 9800,
            commentsCount: 416,
            replies: [
                ("RainCheckRay", "The weather did not help anybody today."),
                ("LeonidaWatcher", "Somebody's filming everything."),
            ]
        ),
        trailerPost(
            id: "general-custard-cannon",
            handle: "GeneralCustardCannon",
            caption: "Only in Leonida is a crotch grab an apology for bad driving",
            artwork: "roadside",
            likes: 7500,
            commentsCount: 281,
            replies: [
                ("KeysCountyKid", "That intersection needs a camera."),
                ("LateAgainVC", "Could've just exchanged insurance."),
            ]
        ),
        trailerPost(
            id: "yo-mammaz-jammer",
            handle: "YoMammazJammer",
            caption: "RIP Rudi - C U in heaven, cuz.",
            artwork: "pickup",
            likes: 19000,
            commentsCount: 910,
            replies: [
                ("PalmettoPat", "Rest easy, Rudi."),
                ("BackRoadsVC", "A rough day on the highway."),
            ]
        ),
        trailerPost(
            id: "lucha-libre-fan",
            handle: "LuchaLibreFan",
            caption: "Neighborhood watch don't play around in Hamlet",
            artwork: "live-stream",
            likes: 13200,
            commentsCount: 2100,
            live: true,
            replies: [
                ("HamletResident", "Whole block is watching."),
                ("MaskUpVC", "Somebody call this in."),
            ]
        ),
        trailerPost(
            id: "high-rollerz-mag",
            handle: "@HighRollerzMag",
            caption: "",
            artwork: "high-rollerz",
            likes: 47000,
            commentsCount: 1900,
            following: true,
            replies: [
                ("GoldCoastGabe", "Lifestyle looks expensive."),
                ("DowntownVee", "The city after dark."),
            ]
        ),
    ]
}
