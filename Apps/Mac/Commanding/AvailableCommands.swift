import Appearance
import DesignSystem
import Reading
import SwiftUI

/// Something the palette can run.
struct PaletteCommand: Identifiable {
    let shortcut: Shortcut
    /// The heading it stands under until something is typed.
    let group: String
    /// Whether this is what is on now, for one of several choices.
    var isChosen = false
    let run: () -> Void

    var id: String { shortcut.id }
}

/// Every command that would do something right now. What can't be done isn't listed, so running
/// a command never does nothing.
@propertyWrapper
struct AvailableCommands: DynamicProperty {
    @Environment(ReadingSession.self) private var session
    @Environment(\.openSettings) private var openSettings
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(CodeStylePreference.size) private var codeSize = CodeStyle().size
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn
    @PreferredTheme private var theme

    var wrappedValue: [PaletteCommand] {
        window(\.isAboutReview, under: "Review") + reading + window({ !$0.isAboutReview }, under: "Window") + themes
    }

    private var reading: [PaletteCommand] {
        KeyBinding.all.filter { session.offers($0.command) }.map { binding in
            var shortcut = Shortcut(binding)
            // "These keys" means nothing where they aren't shown.
            if binding.command == .showKeys { shortcut.title = "Keyboard shortcuts" }
            // With tabs, that shortcut is for the tab.
            if binding.command == .closePane, session.reader.usesTabs { shortcut.menuKeys = nil }
            return PaletteCommand(shortcut: shortcut, group: binding.group.rawValue) { session.perform(binding.command) }
        }
    }

    private func window(_ isIncluded: (WindowCommand) -> Bool, under group: String) -> [PaletteCommand] {
        WindowCommand.allCases.filter { isIncluded($0) && isAvailable($0) }.map { command in
            var shortcut = Shortcut(command)
            // With no comment to post, the key for that opens the same panel.
            if command == .finishReview, !hasCommentsToPost { shortcut.menuKeys = WindowCommand.postComments.keys }
            return PaletteCommand(shortcut: shortcut, group: group) { run(command) }
        }
    }

    private var themes: [PaletteCommand] {
        PaletteCollection.all.map { palette in
            PaletteCommand(
                shortcut: Shortcut(title: "Theme: \(palette.name)"),
                group: "Themes",
                isChosen: theme.isChosen(palette)
            ) { choose(palette) }
        }
    }

    /// A light theme picked while the Mac is dark would only show later. Asking for it by name
    /// means now, so the theme stops following the system.
    private func choose(_ palette: Palette) {
        let systemIsDark = colorScheme == .dark
        if theme.matchesSystem, palette.isDark != systemIsDark {
            theme.setMatchesSystem(false, systemIsDark: systemIsDark)
        }
        theme.choose(palette)
    }

    private func isAvailable(_ command: WindowCommand) -> Bool {
        switch command {
        case .copyPrompt: session.desk.review?.comments.isEmpty == false
        case .postComments: postsReviews && hasCommentsToPost && !session.isPosting
        case .finishReview: postsReviews && !session.isPosting
        case .lookAgain: session.desk.activity == .idle
        case .biggerCode: codeSize < CodeStyle.sizes.upperBound
        case .smallerCode: codeSize > CodeStyle.sizes.lowerBound
        case .standardCode: codeSize != CodeStyle().size
        case .showCommands: false
        case .openOnGitHub, .openPullRequest, .goToFile, .toggleSidebar, .openSettings: true
        }
    }

    private var hasCommentsToPost: Bool { session.desk.review?.unpostedComments.isEmpty == false }

    private func run(_ command: WindowCommand) {
        if command == .openSettings { openSettings() } else { session.perform(command) }
    }
}

private extension ReadingSession {
    /// Whether a command is worth finding by name, and possible now. Nobody looks up "next line".
    func offers(_ command: ReadingCommand) -> Bool {
        switch command {
        case .move(.changes), .move(.files): true
        case .move, .movePages, .markLines, .centre, .cancel, .undo: false
        case .editComment, .deleteComment, .moveToComment: !ownComments.isEmpty
        case .moveToDiscussion: desk.conversation?.discussions.contains(where: \.isInDiff) == true
        case .showMore: reader.focusedPane.cursor?.position != nil
        case .openInEditor: reader.currentFile.map { $0.change != .removed } == true
        case .moveToMatch: reader.matches != nil
        case .focus, .focusNextPane, .zoomPane, .makePanesEqual, .movePane, .closePane, .closeOtherPanes: reader.openPanes.count > 1
        case .turnTab: reader.focusedPane.tabs.paths.count > 1
        case .closeTab: !reader.focusedPane.tabs.isEmpty
        case .toggleWholeDiff, .toggleFold, .foldAll, .unfoldAll: !reader.usesTabs
        default: true
        }
    }
}
