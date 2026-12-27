import Observation
import PullRequests

/// One pane: what it shows, and where the reader is in it.
@MainActor
@Observable
public final class ReadingPane: Identifiable {
    public enum Content: Hashable, Sendable {
        case everything
        case file(String)
    }

    /// Asks the pane to bring a place into view. Asking twice for the same place counts twice.
    public struct Jump: Hashable, Sendable {
        public enum Placement: Hashable, Sendable {
            case top, middle
            /// Scrolls only when the place is out of view.
            case anywhere
        }

        public let cursor: DiffCursor
        public let placement: Placement
        let count: Int
    }

    public nonisolated let id: PaneLayout.PaneID
    public internal(set) var content: Content
    public internal(set) var cursor: DiffCursor?
    public internal(set) var jump: Jump?
    /// The file being read: the one with the cursor, until scrolling brings up another.
    public var path: String?

    /// Scrolls, and takes the cursor along. The pane's view knows how.
    @ObservationIgnored public var scrollHalfScreens: @MainActor (Int) -> Void = { _ in }
    /// The cursor if it is on screen, and otherwise the first line that is. After scrolling, the
    /// keyboard carries on from what the reader sees. The pane's view knows this too.
    @ObservationIgnored public var cursorOnScreen: @MainActor (DiffCursor?) -> DiffCursor? = { $0 }

    init(id: PaneLayout.PaneID, content: Content, cursor: DiffCursor? = nil) {
        self.id = id
        self.content = content
        self.cursor = cursor
        path = cursor?.path
    }

    func go(to cursor: DiffCursor, placement: Jump.Placement) {
        self.cursor = cursor
        path = cursor.path
        jump = Jump(cursor: cursor, placement: placement, count: (jump?.count ?? 0) + 1)
    }
}
