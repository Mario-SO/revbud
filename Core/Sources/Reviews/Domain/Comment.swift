import Foundation

/// Something the reviewer wants changed, tied to the code that prompted it.
public struct Comment: Hashable, Codable, Sendable, Identifiable {
    public let id: UUID
    public internal(set) var passage: Passage
    public internal(set) var text: String

    init(id: UUID = UUID(), passage: Passage, text: String) {
        self.id = id
        self.passage = passage
        self.text = text
    }
}
