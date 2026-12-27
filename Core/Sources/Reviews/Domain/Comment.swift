import Foundation

/// Something the reviewer wants changed, tied to what prompted it.
public struct Comment: Hashable, Sendable, Identifiable {
    /// What a comment is about.
    public enum Subject: Hashable, Sendable {
        case lines(Passage)
        /// A whole file, by path.
        case file(String)
        case pullRequest
    }

    public let id: UUID
    public internal(set) var subject: Subject
    public internal(set) var text: String

    init(id: UUID = UUID(), on subject: Subject, text: String) {
        self.id = id
        self.subject = subject
        self.text = text
    }

    /// The lines it is about, if it is about lines.
    public var passage: Passage? { subject.passage }
}

extension Comment.Subject {
    public var passage: Passage? { if case .lines(let passage) = self { passage } else { nil } }

    public var path: String? {
        switch self {
        case .lines(let passage): passage.path
        case .file(let path): path
        case .pullRequest: nil
        }
    }
}

/// Saved with a passage, a path or neither. Comments could only be about lines at first, and
/// those reviews still open.
extension Comment: Codable {
    private enum CodingKeys: CodingKey {
        case id, passage, path, text
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        text = try values.decode(String.self, forKey: .text)

        subject = if let passage = try values.decodeIfPresent(Passage.self, forKey: .passage) {
            .lines(passage)
        } else if let path = try values.decodeIfPresent(String.self, forKey: .path) {
            .file(path)
        } else {
            .pullRequest
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(text, forKey: .text)

        switch subject {
        case .lines(let passage): try values.encode(passage, forKey: .passage)
        case .file(let path): try values.encode(path, forKey: .path)
        case .pullRequest: break
        }
    }
}
