import DesignSystem
import Reading
import SwiftUI

/// Finds text in the diff. It stays out of the way in the corner while matches are read.
struct SearchBar: View {
    @Environment(ReadingSession.self) private var session
    @Environment(Reader.self) private var reader
    @State private var text = ""
    @State private var searching: Task<Void, Never>?
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.palette(\.secondaryText))
            TextField("Search the diff", text: $text)
                .textFieldStyle(.plain)
                .foregroundStyle(.palette(\.text))
                .focused($isFocused)
                .onSubmit(read)
                .frame(width: 200)
            Text(count)
                .monospacedDigit()
                .foregroundStyle(.palette(\.secondaryText))
                .fixedSize()
            QuietButton("Previous match", systemImage: "chevron.up") { reader.moveToMatch(backwards: true) }
            QuietButton("Next match", systemImage: "chevron.down") { reader.moveToMatch() }
            QuietButton("Close search", systemImage: "xmark", action: close)
        }
        .font(.system(size: 13))
        .padding(.leading, 12)
        .padding(.trailing, 5)
        .frame(height: 38)
        .glassEffect(.regular, in: .rect(cornerRadius: 12))
        .padding(.top, WindowLayout.headerHeight + 8)
        .padding(.trailing, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .onAppear {
            text = reader.matches?.text ?? ""
            // With several panes open it isn't ready for the keyboard right away.
            Task { isFocused = true }
        }
        .onChange(of: session.searches) { isFocused = true }
        .onChange(of: text) { search() }
        .onKeyPress(.escape) { close(); return .handled }
    }

    /// Waits for a pause as short as between two letters, so a big diff isn't searched for each.
    private func search() {
        searching?.cancel()
        searching = Task {
            guard (try? await Task.sleep(for: .milliseconds(60))) != nil else { return }
            await reader.search(for: text)
        }
    }

    private var count: String {
        guard let matches = reader.matches else { return "" }
        guard !matches.places.isEmpty else { return "No matches" }
        guard let cursor = reader.focusedPane.cursor,
              let index = matches.places.firstIndex(where: { $0.isAt(cursor.position, in: cursor.path) })
        else { return "\(matches.places.count)" }
        return "\(index + 1) of \(matches.places.count)"
    }

    /// Return goes to the first match and gives the keyboard back, so `n` and `N` go on from there.
    private func read() {
        Task {
            await searching?.value
            // Stays open to say that there are none.
            guard reader.matches?.places.isEmpty != true else { return }
            reader.moveToMatch()
            session.panel = nil
        }
    }

    private func close() {
        searching?.cancel()
        reader.endSearch()
        session.panel = nil
    }
}
