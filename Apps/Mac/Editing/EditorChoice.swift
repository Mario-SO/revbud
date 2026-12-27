import AppKit
import Reading
import SwiftUI
import UniformTypeIdentifiers

/// What can open a line: an app that takes a link, Neovim in a terminal, or a command.
enum EditorChoice: Hashable, Identifiable {
    case editor(Editor)
    case neovim
    case ownCommand

    init?(id: String) {
        switch id {
        case Self.neovim.id: self = .neovim
        case Self.ownCommand.id: self = .ownCommand
        default:
            guard let editor = Editor.all.first(where: { $0.id == id }) else { return nil }
            self = .editor(editor)
        }
    }

    var id: String {
        switch self {
        case .editor(let editor): editor.id
        case .neovim: "neovim"
        case .ownCommand: "command"
        }
    }

    var name: String {
        switch self {
        case .editor(let editor): editor.name
        case .neovim: "Neovim"
        case .ownCommand: String(localized: "A command of your own")
        }
    }

    /// The command that opens a line, for what has no links.
    var command: EditorCommand? {
        switch self {
        case .editor: nil
        case .neovim: EditorPreference.terminal.neovim
        case .ownCommand: EditorCommand(UserDefaults.standard.string(forKey: EditorPreference.commandKey) ?? "")
        }
    }

    /// The editors on this Mac. Only the terminal knows whether Neovim is, so it is always there.
    static var offered: [EditorChoice] {
        Editor.all.filter { $0.app != nil }.map(EditorChoice.editor) + [.neovim, .ownCommand]
    }
}

extension Editor {
    fileprivate var app: URL? { NSWorkspace.shared.urlForApplication(toOpen: scheme) }
}

extension Terminal {
    fileprivate var app: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }

    static var installed: [Terminal] { all.filter { $0.app != nil } }

    /// Whether macOS opens commands with it.
    var isDefault: Bool { app != nil && app == NSWorkspace.shared.urlForApplication(toOpen: .unixExecutable) }
}

/// The icon people know an editor by. Its name is always beside it, so VoiceOver skips it.
struct EditorIcon: View {
    private enum Picture {
        case app(NSImage), neovim, command
    }

    private let picture: Picture
    private let size: CGFloat

    init(_ choice: EditorChoice, size: CGFloat) {
        self.size = size
        picture = switch choice {
        case .editor(let editor): .app(Self.icon(of: editor.app, size: size))
        case .neovim: .neovim
        case .ownCommand: .command
        }
    }

    init(_ terminal: Terminal, size: CGFloat) {
        self.size = size
        picture = .app(Self.icon(of: terminal.app, size: size))
    }

    var body: some View {
        Group {
            switch picture {
            case .app(let icon): Image(nsImage: icon)
            case .neovim: Image(decorative: "neovim").resizable().scaledToFit().padding(size * 0.08)
            case .command: Image(systemName: "chevron.left.forwardslash.chevron.right").font(.system(size: size * 0.5, weight: .medium))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Menus draw a picture at its own size, whatever the frame says.
    private static func icon(of app: URL?, size: CGFloat) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: app?.path(percentEncoded: false) ?? "")
        icon.size = NSSize(width: size, height: size)
        return icon
    }
}
