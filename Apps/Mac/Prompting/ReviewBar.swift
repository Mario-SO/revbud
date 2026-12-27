import DesignSystem
import Reading
import Reviews
import SwiftUI

/// The one piece of glass over the code: every comment by number, and the way out.
struct ReviewBar: View {
    let review: Review

    @Environment(Reader.self) private var reader
    @Environment(Markup.self) private var markup

    var body: some View {
        // Writing a comment has a main action of its own.
        if markup.draft != nil {
            EmptyView()
        } else if !review.comments.isEmpty {
            bar {
                CommentStrip(review: review)
                // The way out is never what gives way.
                CopyPromptButton(review: review).fixedSize()
            }
        } else if reader.files.contains(where: { !$0.hunks.isEmpty }) {
            bar {
                Text(markup.selection == nil ? "Press c to comment on a line, or drag across several" : "Press c to comment")
                    .foregroundStyle(.palette(\.text))
                    .padding(.trailing, 7)
            }
        }
    }

    private func bar(@ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 10, content: content)
            .padding(.leading, 14)
            .padding(.trailing, 7)
            .frame(height: 44)
            .glassEffect(.regular, in: .capsule)
    }
}
