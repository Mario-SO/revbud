import DesignSystem
import Reading
import SwiftUI

/// Asks what has to be known the first time a line opens in an editor, one thing after the other.
struct EditorPanel: View {
    let question: EditorQuestion

    @Environment(ReadingSession.self) private var session
    @Environment(\.openSettings) private var openSettings
    @AppStorage(SettingsPane.key) private var settingsPane = SettingsPane.gitHub

    @State private var choices = EditorChoice.offered
    @State private var selected = 0
    @State private var isChoosingFolder = false
    @FocusState private var isFocused: Bool

    var body: some View {
        PanelOverDiff(width: 440, close: close) {
            VStack(alignment: .leading, spacing: 0) {
                header
                Rectangle().fill(.palette(\.text).opacity(0.08)).frame(height: 1)
                content
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(.palette(\.text))
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(phases: [.down, .repeat], action: read)
        // It isn't ready for the keyboard right away.
        .onAppear { Task { isFocused = true } }
        .onChange(of: question, initial: true) {
            selected = choices.firstIndex { $0 == EditorPreference.chosen } ?? 0
        }
        .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
            if let folder = try? result.get() { session.use(folder, for: question.place) }
        }
        .fileDialogMessage("Choose the folder of \(project).")
        .fileDialogConfirmationLabel("Use this folder")
        .fileDialogDefaultDirectory(nearProjects)
        .onChange(of: isChoosingFolder) { if !isChoosingFolder { Task { isFocused = true } } }
    }

    private var project: String { session.reader.pullRequest.link.repositoryName }

    /// Beside a project that is known already, or else the home folder.
    private var nearProjects: URL {
        let checkouts = EditorPreference.checkouts
        let known = checkouts.repositories.compactMap { checkouts[$0] }.first
        return known.map { URL(filePath: $0).deletingLastPathComponent() } ?? URL(filePath: "/Users/\(NSUserName())")
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.middle)
                .layoutPriority(1)
            if case .whichEditor(let place) = question {
                Text("\(place.path.split(separator: "/").last ?? ""):\(String(place.line))")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.palette(\.secondaryText))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
            QuietButton("Close", systemImage: "xmark", action: close).focusable(false)
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .frame(height: 46)
        .accessibilityAddTraits(.isHeader)
    }

    private var title: LocalizedStringKey {
        switch question {
        case .whichEditor: "Open files in"
        case .whereIsProject: "Where is \(project)?"
        case .isThisIt: "Is this \(project)?"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch question {
        case .whichEditor:
            EditorChoiceList(choices: choices, selected: $selected, choose: choose)
        case .whereIsProject:
            step("Choose its folder on this Mac. revbud remembers it.") {
                anotherEditor
                mainButton("Choose folder…")
            }
        case .isThisIt(let folder, let place):
            step("\(Text(folder.fromHome).fontWeight(.medium)) has no Git remote for that repository.") {
                Button("Use it anyway") { session.use(folder: folder, for: place) }.focusable(false)
                mainButton("Choose another…")
            }
        }
    }

    private func step(_ words: LocalizedStringKey, @ViewBuilder buttons: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(words)
                .foregroundStyle(.palette(\.secondaryText))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Spacer(minLength: 0)
                buttons()
            }
        }
        .padding(20)
    }

    private var anotherEditor: some View {
        Button("Another editor") { session.panel = .editor(.whichEditor(question.place)) }.focusable(false)
    }

    private func mainButton(_ title: LocalizedStringKey) -> some View {
        Button(action: goOn) {
            HStack {
                Text(title)
                ShortcutHint("↩")
            }
        }
        .buttonStyle(.mainAction)
        .focusable(false)
    }

    // MARK: Answering

    private func read(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .return, press.phase == .down {
            goOn()
            return .handled
        }
        guard case .whichEditor = question else { return .ignored }

        let isControl = press.modifiers.contains(.control)
        switch (press.key, press.characters) {
        case (.downArrow, _), (_, "j"): selected = min(selected + 1, choices.count - 1)
        case (.upArrow, _), (_, "k"): selected = max(selected - 1, 0)
        case ("n", _) where isControl: selected = min(selected + 1, choices.count - 1)
        case ("p", _) where isControl: selected = max(selected - 1, 0)
        case (_, let key):
            guard let number = Int(key), choices.indices.contains(number - 1) else { return .ignored }
            choose(choices[number - 1])
        }
        return .handled
    }

    /// What Return does.
    private func goOn() {
        switch question {
        case .whichEditor: choose(choices[selected])
        case .whereIsProject, .isThisIt: isChoosingFolder = true
        }
    }

    private func choose(_ choice: EditorChoice) {
        EditorPreference.chosen = choice
        // It has to be written first, and Settings has the room for that.
        if choice == .ownCommand, choice.command?.isUsable != true {
            close()
            settingsPane = .editor
            openSettings()
        } else {
            session.open(question.place)
        }
    }

    private func close() { session.panel = nil }
}

/// The editors on this Mac. Chosen with the arrows, by number, or with the pointer.
private struct EditorChoiceList: View {
    let choices: [EditorChoice]
    @Binding var selected: Int
    let choose: (EditorChoice) -> Void

    /// Where the pointer was last. A row under a still pointer must not be selected.
    @State private var pointer: CGPoint?

    private static let rowHeight: CGFloat = 40

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(choices.enumerated()), id: \.element) { index, choice in row(choice, at: index) }
                }
                .padding(6)
                .slimScrollBar()
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: CGFloat(min(choices.count, 10)) * Self.rowHeight + 12)
            .onChange(of: selected) { scroll.scrollTo(choices[selected]) }
        }
    }

    private func row(_ choice: EditorChoice, at index: Int) -> some View {
        Button { choose(choice) } label: {
            HStack(spacing: 11) {
                EditorIcon(choice, size: 24)
                Text(choice.name)
                if let detail = detail(of: choice) {
                    Text(detail).font(.system(size: 12)).foregroundStyle(.palette(\.secondaryText))
                }
                Spacer(minLength: 8)
                if index < 9 { KeyCaps(String(index + 1)) }
            }
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: Self.rowHeight)
            .background(.palette(\.text).opacity(index == selected ? 0.09 : 0), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onContinuousHover(coordinateSpace: .global) { phase in
            guard case .active(let location) = phase else { return }
            if let pointer, pointer != location { selected = index }
            pointer = location
        }
        .accessibilityAddTraits(index == selected ? .isSelected : [])
        .id(choice)
    }

    private func detail(of choice: EditorChoice) -> LocalizedStringKey? {
        switch choice {
        case .editor: nil
        case .neovim: "in \(EditorPreference.terminal.name)"
        case .ownCommand: "for any other editor"
        }
    }
}

extension String {
    /// A path the way a terminal shows it, with `~` for the home folder.
    var fromHome: String {
        let home = "/Users/\(NSUserName())"
        return self == home || hasPrefix(home + "/") ? "~" + dropFirst(home.count) : self
    }
}
