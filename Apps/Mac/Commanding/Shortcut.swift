import Reading

/// Something to do and the keys for it, for every place that lists them.
struct Shortcut: Identifiable {
    var title: String
    /// The keys that follow Vim. They work while the diff has the keyboard.
    var keys: String?
    /// The shortcut in the menus, which works anywhere in the window.
    var menuKeys: String?

    var id: String { title }
}

extension Shortcut {
    init(_ binding: KeyBinding) {
        self.init(title: binding.title, keys: binding.keys, menuKeys: binding.command.menuShortcut?.text)
    }

    init(_ command: WindowCommand) {
        self.init(title: command.title, menuKeys: command.shortcut?.text)
    }
}

struct ShortcutGroup: Identifiable {
    let title: String
    let shortcuts: [Shortcut]

    var id: String { title }
}

extension ShortcutGroup {
    /// Every key there is, once. Panes come late because they are the longest group, which
    /// leaves columns of about the same height.
    static let all: [ShortcutGroup] = {
        var groups = KeyBinding.Group.allCases.map { group in
            ShortcutGroup(title: group.rawValue, shortcuts: KeyBinding.all.filter { $0.group == group }.map { Shortcut($0) })
        }
        groups.insert(ShortcutGroup("Review") { $0.isAboutReview }, at: groups.count - 1)
        groups.append(ShortcutGroup("Window") { !$0.isAboutReview })
        return groups
    }()

    private init(_ title: String, of isIncluded: (WindowCommand) -> Bool) {
        self.init(title: title, shortcuts: WindowCommand.allCases.filter { isIncluded($0) && $0.shortcut != nil }.map { Shortcut($0) })
    }
}
