/// A terminal that opens Neovim at a line. Terminals have no links for that, so each has a command.
public struct Terminal: Hashable, Sendable, Identifiable {
    /// The bundle identifier of the app, which says whether it is installed.
    public let id: String
    public let name: String
    public let neovim: EditorCommand

    private init(_ name: String, id: String, neovim: String) {
        self.id = id
        self.name = name
        self.neovim = EditorCommand(neovim)
    }

    /// Those people chose to install come before the one every Mac has.
    public static let all: [Terminal] = [
        Terminal("Ghostty", id: "com.mitchellh.ghostty", neovim: "open -na Ghostty --args --quit-after-last-window-closed=true --working-directory={folder} -e \(inShell)"),
        Terminal("WezTerm", id: "com.github.wez.wezterm", neovim: "open -na WezTerm --args start --cwd {folder} -- \(inShell)"),
        Terminal("kitty", id: "net.kovidgoyal.kitty", neovim: "open -na kitty --args --directory {folder} \(inShell)"),
        Terminal("Alacritty", id: "org.alacritty", neovim: "open -na Alacritty --args --working-directory {folder} -e \(inShell)"),
        Terminal("iTerm", id: "com.googlecode.iterm2", neovim: asFile(for: "iTerm")),
        apple,
    ]

    public static let apple = Terminal("Terminal", id: "com.apple.Terminal", neovim: asFile(for: "Terminal"))

    /// Through a login shell, which knows where Neovim is and what its plugins need. The line goes
    /// in with `-c`, because Ghostty keeps arguments that start with `+` for itself.
    private static let inShell = "/bin/zsh -lic 'exec nvim -c \"$0\" \"$1\"' {line} {file}"

    /// For a terminal that takes no command, only a file to run.
    private static func asFile(for app: String) -> String {
        #"script="$(mktemp -d)/nvim.command"; printf '#!/bin/zsh -li\ncd %q\nexec nvim -c %q %q\n' {folder} {line} {file} > "$script"; chmod +x "$script"; open -a "# + app + #" "$script""#
    }
}
