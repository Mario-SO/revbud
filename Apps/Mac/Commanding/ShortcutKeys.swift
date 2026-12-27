import SwiftUI

/// The keys for one thing to do: the menu's shortcut, then the keys that follow Vim.
struct ShortcutKeys: View {
    let shortcut: Shortcut

    var body: some View {
        HStack(spacing: 10) {
            if let menuKeys = shortcut.menuKeys { KeyCaps(menuKeys) }
            if let keys = shortcut.keys { KeyCaps(keys) }
        }
    }
}
