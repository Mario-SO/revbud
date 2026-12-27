import DesignSystem
import Reviews
import SwiftUI

/// The margin beside the code. Writing here never pushes the code around, and leaves room for
/// Scribble.
struct CommentMargin: View {
    let review: Review
    @Binding var path: String?

    @Environment(ReviewDesk.self) private var desk
    @Environment(Markup.self) private var markup

    var body: some View {
        List {
            Group {
                ReviewNotices(review: review)

                if let draft = markup.draft {
                    Section { Composer(draft: draft) }
                }

                Section {
                    ForEach(review.comments) { comment in
                        Button { path = comment.subject.path ?? path } label: {
                            CommentRow(comment: comment, number: markup.number(of: comment, in: review))
                        }
                        .contextMenu {
                            Button("Edit", systemImage: "pencil") { markup.beginRewriting(comment, in: review) }
                            Button("Delete", systemImage: "trash", role: .destructive) { desk.remove(comment.id) }
                        }
                    }
                    .onDelete { $0.map { review.comments[$0].id }.forEach(desk.remove) }
                } footer: {
                    if review.comments.isEmpty, markup.draft == nil {
                        Text("Draw down the lines you want to change with Apple Pencil, or tap the first and the last one and choose Comment.")
                    }
                }
            }
            .raisedRows()
        }
        .onSurface()
        .safeAreaBar(edge: .bottom) {
            if markup.draft == nil { PromptBar(review: review) }
        }
    }
}

private struct CommentRow: View {
    let comment: Comment
    let number: Int

    @Environment(ReviewDesk.self) private var desk

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            CommentNumber(number)
            VStack(alignment: .leading, spacing: 3) {
                Text(comment.text).foregroundStyle(.primary)
                Text(desk.secondPass?.outcomes[comment.id]?.label ?? comment.subject.path ?? comment.subject.label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
        }
    }
}
