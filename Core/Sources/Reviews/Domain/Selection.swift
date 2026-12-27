import PullRequests

/// Lines being marked, before anything has been said about them.
public struct Selection: Hashable, Sendable {
    public let path: String
    public let anchor: LinePosition
    public let head: LinePosition

    public init(path: String, anchor: LinePosition, head: LinePosition? = nil) {
        self.path = path
        self.anchor = anchor
        self.head = head ?? anchor
    }

    /// Keeps the anchor and moves the other end, as shift-clicking does.
    public func extended(to position: LinePosition) -> Selection {
        Selection(path: path, anchor: anchor, head: position)
    }

    public func passage(in file: ChangedFile) -> Passage? {
        guard file.path == path else { return nil }
        return Passage(in: file, from: anchor, to: head)
    }
}
