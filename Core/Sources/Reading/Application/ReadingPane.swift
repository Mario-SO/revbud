import Observation
import PullRequests

/// One pane: what it shows, and where the reader is in it.
@MainActor
@Observable
public final class ReadingPane: Identifiable {
    public enum Content: Hashable, Sendable {
        case everything
        case file(String)
        /// The last tab was closed.
        case nothing
    }

    /// Asks the pane to bring a place into view. Asking twice for the same place counts twice.
    public struct Jump: Hashable, Sendable {
        public enum Placement: Hashable, Sendable {
            case top, middle
            /// Scrolls only when the place is out of view.
            case anywhere
            /// Where it was before, as a share of the pane's height.
            case back(Double)
        }

        public let cursor: DiffCursor
        public let placement: Placement
        let count: Int
    }

    /// A line in view, and how far down the pane it is.
    public struct Sight: Hashable, Sendable {
        public let cursor: DiffCursor
        public let share: Double

        public init(cursor: DiffCursor, share: Double) {
            self.cursor = cursor
            self.share = share
        }
    }

    /// Where the reader was in a file that has a tab here.
    struct Place {
        var cursor: DiffCursor?
        var top: Sight?
    }

    public nonisolated let id: PaneLayout.PaneID
    public internal(set) var content: Content
    /// The files open here, when each opens in a tab.
    public internal(set) var tabs = FileTabs()
    public internal(set) var cursor: DiffCursor?
    public internal(set) var jump: Jump?
    /// The file being read: the one with the cursor, until scrolling brings up another.
    public var path: String?

    /// Scrolls, and takes the cursor along. The pane's view knows how.
    @ObservationIgnored public var scrollHalfScreens: @MainActor (Int) -> Void = { _ in }
    /// The cursor if it is on screen, and otherwise the first line that is. After scrolling, the
    /// keyboard carries on from what the reader sees. The pane's view knows this too.
    @ObservationIgnored public var cursorOnScreen: @MainActor (DiffCursor?) -> DiffCursor? = { $0 }

    /// The first line in view. The pane's view knows.
    @ObservationIgnored public var topOnScreen: @MainActor () -> Sight? = { nil }
    @ObservationIgnored var places: [String: Place] = [:]

    init(id: PaneLayout.PaneID, content: Content, cursor: DiffCursor? = nil) {
        self.id = id
        self.content = content
        self.cursor = cursor
        path = cursor?.path
    }

    func go(to cursor: DiffCursor, placement: Jump.Placement) {
        self.cursor = cursor
        path = cursor.path
        scroll(to: cursor, placement: placement)
    }

    /// Brings a place into view and leaves the cursor where it is.
    func scroll(to place: DiffCursor, placement: Jump.Placement) {
        jump = Jump(cursor: place, placement: placement, count: (jump?.count ?? 0) + 1)
    }

    /// Where the reader is in a file: now, if it shows, or when its tab last did.
    func place(in path: String) -> Place? {
        guard self.path == path else { return places[path] }
        let top = topOnScreen()
        return Place(
            cursor: cursor?.path == path ? cursor : nil,
            // Until the lines of a tab are drawn, what is in view still belongs to another.
            top: top?.cursor.path == path ? top : places[path]?.top
        )
    }
}
