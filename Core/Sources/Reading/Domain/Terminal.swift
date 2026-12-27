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
        Terminal("Rex", id: "com.superlogical.rex", neovim: inRex),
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

    /// Rex keeps its tabs in sessions, which its command opens them in. The command is inside the
    /// app and may not be in the `PATH`. Only the app knows which session is on screen, and it
    /// says so to AppleScript, which macOS asks the person about once. Without an answer, or while
    /// it shows a session of another computer, the first one of this Mac gets the tab.
    ///
    /// The variables would send the command to another server or session than the app's, when
    /// revbud was itself opened from a terminal.
    private static let inRex = #"""
    unset XDG_RUNTIME_DIR REX_SERVER REX_CLIENT REX_BLOCK
    app="$(osascript -e 'POSIX path of (path to application id "com.superlogical.rex")')" || exit 1
    rex="$app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
    open -a "$app" || exit 1
    session="$(osascript -e 'tell application id "com.superlogical.rex"' -e 'if not remote of current session then get id of current session' -e 'end tell' 2>/dev/null | sed 's|.*/||')"
    [ -n "$session" ] || session="$("$rex" ls --quiet --short=false | head -n 1)"
    if [ -n "$session" ]; then
        "$rex" run --session "$session" --cwd {folder} --shell=none -- \#(inShell) || exit 1
    else
        session="$("$rex" new --cwd {folder} --shell=none -- \#(inShell))" || exit 1
    fi
    osascript -e 'on run argv' -e 'tell application id "com.superlogical.rex" to show (first session whose id ends with (item 1 of argv))' -e 'end run' "$session" 2>/dev/null || true
    """#
}
