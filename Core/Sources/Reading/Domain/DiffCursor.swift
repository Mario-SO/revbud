import PullRequests

/// Where the reader is: a line, or the top of a file that has no lines to show.
public struct DiffCursor: Hashable, Sendable {
    public let path: String
    public let position: LinePosition?
    /// Which side of a split diff to stay on. Unchanged lines are on both, so they can't tell.
    public let side: Motion.Side

    public init(path: String, position: LinePosition? = nil, side: Motion.Side = .new) {
        self.path = path
        self.position = position
        self.side = side
    }

    /// Whether this is the cursor's line, whichever side it is on.
    public func isAt(_ position: LinePosition?, in path: String) -> Bool {
        self.path == path && self.position == position
    }
}

/// A way to move the cursor.
public enum Motion: Hashable, Sendable {
    /// Rows down, or up when negative.
    case lines(Int)
    case toTop
    case toBottom
    /// To a line number, on the new side when it is there.
    case toLine(Int)
    /// Runs of added and removed lines.
    case changes(Int)
    case files(Int)
    case toSide(Side)

    public enum Side: Hashable, Sendable {
        case old, new
    }
}
