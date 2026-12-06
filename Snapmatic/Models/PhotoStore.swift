//
//  PhotoStore.swift
//  Snapmatic
//

import UIKit

/// The phone's gallery: keeps at most 32 photos, newest first, persisted on disk.
final class PhotoStore: ObservableObject {
    static let capacity = 32

    struct Photo: Identifiable {
        let id: String   // file name
        let url: URL

        var image: UIImage? { UIImage(contentsOfFile: url.path) }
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

    func delete(_ photo: Photo) {
        try? fileManager.removeItem(at: photo.url)
        reload()
    }

    // MARK: - Private

    private func reload() {
        let names = (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
        photos = names
            .filter { $0.hasSuffix(".jpg") || $0.hasSuffix(".jpeg") }
            .sorted(by: >)
            .map { Photo(id: $0, url: directory.appendingPathComponent($0)) }
    }

    private func enforceCapacity() {
        let names = ((try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? [])
            .filter { $0.hasSuffix(".jpg") || $0.hasSuffix(".jpeg") }
            .sorted(by: >)
        guard names.count > Self.capacity else { return }
        for name in names.suffix(names.count - Self.capacity) {
            try? fileManager.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    private static func fileNameStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}
