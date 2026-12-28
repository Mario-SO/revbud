import CryptoKit
import Foundation
import PullRequests
import Reviews

/// Keeps each review as JSON, which is easy to inspect, copy and delete, in two files.
///
/// `<name>.json` is a whole review with its pull request, the way it was when the files in it last
/// changed. `<name>.notes.json` is the same review as it is now, without those files. It has all
/// the person wrote and did, is small, and is the only one written for each change.
///
/// Earlier versions had only the first. It is left as it is until the pull request changes.
public actor FileReviewLibrary: ReviewLibrary {
    private let folder: URL
    /// The files that were last read or written whole, so as not to write them again.
    private var kept: (id: Review.ID, files: [ChangedFile], filesID: UUID?)?

    public init(folder: URL = .applicationSupportDirectory.appending(path: "Revbud/Reviews")) {
        self.folder = folder
    }

    public func reviews() -> [RecentReview] {
        let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)

        return (files ?? [])
            .filter { $0.pathExtension == "json" && !$0.isNotes }
            .compactMap(recentReview)
            .sorted { $0.openedAt > $1.openedAt }
    }

    public func review(_ id: Review.ID) -> Review? {
        guard let saved = read(file(for: id)) else { return nil }
        kept = (id, saved.review.pullRequest.files, saved.filesID)
        return saved.review
    }

    public func save(_ review: Review) throws {
        let file = file(for: review.id)
        let files = review.pullRequest.files

        // Files that are the same are one array in memory, and comparing those takes no time.
        let areWritten = kept?.id == review.id && kept?.files == files && file.exists
        let filesID = areWritten ? kept?.filesID : UUID()

        if !areWritten {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // First and with everything in it, so that nothing is missing if the notes don't follow.
            try JSONEncoder().encode(SavedReview(review: review, filesID: filesID)).write(to: file, options: .atomic)
            kept = (review.id, files, filesID)
        }
        try writeNotes(SavedReview(review: review, filesID: filesID), beside: file)
    }

    public func remove(_ id: Review.ID) throws {
        let file = file(for: id)
        // Notes alone are never read, so the review is gone with the first of the two.
        try FileManager.default.removeItem(at: file)
        try? FileManager.default.removeItem(at: file.notes)
        if kept?.id == id { kept = nil }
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

// MARK: - Reading

extension FileReviewLibrary {
    /// The notes say enough. Without them, or when they are behind, they are written for next time.
    private func recentReview(in file: URL) -> RecentReview? {
        if file.notes.isAsNew(as: file), let notes = SavedReview(in: file.notes, with: []) {
            return RecentReview(notes.review)
        }
        guard let saved = file.notes.exists ? read(file) : SavedReview(in: file, with: []) else { return nil }
        try? writeNotes(saved, beside: file)
        return RecentReview(saved.review)
    }

    private func read(_ file: URL) -> SavedReview? {
        guard let whole = SavedReview(in: file) else { return nil }
        guard let notes = SavedReview(in: file.notes, with: whole.review.pullRequest.files) else { return whole }
        let areAsNew = file.notes.isAsNew(as: file)

        if notes.filesID == whole.filesID, areAsNew || whole.filesID != nil { return notes }

        // revbud ended between the two, and the whole review has everything.
        if whole.filesID != nil, !areAsNew { return whole }

        // An earlier version, which knows nothing of notes, has saved the review since.
        return SavedReview(review: whole.review.adding(notes.review), filesID: whole.filesID)
    }

    private func writeNotes(_ saved: SavedReview, beside file: URL) throws {
        let encoder = JSONEncoder()
        encoder.userInfo[.filesKeptApart] = [ChangedFile]()
        try encoder.encode(saved).write(to: file.notes, options: .atomic)
    }
}

private struct SavedReview: Codable {
    let review: Review
    /// The same in both files if they belong together. Earlier versions wrote none.
    let filesID: UUID?

    private enum CodingKeys: CodingKey { case filesID }

    init(review: Review, filesID: UUID?) {
        self.review = review
        self.filesID = filesID
    }

    /// - Parameter files: Taken instead of the ones that were written, which are then passed over.
    init?(in file: URL, with files: [ChangedFile]? = nil) {
        let decoder = JSONDecoder()
        if let files { decoder.userInfo[.filesKeptApart] = files }
        guard let saved = try? decoder.decode(Self.self, from: Data(contentsOf: file)) else { return nil }
        self = saved
    }

    init(from decoder: any Decoder) throws {
        review = try Review(from: decoder)
        filesID = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(UUID.self, forKey: .filesID)
    }

    /// Beside what a review writes, so that earlier versions can still read it.
    func encode(to encoder: any Encoder) throws {
        try review.encode(to: encoder)
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encodeIfPresent(filesID, forKey: .filesID)
    }
}

private extension Review {
    /// Everything in either of them. Where one comment has two texts, both stay: a comment too many
    /// is easily removed, and one that is gone can't be written again.
    func adding(_ other: Review) -> Review {
        var review = self
        for comment in other.comments {
            switch comments.first(where: { $0.id == comment.id }) {
            case nil: review.putBack(comment)
            case let known? where known.text != comment.text: review.comment(on: comment.subject, saying: comment.text)
            default: break
            }
        }
        review.mark(other.viewed, asViewed: true)
        review.markAsPosted(other.comments.filter { other.posted.contains($0.id) })
        return review
    }
}

private extension URL {
    var notes: URL { deletingPathExtension().appendingPathExtension("notes.json") }

    var isNotes: Bool { deletingPathExtension().pathExtension == "notes" }

    var exists: Bool { FileManager.default.fileExists(atPath: path(percentEncoded: false)) }

    func isAsNew(as other: URL) -> Bool {
        guard let mine = lastWritten, let theirs = other.lastWritten else { return false }
        return mine >= theirs
    }

    private var lastWritten: Date? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: path(percentEncoded: false))
        return attributes?[.modificationDate] as? Date
    }
}
