import Appearance
import DesignSystem
import PullRequests
import Reading
import SwiftUI

/// Narrows the list to the files whose path has these words.
struct FileSearchField: View {
    @Binding var text: String
    let place: FocusState<FileSidebar.Place?>.Binding

    @Environment(Reader.self) private var reader
    @Environment(\.palette) private var palette

    private var isFocused: Bool { place.wrappedValue == .search }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.palette(\.secondaryText))
                .accessibilityHidden(true)
            TextField("Find a file", text: $text, prompt: Text("Find a file").foregroundStyle(.palette(\.secondaryText)))
                .textFieldStyle(.plain)
                .foregroundStyle(.palette(\.text))
                .focused(place, equals: .search)
                .onKeyPress(.downArrow) { goToList() }
                .onKeyPress(.escape) { leave() }
                .onSubmit(openFirst)
            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.palette(\.secondaryText))
            }
        }
        .font(.system(size: 12.5))
        .padding(.horizontal, 7)
        .frame(height: 26)
        .background(.palette(\.raised), in: shape)
        .overlay { shape.strokeBorder(.palette(\.text).opacity(isFocused ? 0.45 : palette.isDark ? 0.08 : 0.1)) }
        .contentShape(shape)
        .onTapGesture { place.wrappedValue = .search }
    }

    private var shape: some InsettableShape { RoundedRectangle(cornerRadius: 7, style: .continuous) }

    private func goToList() -> KeyPress.Result {
        place.wrappedValue = .list
        return .handled
    }

    /// Clears the search first, and leaves the list when there is nothing left to clear.
    private func leave() -> KeyPress.Result {
        if text.isEmpty { reader.isInFileList = false } else { text = "" }
        return .handled
    }

    private func openFirst() {
        guard let file = FileTree(reader.files.found(by: text)).rows().firstFile else { return }
        reader.show(file.path)
        reader.isInFileList = false
    }
}

private extension [FileTree.Row] {
    var firstFile: ChangedFile? {
        lazy.compactMap { if case .file(let file, _) = $0 { file } else { nil } }.first
    }
}
