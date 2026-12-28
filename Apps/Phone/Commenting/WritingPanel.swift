import DesignSystem
import Reviews
import SwiftUI

/// The same comment, with the keyboard.
struct WritingPanel: View {
    let session: ReadingSession

    @FocusState private var isFocused: Bool
    @State private var isLeaving = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DraftHeading(session: session) {}
            TextField("What should change?", text: text, axis: .vertical)
                .font(.body)
                .foregroundStyle(.palette(\.text))
                .tint(PaletteStyle.palette(\.pen))
                .lineLimit(2...6)
                .focused($isFocused)
                .padding(.horizontal, 6)
            HStack(spacing: 8) {
                Button("Cancel") { if session.markup.draft?.hasNewWords == true { isLeaving = true } else { session.cancel() } }
                    .buttonStyle(.quiet)
                    .confirmationDialog("Discard what you wrote?", isPresented: $isLeaving, titleVisibility: .visible) {
                        Button("Discard", role: .destructive) { session.cancel() }
                        Button("Keep writing", role: .cancel) {}
                    }
                if let comment = session.markup.draft?.comment {
                    Button("Delete", role: .destructive) { session.delete(comment) }.buttonStyle(.quiet)
                } else {
                    Button("Speak") { session.speak() }.buttonStyle(.quiet)
                }
                Spacer(minLength: 0)
                Button("Save") { session.save() }
                    .buttonStyle(.mainAction)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .fixedSize()
                    .disabled(session.markup.draft?.isWritten != true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .onAppear { isFocused = true }
    }

    private var text: Binding<String> {
        Binding { session.markup.draft?.text ?? "" } set: { session.markup.draft?.text = $0 }
    }
}
