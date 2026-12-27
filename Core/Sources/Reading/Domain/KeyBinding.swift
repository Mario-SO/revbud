/// One key going down, with or without Control.
public struct Keystroke: Hashable, Sendable {
    public let character: Character
    public let isControl: Bool

    public init(_ character: Character, isControl: Bool = false) {
        self.character = character
        self.isControl = isControl
    }

    /// Reads `gg`, `]c` and `⌃w v`.
    static func sequence(_ text: String) -> [Keystroke] {
        var strokes: [Keystroke] = []
        var isControl = false

        for character in text where character != " " {
            if character == "⌃" {
                isControl = true
            } else {
                strokes.append(Keystroke(character, isControl: isControl))
                isControl = false
            }
        }
        return strokes
    }
}

/// What some keys do, and how to say so in the list of keys.
public struct KeyBinding: Hashable, Sendable, Identifiable {
    public enum Group: String, CaseIterable, Sendable {
        case moving = "Moving"
        case commenting = "Commenting"
        case files = "Files"
        case searching = "Searching"
        case panes = "Panes"
    }

    public let keys: String
    public let title: String
    public let group: Group
    public let command: ReadingCommand
    let strokes: [Keystroke]

    public var id: String { keys }

    init(_ keys: String, _ title: String, _ group: Group, _ command: ReadingCommand) {
        self.keys = keys
        self.title = title
        self.group = group
        self.command = command
        strokes = Keystroke.sequence(keys)
    }
}

extension KeyBinding {
    /// The keys follow Vim, and Vim's diff mode, wherever it has a key for the same thing.
    public static let all: [KeyBinding] = [
        KeyBinding("j", "Next line", .moving, .move(.lines(1))),
        KeyBinding("k", "Previous line", .moving, .move(.lines(-1))),
        KeyBinding("⌃d", "Half a screen down", .moving, .movePages(1)),
        KeyBinding("⌃u", "Half a screen up", .moving, .movePages(-1)),
        KeyBinding("gg", "Top, or line 40 with 40gg", .moving, .move(.toTop)),
        KeyBinding("G", "Bottom, or line 40 with 40G", .moving, .move(.toBottom)),
        KeyBinding("]c", "Next change", .moving, .move(.changes(1))),
        KeyBinding("[c", "Previous change", .moving, .move(.changes(-1))),
        KeyBinding("h", "Old side, when side by side", .moving, .move(.toSide(.old))),
        KeyBinding("l", "New side, when side by side", .moving, .move(.toSide(.new))),
        KeyBinding("zz", "Put the line in the middle", .moving, .centre),

        KeyBinding("c", "Comment on the marked lines, or this one", .commenting, .comment),
        KeyBinding("C", "Comment on the file", .commenting, .commentOnFile),
        KeyBinding("gc", "Comment on the whole pull request", .commenting, .commentOnPullRequest),
        KeyBinding("J", "Mark lines downwards", .commenting, .markLines(1)),
        KeyBinding("K", "Mark lines upwards", .commenting, .markLines(-1)),
        KeyBinding("V", "Mark lines as you move", .commenting, .mark),
        KeyBinding("e", "Edit the comment on this line", .commenting, .editComment),
        KeyBinding("dc", "Delete the comment on this line", .commenting, .deleteComment),
        KeyBinding("u", "Undo", .commenting, .undo),
        KeyBinding("]n", "Next comment", .commenting, .moveToComment(backwards: false)),
        KeyBinding("[n", "Previous comment", .commenting, .moveToComment(backwards: true)),
        KeyBinding("]t", "Next thread from GitHub", .commenting, .moveToDiscussion(backwards: false)),
        KeyBinding("[t", "Previous thread from GitHub", .commenting, .moveToDiscussion(backwards: true)),
        KeyBinding("i", "Description, comments and checks", .commenting, .toggleConversation),
        KeyBinding("y", "Copy the marked lines, or this one", .commenting, .copyLines),

        KeyBinding("]f", "Next file", .files, .move(.files(1))),
        KeyBinding("[f", "Previous file", .files, .move(.files(-1))),
        KeyBinding("m", "Mark as viewed", .files, .toggleViewed),
        KeyBinding("za", "Fold or unfold the file", .files, .toggleFold),
        KeyBinding("zM", "Fold every file", .files, .foldAll),
        KeyBinding("zR", "Unfold every file", .files, .unfoldAll),
        KeyBinding("zo", "Show more lines around this change", .files, .showMore),
        KeyBinding("zO", "The whole file, or its changes alone", .files, .toggleWholeFile),
        KeyBinding("w", "Show or hide whitespace changes", .files, .toggleWhitespace),
        KeyBinding("gf", "Open this line in your editor", .files, .openInEditor),
        KeyBinding("t", "Unified or side by side", .files, .toggleSplitDiff),
        KeyBinding("f", "This file alone, or all files", .files, .toggleWholeDiff),
        KeyBinding("Y", "Copy the file’s path", .files, .copyPath),

        KeyBinding("/", "Search the diff", .searching, .search),
        KeyBinding("n", "Next match", .searching, .moveToMatch(backwards: false)),
        KeyBinding("N", "Previous match", .searching, .moveToMatch(backwards: true)),
        KeyBinding("?", "Show these keys", .searching, .showKeys),

        KeyBinding("⌃w v", "Split to the right", .panes, .split(.right)),
        KeyBinding("⌃w s", "Split down", .panes, .split(.down)),
        KeyBinding("⌃w h", "Pane on the left, then the file list", .panes, .focus(.left)),
        KeyBinding("⌃w j", "Pane below", .panes, .focus(.down)),
        KeyBinding("⌃w k", "Pane above", .panes, .focus(.up)),
        KeyBinding("⌃w l", "Pane on the right", .panes, .focus(.right)),
        KeyBinding("⌃w w", "Next pane", .panes, .focusNextPane),
        KeyBinding("⌃w z", "Zoom this pane", .panes, .zoomPane),
        KeyBinding("⌃w H", "Move this pane to the left side", .panes, .movePane(.left)),
        KeyBinding("⌃w J", "Move this pane to the bottom", .panes, .movePane(.down)),
        KeyBinding("⌃w K", "Move this pane to the top", .panes, .movePane(.up)),
        KeyBinding("⌃w L", "Move this pane to the right side", .panes, .movePane(.right)),
        KeyBinding("⌃w =", "Make panes equal", .panes, .makePanesEqual),
        KeyBinding("⌃w q", "Close this pane", .panes, .closePane),
        KeyBinding("⌃w o", "Close the other panes", .panes, .closeOtherPanes),
        KeyBinding("gt", "Next tab, or tab 3 with 3gt", .panes, .turnTab(1)),
        KeyBinding("gT", "Previous tab", .panes, .turnTab(-1)),
        KeyBinding("⌃w c", "Close this tab", .panes, .closeTab),
    ]
}
