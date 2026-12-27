import Foundation
import Reading

/// Which editor opens a line, and where the projects are. Kept between reviews.
enum EditorPreference {
    /// The `id` of an `EditorChoice`.
    static let chosenKey = "editor"
    static let commandKey = "editorCommand"
    /// The `id` of the `Terminal` Neovim opens in.
    static let terminalKey = "editorTerminal"
    static let checkoutsKey = "checkouts"

    static var chosen: EditorChoice? {
        get { UserDefaults.standard.string(forKey: chosenKey).flatMap(EditorChoice.init) }
        set { UserDefaults.standard.set(newValue?.id, forKey: chosenKey) }
    }

    /// The one that was chosen, or else the Mac's own default. When that is Apple's, nobody may
    /// ever have set it, so another one that was installed is the better guess.
    static var terminal: Terminal {
        let installed = Terminal.installed
        let chosen = UserDefaults.standard.string(forKey: terminalKey)
        return installed.first { $0.id == chosen }
            ?? installed.first { $0 != .apple && $0.isDefault }
            ?? installed.first
            ?? .apple
    }

    static var checkouts: Checkouts {
        get { UserDefaults.standard.string(forKey: checkoutsKey).flatMap(Checkouts.init) ?? Checkouts() }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: checkoutsKey) }
    }
}
