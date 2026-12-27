import Reading
import SwiftUI

/// What the menus can do besides a `ReadingCommand`. Those have keys of their own; these are
/// about the review as a whole, or the window.
enum WindowCommand: CaseIterable {
    case copyPrompt, postComments, finishReview, lookAgain, openOnGitHub, openPullRequest
    case goToFile, showCommands, toggleSidebar, biggerCode, smallerCode, standardCode, openSettings

    var title: String {
        switch self {
        case .copyPrompt: "Copy prompt"
        case .postComments: "Post comments to GitHub"
        case .finishReview: "Approve or request changes"
        case .lookAgain: "Check for new commits"
        case .openOnGitHub: "Open on GitHub"
        case .openPullRequest: "Open another pull request"
        case .goToFile: "Go to file"
        case .showCommands: "Show commands"
        case .toggleSidebar: "Show or hide the sidebar"
        case .biggerCode: "Bigger code"
        case .smallerCode: "Smaller code"
        case .standardCode: "Standard code size"
        case .openSettings: "Settings"
        }
    }

    var isAboutReview: Bool {
        switch self {
        case .copyPrompt, .postComments, .finishReview, .lookAgain, .openOnGitHub, .openPullRequest: true
        default: false
        }
    }

    /// Nil for what only the menus and the palette have.
    var shortcut: KeyboardShortcut? {
        switch self {
        case .copyPrompt: KeyboardShortcut("c", modifiers: [.command, .shift])
        case .postComments: KeyboardShortcut("p", modifiers: [.command, .option])
        case .finishReview: nil
        case .lookAgain: KeyboardShortcut("r")
        case .openOnGitHub: KeyboardShortcut("g", modifiers: [.command, .option])
        case .openPullRequest: KeyboardShortcut("o")
        case .goToFile: KeyboardShortcut("p")
        case .showCommands: KeyboardShortcut("k")
        case .toggleSidebar: KeyboardShortcut("/")
        case .biggerCode: KeyboardShortcut("+")
        case .smallerCode: KeyboardShortcut("-")
        case .standardCode: KeyboardShortcut("0")
        case .openSettings: KeyboardShortcut(",")
        }
    }

    /// The shortcut the way menus write it.
    var keys: String { shortcut?.text ?? "" }
}

extension ReadingCommand {
    /// The shortcut in the menus, for those who don't use the keys Vim has for it.
    var menuShortcut: KeyboardShortcut? {
        switch self {
        case .search: KeyboardShortcut("f")
        case .moveToMatch(backwards: false): KeyboardShortcut("g")
        case .moveToMatch(backwards: true): KeyboardShortcut("g", modifiers: [.command, .shift])
        case .toggleViewed: KeyboardShortcut("m", modifiers: [.command, .shift])
        case .openInEditor: KeyboardShortcut("e", modifiers: [.command, .shift])
        case .toggleConversation: KeyboardShortcut("i", modifiers: [.command, .option])
        case .toggleSplitDiff: KeyboardShortcut("u", modifiers: [.command, .option])
        case .toggleWholeDiff: KeyboardShortcut("e")
        case .split(.right): KeyboardShortcut("d")
        case .split(.down): KeyboardShortcut("d", modifiers: [.command, .shift])
        case .focus(.left): KeyboardShortcut(.leftArrow, modifiers: [.command, .option])
        case .focus(.right): KeyboardShortcut(.rightArrow, modifiers: [.command, .option])
        case .focus(.up): KeyboardShortcut(.upArrow, modifiers: [.command, .option])
        case .focus(.down): KeyboardShortcut(.downArrow, modifiers: [.command, .option])
        case .zoomPane: KeyboardShortcut(.return, modifiers: [.command, .shift])
        case .makePanesEqual: KeyboardShortcut("=", modifiers: [.command, .control])
        case .turnTab(1): KeyboardShortcut("]", modifiers: [.command, .shift])
        case .turnTab(-1): KeyboardShortcut("[", modifiers: [.command, .shift])
        // Whichever of the two there is to close: `ReviewCommands` decides.
        case .closeTab: KeyboardShortcut("w")
        case .closePane: KeyboardShortcut("w")
        case .closeOtherPanes: KeyboardShortcut("w", modifiers: [.command, .option])
        default: nil
        }
    }
}

extension KeyboardShortcut {
    /// The way menus write it, such as `⇧⌘D`.
    var text: String {
        let symbols: KeyValuePairs<EventModifiers, String> = [.control: "⌃", .option: "⌥", .shift: "⇧", .command: "⌘"]
        let held = symbols.filter { modifiers.contains($0.key) }.map(\.value).joined()
        let name = switch key {
        case .return: "↩"
        case .leftArrow: "←"
        case .rightArrow: "→"
        case .upArrow: "↑"
        case .downArrow: "↓"
        default: key.character.uppercased()
        }
        return held + name
    }
}
