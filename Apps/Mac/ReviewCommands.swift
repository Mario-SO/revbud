import DesignSystem
import Reading
import Reviews
import SwiftUI

/// The menus. Whatever they do in a review goes through its `ReadingSession`, like the keys.
struct ReviewCommands: Commands {
    let desk: ReviewDesk
    let updater: Updater

    @FocusedValue(\.readingSession) private var session
    @AppStorage(SidebarPreference.isShown) private var isSidebarShown = true
    @AppStorage(CodeStylePreference.isSplit) private var isSplit = CodeStyle().isSplit
    @AppStorage(ReadingPreference.hidesWhitespaceKey) private var hidesWhitespace = false
    @AppStorage(ReadingPreference.isConversationShown) private var isConversationShown = false
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn
    @AppStorage(TourPreference.isOver) private var isTourOver = false

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            if updater.works {
                Button(updater.available.map { "Update to revbud \($0)…" } ?? "Check for Updates…") { updater.check() }
            }
        }
        CommandGroup(replacing: .newItem) {
            button("Open Pull Request…", .openPullRequest)
            button("Go to File…", .goToFile)
            button("Commands…", .showCommands)
        }
        CommandGroup(replacing: .saveItem) { MenuPart { closing } }

        CommandGroup(after: .textEditing) {
            button("Find in Diff…", .search)
            MenuPart {
                Group {
                    button("Find Next", .moveToMatch(backwards: false))
                    button("Find Previous", .moveToMatch(backwards: true))
                }
                .disabled(session?.reader.matches == nil)
            }
        }

        CommandGroup(replacing: .sidebar) {
            Button(isSidebarShown ? "Hide Sidebar" : "Show Sidebar") { SidebarPreference.toggle() }
                .keyboardShortcut(WindowCommand.toggleSidebar.shortcut)
            button(isConversationShown ? "Hide Conversation" : "Show Conversation", .toggleConversation)
            Divider()
            button(isSplit ? "Unified Diff" : "Side by Side Diff", .toggleSplitDiff)
            button(hidesWhitespace ? "Show Whitespace Changes" : "Hide Whitespace Changes", .toggleWhitespace)
            button("Whole File or Changes Alone", .toggleWholeFile)
            Divider()
            codeSizes
        }

        // The preference is read here, because only the menus as a whole hear when it changes.
        CommandMenu("Review") { MenuPart { [postsReviews] in review(isPostingOn: postsReviews) } }
        CommandMenu("Pane") { MenuPart { panes } }

        CommandGroup(replacing: .help) {
            Button("Welcome Tour") {
                if let session { session.leaveDraft { isTourOver = false } } else { isTourOver = false }
            }
            .disabled(!isTourOver)
            button("Keyboard Shortcuts", .showKeys)
        }
    }

    private func button(_ title: LocalizedStringKey, _ command: ReadingCommand) -> some View {
        Button(title) { session?.perform(command) }
            .keyboardShortcut(command.menuShortcut)
            .disabled(session == nil)
    }

    private func button(_ title: LocalizedStringKey, _ command: WindowCommand) -> some View {
        Button(title) { session?.perform(command) }
            .keyboardShortcut(command.shortcut)
            .disabled(session == nil)
    }

    /// ⌘W closes a tab while there is one, then a pane while there are several, and then the window.
    private var closing: some View {
        Button(hasTab ? "Close Tab" : isAlone ? "Close Window" : "Close Pane") {
            switch session {
            case let session? where hasTab: session.perform(.closeTab)
            case let session? where !isAlone: session.perform(.closePane)
            case let session?: session.leaveDraft { NSApp.keyWindow?.performClose(nil) }
            case nil: NSApp.keyWindow?.performClose(nil)
            }
        }
        .keyboardShortcut(ReadingCommand.closePane.menuShortcut)
    }

    private var hasTab: Bool { session?.reader.focusedPane.tabs.isEmpty == false }

    /// Also in the settings window, which has no session.
    private var isAlone: Bool { (session?.reader.openPanes.count ?? 1) == 1 }

    @ViewBuilder
    private var codeSizes: some View {
        Button("Bigger Code") { CodeStylePreference.changeSize(by: 1) }
            .keyboardShortcut(WindowCommand.biggerCode.shortcut)
        Button("Smaller Code") { CodeStylePreference.changeSize(by: -1) }
            .keyboardShortcut(WindowCommand.smallerCode.shortcut)
        Button("Standard Size") { CodeStylePreference.resetSize() }
            .keyboardShortcut(WindowCommand.standardCode.shortcut)
    }

    @ViewBuilder
    private func review(isPostingOn: Bool) -> some View {
        button("Copy Prompt", .copyPrompt)
            .disabled(desk.review?.comments.isEmpty ?? true)
        if isPostingOn {
            if desk.review?.unpostedComments.isEmpty == false {
                button("Post Comments to GitHub", .postComments).disabled(session?.isPosting == true)
                button("Approve or Request Changes…", .finishReview).disabled(session?.isPosting == true)
            } else {
                // The key does what the button in the bar does, and that opens the panel now.
                button("Approve or Request Changes…", .postComments).disabled(session?.isPosting == true)
            }
        }
        Divider()
        button("Comment on File…", .commentOnFile)
        button("Comment on Pull Request…", .commentOnPullRequest)
        Divider()
        button("Mark File as Viewed", .toggleViewed)
        button("Open in Your Editor", .openInEditor)
        Divider()
        button("Check for New Commits", .lookAgain)
            .disabled(desk.activity != .idle)
        button("Open on GitHub", .openOnGitHub)
    }

    @ViewBuilder
    private var panes: some View {
        button("Split Right", .split(.right))
        button("Split Down", .split(.down))
        Divider()
        // Left of the only pane is still the file list.
        button("Focus Left", .focus(.left))
        Group {
            button("Focus Right", .focus(.right))
            button("Focus Up", .focus(.up))
            button("Focus Down", .focus(.down))
            Divider()
            button("Zoom Pane", .zoomPane)
            button("Make Panes Equal", .makePanesEqual)
            button("Close Other Panes", .closeOtherPanes)
        }
        .disabled(isAlone)
        Divider()
        Group {
            button("Show Next Tab", .turnTab(1))
            button("Show Previous Tab", .turnTab(-1))
        }
        .disabled((session?.reader.focusedPane.tabs.paths.count ?? 0) < 2)
        Divider()
        button("Show Only This File", .toggleWholeDiff)
            .disabled(session?.reader.usesTabs == true)
    }
}

/// Buttons that look at the review for themselves. When it changes they are made again, and the
/// other menus are not.
private struct MenuPart<Buttons: View>: View {
    @ViewBuilder let buttons: () -> Buttons

    var body: some View { buttons() }
}
