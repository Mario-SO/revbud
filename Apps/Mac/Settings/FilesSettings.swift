import DesignSystem
import PullRequests
import Reading
import SwiftUI

/// Which files to leave out of the list and the diff.
struct FilesSettings: View {
    @FileFilterPreference private var filter

    var body: some View {
        Form {
            Section {
                ForEach(FileKind.allCases, id: \.self) { kind in
                    choice(kind.label, kind.explanation, isOn: $filter.shows(kind))
                }
                choice("Viewed", "Files you marked as viewed.", isOn: $filter.showsViewedFiles)
            } header: {
                Text("Files to show")
            } footer: {
                Text("The file list says how many are hidden, and can show them. Files you commented on are never hidden.")
                    .foregroundStyle(.palette(\.secondaryText))
            }

            Section {
                ForEach(filter.hiddenPatterns, id: \.self) { pattern in
                    PatternRow(pattern: pattern, others: filter.hiddenPatterns) { replace(pattern, with: $0) }
                }
                NewPatternRow(patterns: filter.hiddenPatterns) { filter.hide($0) }
            } header: {
                Text("Patterns to hide in every project")
            } footer: {
                PatternExamples()
            }

            ForEach(filter.hiddenPaths.repositories, id: \.self, content: hiddenPaths)
            if filter.hiddenPaths.repositories.isEmpty {
                Section("Hidden in one project") {
                    Text("Right-click a file or a folder in a pull request to hide it in that project.")
                        .foregroundStyle(.palette(\.secondaryText))
                }
            }
        }
    }

    private func hiddenPaths(in project: String) -> some View {
        Section("Hidden in \(project)") {
            ForEach(filter.hiddenPaths[project], id: \.self) { path in
                HStack {
                    Text(path)
                        .font(.system(size: 12.5, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(path)
                    Spacer()
                    QuietButton("Stop hiding “\(path)”", systemImage: "minus.circle") {
                        filter.hiddenPaths.stopHiding(path, in: project)
                    }
                }
            }
        }
    }

    private func choice(_ title: LocalizedStringKey, _ explanation: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
            Text(explanation).foregroundStyle(.palette(\.secondaryText))
        }
    }

    /// Nil takes the pattern away.
    private func replace(_ pattern: String, with new: String?) {
        guard let index = filter.hiddenPatterns.firstIndex(of: pattern) else { return }
        if let new { filter.hiddenPatterns[index] = new } else { filter.hiddenPatterns.remove(at: index) }
    }
}

/// Patterns are easier to copy than to read about.
private struct PatternExamples: View {
    private let examples: KeyValuePairs<String, LocalizedStringKey> = [
        "*.snap": "Files with this ending",
        "fixtures/": "A folder, wherever it is",
        "/docs/": "A folder at the top only",
        "src/**/mocks": "At any depth inside src",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Written as in .gitignore:")
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 3) {
                ForEach(examples, id: \.key) { example in
                    GridRow {
                        Text(verbatim: example.key)
                            .fontDesign(.monospaced)
                            .textSelection(.enabled)
                        Text(example.value)
                    }
                }
            }
        }
        .foregroundStyle(.palette(\.secondaryText))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A pattern that can be changed where it is. An edit that makes no sense is not kept.
private struct PatternRow: View {
    let pattern: String
    let others: [String]
    let change: (String?) -> Void

    @State private var text: String
    @FocusState private var isFocused: Bool

    init(pattern: String, others: [String], change: @escaping (String?) -> Void) {
        self.pattern = pattern
        self.others = others
        self.change = change
        _text = State(initialValue: pattern)
    }

    var body: some View {
        HStack {
            PatternField(text: $text, problem: problem)
                .focused($isFocused)
                .onSubmit(save)
                .onChange(of: isFocused) { if !isFocused { save() } }
            QuietButton("Remove this pattern", systemImage: "minus.circle") { change(nil) }
        }
    }

    private var problem: String? { text == pattern ? nil : PatternProblem.explanation(of: text, among: others) }

    private func save() {
        guard text != pattern else { return }
        if problem == nil { change(text.trimmingCharacters(in: .whitespaces)) } else { text = pattern }
    }
}

private struct NewPatternRow: View {
    let patterns: [String]
    let add: (String) -> Void

    @State private var text = ""

    var body: some View {
        HStack {
            PatternField(text: $text, problem: text.isEmpty ? nil : problem).onSubmit(save)
            Button("Add", action: save).disabled(problem != nil)
        }
    }

    private var problem: String? { PatternProblem.explanation(of: text, among: patterns) }

    private func save() {
        guard problem == nil else { return }
        add(text.trimmingCharacters(in: .whitespaces))
        text = ""
    }
}

private struct PatternField: View {
    @Binding var text: String
    let problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            TextField("Pattern", text: $text, prompt: Text("Add a pattern"))
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(.system(size: 12.5, design: .monospaced))
                .autocorrectionDisabled()
            if let problem {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(.palette(\.removed))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private enum PatternProblem {
    /// Nil when the pattern can be used.
    static func explanation(of text: String, among patterns: [String]) -> String? {
        if patterns.contains(text.trimmingCharacters(in: .whitespaces)) { return "This pattern is already in the list." }

        do throws(GlobPattern.Problem) {
            _ = try GlobPattern(text)
            return nil
        } catch {
            return switch error {
            case .empty: "Write the name of a file or a folder."
            case .hidesEverything: "This would hide every file."
            case .bringsBack: "Patterns can only hide files, so they can’t start with !"
            }
        }
    }
}

private extension FileKind {
    var explanation: LocalizedStringKey {
        switch self {
        case .generated: "Lockfiles, build output, snapshots, copied libraries, and files that say a tool wrote them."
        case .test: "Unit, end-to-end and interface tests, with their fixtures and mocks."
        case .documentation: "Markdown and other text, licenses, changelogs and the docs folder."
        }
    }
}
