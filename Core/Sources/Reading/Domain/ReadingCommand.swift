/// Everything the keyboard can do while reading.
public enum ReadingCommand: Hashable, Sendable {
    case move(Motion)
    /// Half a screen down, or up when negative.
    case movePages(Int)
    case centre

    /// Starts marking lines at the cursor, so that moving marks more of them.
    case mark
    case comment
    case editComment
    case deleteComment
    case undo
    case moveToComment(backwards: Bool)
    case copyLines
    case copyPath

    case toggleViewed
    case toggleFold
    case foldAll
    case unfoldAll
    case toggleSplitDiff

    case search
    case moveToMatch(backwards: Bool)

    case split(PaneLayout.Edge)
    case focus(PaneLayout.Edge)
    case focusNextPane
    case zoomPane
    case makePanesEqual
    /// To a whole side of the window.
    case movePane(PaneLayout.Edge)
    case closePane
    case closeOtherPanes
    /// Between one file and every file in this pane.
    case toggleWholeDiff

    case showKeys
    case cancel
}

extension ReadingCommand {
    /// The same command done as many times as the number typed before it.
    func repeated(_ count: Int?) -> ReadingCommand {
        switch (self, count) {
        case (.move(.lines(let step)), let count?): .move(.lines(step * count))
        case (.move(.changes(let step)), let count?): .move(.changes(step * count))
        case (.move(.files(let step)), let count?): .move(.files(step * count))
        case (.movePages(let step), let count?): .movePages(step * count)
        case (.move(.toTop), let line?), (.move(.toBottom), let line?): .move(.toLine(line))
        default: self
        }
    }
}
