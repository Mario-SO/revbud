import DesignSystem
import Reviews
import SwiftUI

/// Writes a comment with the marked lines still in view above the keyboard.
struct ComposerSheet: View {
    @Environment(ReviewDesk.self) private var desk
    @Environment(Markup.self) private var markup
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    quote
                    TextField("What should change?", text: text, axis: .vertical)
                        .tint(PaletteStyle.palette(\.pen))
                        .focused($isFocused)
                }
                .padding()
            }
            .navigationTitle(isRewriting ? "Edit comment" : "New comment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { markup.clear() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { markup.save(to: desk) }
                        .tint(PaletteStyle.palette(\.pen))
                        .disabled(markup.draft?.isWritten != true)
                }
                if let comment = markup.draft?.comment {
                    ToolbarItem(placement: .destructiveAction) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            desk.remove(comment)
                            markup.clear()
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(markup.draft?.isWritten == true)
        .onAppear { isFocused = true }
    }

    private var isRewriting: Bool { markup.draft?.comment != nil }

    private var text: Binding<String> {
        Binding { markup.draft?.text ?? "" } set: { markup.draft?.text = $0 }
    }

    private var quote: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(markup.draft?.passage?.lines.prefix(4) ?? []) { CodeText($0).lineLimit(1) }
        }
        .font(.caption.monospaced())
        .padding(.leading, 12)
        .overlay(alignment: .leading) { Rectangle().fill(.palette(\.pen)).frame(width: 3) }
    }
}
