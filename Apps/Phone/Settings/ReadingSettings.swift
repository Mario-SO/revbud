import Appearance
import DesignSystem
import PullRequests
import Reading
import SwiftUI

struct ReadingSettings: View {
    private static let standard = CodeStyle()

    @AppStorage(CodeStylePreference.size) private var size = Self.standard.size
    @AppStorage(CodeStylePreference.showsWordChanges) private var showsWordChanges = Self.standard.showsWordChanges
    @AppStorage(ReadingPreference.hidesWhitespace) private var hidesWhitespace = false
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @AppStorage(ReadingPreference.marksViewed) private var marksViewed = true
    @HiddenKinds private var hiddenKinds

    var body: some View {
        Form {
            Group {
                Section {
                    CodeSample()
                    HStack(spacing: 14) {
                        Image(systemName: "textformat.size.smaller")
                        Slider(value: $size, in: 10...18, step: 0.5) { Text("Code size") }
                            .tint(PaletteStyle.palette(\.text))
                        Image(systemName: "textformat.size.larger")
                    }
                    .foregroundStyle(.palette(\.secondaryText))
                } header: { Text("Code") }

                Section("Changes") {
                    Toggle("Mark changed words", isOn: $showsWordChanges)
                    Toggle("Show whitespace changes", isOn: Binding { !hidesWhitespace } set: { hidesWhitespace = !$0 })
                    Toggle("Show comments from GitHub", isOn: $showsDiscussions)
                }
                Section {
                    Toggle("Generated files", isOn: $hiddenKinds.shows(.generated))
                    Toggle("Tests", isOn: $hiddenKinds.shows(.test))
                    Toggle("Documentation", isOn: $hiddenKinds.shows(.documentation))
                } header: { Text("Files to show") } footer: { Text("A file you commented on always shows.") }
                Section {
                    Toggle("Mark files as viewed", isOn: $marksViewed)
                } footer: { Text("A file counts as viewed once you scrolled to its end.") }
            }
            .raisedRows()
            .foregroundStyle(.palette(\.text))
        }
        .onSurface()
        .navigationTitle("Reading")
        .navigationBarTitleDisplayMode(.inline)
        .usesGreenSwitches()
    }
}

/// A small change at the size it will have.
private struct CodeSample: View {
    @Environment(\.codeStyle) private var style
    @Environment(\.syntaxHighlighter) private var highlighter
    @State private var highlights = SyntaxHighlights.none

    private let file = SamplePullRequest.pullRequest.files[0]

    var body: some View {
        let lines = file.hunks.flatMap(\.lines).dropFirst(8).prefix(5)
        let changes = style.showsWordChanges ? WordChanges(in: file) : .none

        VStack(spacing: 0) {
            ForEach(lines) { line in
                CodeText(line, in: highlights, changes: changes[line.id], tabWidth: 2)
                    .font(style.font)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 3)
                    .background { LineBackground(line.kind, mark: nil) }
            }
        }
        .background(.palette(\.background))
        .clipShape(.rect(cornerRadius: 10, style: .continuous))
        .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
        .task { highlights = await highlighter.highlight(file) }
        .accessibilityHidden(true)
    }
}
