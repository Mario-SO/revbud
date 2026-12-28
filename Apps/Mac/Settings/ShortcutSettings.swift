import DesignSystem
import SwiftUI

/// Every key, to read at leisure. `?` shows the same list over the diff.
struct ShortcutSettings: View {
    @State private var search = ""

    var body: some View {
        let groups = ShortcutGroup.all.compactMap { $0.found(by: search) }

        Form {
            Section {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.palette(\.secondaryText)).accessibilityHidden(true)
                    TextField("Search", text: $search, prompt: Text("Find a command or a key"))
                        .labelsHidden()
                        .textFieldStyle(.plain)
                }
                .slimScrollBar()
            }
            ForEach(groups) { group in
                Section(group.title) {
                    ForEach(group.shortcuts) { shortcut in
                        LabeledContent(shortcut.title) { ShortcutKeys(shortcut: shortcut) }
                    }
                }
            }
            if groups.isEmpty {
                Text("Nothing has that name or key").foregroundStyle(.palette(\.secondaryText))
            }
        }
    }
}

private extension ShortcutGroup {
    /// Nil when nothing in it matches.
    func found(by search: String) -> ShortcutGroup? {
        guard !search.isEmpty else { return self }
        let found = shortcuts.filter { shortcut in
            [shortcut.title, shortcut.keys, shortcut.menuKeys].contains { $0?.localizedStandardContains(search) == true }
        }
        return found.isEmpty ? nil : ShortcutGroup(title: title, shortcuts: found)
    }
}
