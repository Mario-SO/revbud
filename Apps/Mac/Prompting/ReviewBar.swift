import DesignSystem
import Prompts
import Reviews
import SwiftUI

/// The one piece of glass over the code: every comment by number, and the way out.
struct ReviewBar: View {
    let review: Review
    @Binding var target: DiffTarget?

    @Environment(Markup.self) private var markup
    @State private var isPreviewing = false

    var body: some View {
        let prompt = FixPrompt(for: review)

        if prompt != nil || markup.draft == nil {
            bar(for: prompt)
        }
    }

    private func bar(for prompt: FixPrompt?) -> some View {
        HStack(spacing: 12) {
            if let prompt {
                numbers
                Button("View prompt") { isPreviewing = true }
                    .buttonStyle(.borderless)
                    .popover(isPresented: $isPreviewing, arrowEdge: .top) { PromptPreview(prompt: prompt) }
                CopyPromptButton(prompt: prompt)
            } else {
                Text(markup.selection == nil ? "Drag across lines, then press C to comment" : "Press C to comment")
                    .foregroundStyle(.palette(\.text))
                    .padding(.trailing, 7)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 7)
        .frame(height: 44)
        .glassEffect(.regular, in: .capsule)
    }

    private var numbers: some View {
        HStack(spacing: 6) {
            ForEach(review.comments.prefix(12)) { comment in
                Button { target = DiffTarget(comment) } label: {
                    CommentNumber(markup.number(of: comment, in: review))
                }
                .buttonStyle(.plain)
                .help(comment.text)
            }
            if review.comments.count > 12 {
                Text("+\(review.comments.count - 12)").font(.caption)
            }
        }
    }
}
