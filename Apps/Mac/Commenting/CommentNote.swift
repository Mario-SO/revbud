import DesignSystem
import Reviews
import SwiftUI

/// A saved comment, under the lines it is about.
struct CommentNote: View {
    let comment: Comment
    let number: Int
    let edit: () -> Void

    @Environment(ReviewDesk.self) private var desk
    @State private var isHovered = false

    var body: some View {
        NoteRow(number: number) {
            VStack(alignment: .leading, spacing: 4) {
                Text(comment.text).textSelection(.enabled)

                if let outcome = desk.secondPass?.outcomes[comment.id] {
                    Text(outcome.label)
                        .font(.callout)
                        .foregroundStyle(.palette(\.secondaryText))
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            HStack { actions }
                .buttonStyle(.borderless)
                .padding(10)
                .opacity(isHovered ? 1 : 0)
        }
        .onHover { isHovered = $0 }
        .contextMenu { actions }
    }

    @ViewBuilder
    private var actions: some View {
        Button("Edit", action: edit)
        Button("Delete", role: .destructive) { desk.remove(comment.id) }
    }
}

/// The row a comment takes up in the diff, saved or not: its number at the end of the bracket,
/// and its words lined up with the code.
struct NoteRow<Content: View>: View {
    let number: Int
    var isDraft = false
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            TiedCommentNumber(number, isDraft: isDraft, tieLength: LineRow.gutter - 25)
            content
                .font(.system(size: 14))
                .lineSpacing(3)
                .foregroundStyle(.palette(\.text))
                .frame(maxWidth: 496, alignment: .leading)
                .padding(.vertical, 11)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.palette(\.raised))
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
    }
}
