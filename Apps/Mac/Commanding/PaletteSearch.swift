import PullRequests
import Reading
import Reviews

/// A file to go to, as the palette lists it.
struct PaletteFile: Identifiable {
    let file: ChangedFile
    let isViewed: Bool
    let isHidden: Bool

    var id: String { file.path }
}

/// One row of the palette.
struct PaletteChoice: Identifiable {
    enum Content {
        case file(PaletteFile)
        case command(PaletteCommand)
    }

    let content: Content
    fileprivate let text: FuzzyText
    /// The letters that were found, counted from the start of the path or the title.
    fileprivate(set) var matches: Set<Int> = []

    var id: String {
        switch content {
        case .file(let file): file.id
        case .command(let command): command.id
        }
    }

    init(_ file: PaletteFile) {
        content = .file(file)
        text = FuzzyText(path: file.file.path)
    }

    init(_ command: PaletteCommand) {
        content = .command(command)
        text = FuzzyText(command.shortcut.title)
    }
}

/// What was typed in the palette, what that finds, and which of it is selected. They change
/// together, so the list is never a step behind the field.
struct PaletteSearch {
    struct Section: Identifiable {
        let title: String
        var choices: [PaletteChoice]

        var id: String { title }
    }

    /// Everything there is to choose from.
    private let choices: [PaletteChoice]
    /// The file being read, which a line number alone is about.
    private let currentPath: String?

    var text = "" { didSet { find() } }
    private(set) var sections: [Section] = []
    /// The line asked for with `:120`.
    private(set) var line: Int?
    private var selectedIndex = 0

    init(_ files: [PaletteFile], currentPath: String?) {
        choices = files.map(PaletteChoice.init)
        self.currentPath = currentPath
        find()
    }

    init(_ commands: [PaletteCommand]) {
        choices = commands.map(PaletteChoice.init)
        currentPath = nil
        find()
    }

    var count: Int { choices.count }
    /// The text without the line number.
    var term: String {
        guard line != nil || text.hasSuffix(":"), let colon = text.lastIndex(of: ":") else { return text }
        return String(text[..<colon])
    }

    private var found: [PaletteChoice] { sections.flatMap(\.choices) }

    var selected: PaletteChoice? {
        let found = found
        return found.indices.contains(selectedIndex) ? found[selectedIndex] : nil
    }

    var isFirstSelected: Bool { selectedIndex == 0 }

    /// Goes round at the ends, like the lists people know from their editor.
    mutating func select(by count: Int) {
        let total = found.count
        if total > 0 { selectedIndex = (selectedIndex + count + total) % total }
    }

    mutating func select(_ choice: PaletteChoice) {
        if let index = found.firstIndex(where: { $0.id == choice.id }) { selectedIndex = index }
    }
}

private extension PaletteSearch {
    mutating func find() {
        selectedIndex = 0
        line = isAboutFiles ? text.lastIndex(of: ":").flatMap { Int(text[text.index(after: $0)...]) } : nil

        let pattern = FuzzyPattern(term)
        if !pattern.isEmpty {
            let ranked = pattern.ranked(choices, by: \.text).map { choice, match in
                var choice = choice
                choice.matches = match.offsets
                return choice
            }
            // There is always a heading, so the first letter typed doesn't push the rows up.
            sections = [Section(title: isAboutFiles ? "Files" : "Commands", choices: ranked)]
        } else if line != nil {
            sections = [Section(title: "This file", choices: choices.filter { $0.id == currentPath })]
        } else {
            sections = isAboutFiles ? filesToRead : commandsByGroup
        }
    }

    var isAboutFiles: Bool {
        if case .file = choices.first?.content { true } else { false }
    }

    /// What is left to read, or everything once nothing is.
    var filesToRead: [Section] {
        let left = choices.filter {
            guard case .file(let file) = $0.content else { return false }
            return !file.isViewed && !file.isHidden
        }
        return [left.isEmpty ? Section(title: "All files", choices: choices) : Section(title: "Not viewed yet", choices: left)]
    }

    var commandsByGroup: [Section] {
        choices.reduce(into: []) { sections, choice in
            guard case .command(let command) = choice.content else { return }
            if sections.last?.title == command.group {
                sections[sections.count - 1].choices.append(choice)
            } else {
                sections.append(Section(title: command.group, choices: [choice]))
            }
        }
    }
}
