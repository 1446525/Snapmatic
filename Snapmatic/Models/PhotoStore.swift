//
//  PhotoStore.swift
//  Snapmatic
//

import UIKit

/// The phone's gallery: keeps at most 32 photos and video clips, newest first.
final class PhotoStore: ObservableObject {
    static let capacity = 32

    struct Photo: Identifiable {
        let id: String
        let url: URL

        var isVideo: Bool { url.pathExtension.lowercased() == "mov" }
        var image: UIImage? { isVideo ? nil : UIImage(contentsOfFile: url.path) }

        var durationLabel: String? {
            guard isVideo else { return nil }
            let stem = (id as NSString).deletingPathExtension
            guard let token = stem.split(separator: "-").last,
                  let seconds = Int(token.replacingOccurrences(of: "s", with: "")) else {
                return "0:00"
            }
            return String(format: "%d:%02d", seconds / 60, seconds % 60)
        }
    }

    @Published private(set) var photos: [Photo] = []

    private let directory: URL
    private let fileManager = FileManager.default

    init() {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        directory = documents.appendingPathComponent("Gallery", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        reload()
    }

    func save(_ data: Data) {
        let stamp = Self.fileNameStamp()
        let name = "SNAP-\(stamp)-\(UUID().uuidString.prefix(6)).jpg"
        let url = directory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            return
        }
        enforceCapacity()
        reload()
    }

    func saveVideo(from sourceURL: URL, duration: TimeInterval) {
        let seconds = max(1, Int(duration.rounded(.up)))
        let name = "CLIP-\(Self.fileNameStamp())-\(UUID().uuidString.prefix(6))-\(seconds)s.mov"
        let destination = directory.appendingPathComponent(name)
        do {
            try fileManager.copyItem(at: sourceURL, to: destination)
        } catch {
            return
        }
        enforceCapacity()
        reload()
    }

    func delete(_ photo: Photo) {
        try? fileManager.removeItem(at: photo.url)
        reload()
    }

    func photo(withID id: String?) -> Photo? {
        guard let id else { return nil }
        return photos.first { $0.id == id }
    }

    // MARK: - Private

    private func reload() {
        photos = orderedMediaNames()
            .map { Photo(id: $0, url: directory.appendingPathComponent($0)) }
    }

    private func enforceCapacity() {
        let names = orderedMediaNames()
        guard names.count > Self.capacity else { return }
        for name in names.suffix(names.count - Self.capacity) {
            try? fileManager.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    private func orderedMediaNames() -> [String] {
        let names = (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
        return names
            .filter {
                let ext = URL(fileURLWithPath: $0).pathExtension.lowercased()
                return ["jpg", "jpeg", "mov"].contains(ext)
            }
            .sorted {
                let leftStamp = Self.timestamp(in: $0)
                let rightStamp = Self.timestamp(in: $1)
                return leftStamp == rightStamp ? $0 > $1 : leftStamp > rightStamp
            }
    }

    private static func timestamp(in name: String) -> String {
        let components = name.split(separator: "-")
        guard components.count > 2 else { return name }
        return "\(components[1])-\(components[2])"
    }

    private static func fileNameStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}
