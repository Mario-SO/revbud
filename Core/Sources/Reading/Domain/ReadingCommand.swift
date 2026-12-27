/// Everything the keyboard can do while reading.
public enum ReadingCommand: Hashable, Sendable {
    case move(Motion)
    /// Half a screen down, or up when negative.
    case movePages(Int)
    case centre

    /// Starts marking lines at the cursor, so that moving marks more of them.
    case mark
    /// Marks the line at the cursor and those it moves over, down or up when negative.
    case markLines(Int)
    case comment
    case commentOnFile
    case commentOnPullRequest
    case editComment
    case deleteComment
    case undo
    case moveToComment(backwards: Bool)
    /// To the next place in the code that was talked about on GitHub.
    case moveToDiscussion(backwards: Bool)
    case copyLines
    case copyPath

    case toggleViewed
    case toggleFold
    case foldAll
    case unfoldAll
    case toggleSplitDiff
    case toggleWhitespace
    /// More unchanged lines around the change the cursor is in.
    case showMore
    case toggleWholeFile
    case openInEditor
    case toggleConversation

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
    /// To a tab further on, or back when negative.
    case turnTab(Int)
    /// To a tab by its number, counting from one.
    case goToTab(Int)
    case closeTab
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
        case (.markLines(let step), let count?): .markLines(step * count)
        case (.move(.changes(let step)), let count?): .move(.changes(step * count))
        case (.move(.files(let step)), let count?): .move(.files(step * count))
        case (.movePages(let step), let count?): .movePages(step * count)
        // As in Vim, a number before `gt` is the tab to go to, and before `gT` how many to go back.
        case (.turnTab(1), let number?): .goToTab(number)
        case (.turnTab(let step), let count?): .turnTab(step * count)
        case (.move(.toTop), let line?), (.move(.toBottom), let line?): .move(.toLine(line))
        default: self
        }
    }
}
