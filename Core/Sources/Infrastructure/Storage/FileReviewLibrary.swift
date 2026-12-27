import CryptoKit
import Foundation
import Reviews

/// Keeps each review as one JSON file, which is easy to inspect, copy and delete.
public actor FileReviewLibrary: ReviewLibrary {
    private let folder: URL

    public init(folder: URL = .applicationSupportDirectory.appending(path: "Revbud/Reviews")) {
        self.folder = folder
    }

    public func reviews() -> [Review] {
        let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)

        return (files ?? [])
            .filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(Review.self, from: Data(contentsOf: $0)) }
            .sorted { $0.openedAt > $1.openedAt }
    }

    public func save(_ review: Review) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(review).write(to: file(for: review.id), options: .atomic)
    }

    public func remove(_ id: Review.ID) throws {
        try FileManager.default.removeItem(at: file(for: id))
    }

    /// A hash, so that no repository name can point outside the folder or collide with another.
    private func file(for id: Review.ID) -> URL {
        let name = SHA256.hash(data: Data(id.description.lowercased().utf8))
            .prefix(16)
            .map { String(format: "%02x", $0) }
            .joined()

        return folder.appending(path: "\(name).json")
    }
}
