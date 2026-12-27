import DesignSystem
import Reading
import Reviews
import SwiftUI

/// A saved comment, under the lines it is about.
struct CommentNote: View {
    let comment: Comment
    let number: Int
    /// Nil for one that is beside the diff and not in it.
    let pane: ReadingPane?

    @Environment(ReviewDesk.self) private var desk
    @Environment(ReadingSession.self) private var session
    @State private var isHovered = false

    var body: some View {
        NoteRow(number: number, isCurrent: isCurrent, isTied: comment.passage != nil) {
            VStack(alignment: .leading, spacing: 4) {
                Text(comment.text).textSelection(.enabled)

                if let status {
                    Text(status)
                        .font(.callout)
                        .foregroundStyle(.palette(\.secondaryText))
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            HStack { actions }
                .buttonStyle(.borderless)
                // Or they get the keyboard that is meant for the diff, unseen.
                .focusable(false)
                .padding(.leading, 34)
                .padding(.trailing, 12)
                .frame(height: 34)
                .background { TextFadeOut() }
                .padding(.top, 2)
                .opacity(isHovered ? 1 : 0)
        }
        .onHover { isHovered = $0 }
        .contextMenu { actions }
        // The buttons can't be found while they are transparent.
        .accessibilityAction(named: "Edit", edit)
        .accessibilityAction(named: "Delete", delete)
    }

    /// What became of it, on GitHub and in the code.
    private var status: String? {
        let isPosted = desk.review?.posted.contains(comment.id) == true
        let parts = [isPosted ? "On GitHub" : nil, desk.secondPass?.outcomes[comment.id]?.label].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var actions: some View {
        Button("Edit", action: edit)
        Button("Delete", role: .destructive, action: delete)
    }

    /// The one `e` and `dc` are about.
    private var isCurrent: Bool { pane != nil && pane === session.reader.focusedPane && session.currentComment?.id == comment.id }

    private func edit() { session.edit(comment, in: pane) }

    private func delete() { desk.remove(comment.id) }
}

/// Behind the buttons that come over a comment, so its words fade out before them.
private struct TextFadeOut: View {
    var body: some View {
        Rectangle()
            .fill(.palette(\.raised))
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: 28)
                    Rectangle()
                }
            }
    }
}

/// The row a comment takes up in the diff, saved or not: its number at the end of the bracket,
/// and its words lined up with the code.
struct NoteRow<Content: View>: View {
    let number: Int
    var isDraft = false
    var isCurrent = false
    /// Whether the bracket around some lines ends here.
    var isTied = true
    @ViewBuilder let content: Content

    @Environment(\.gutter) private var gutter

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            if isTied {
                TiedCommentNumber(number, isDraft: isDraft, isCurrent: isCurrent, tieLength: tieLength)
            } else {
                CommentNumber(number, isDraft: isDraft, isCurrent: isCurrent)
                    .padding(.top, 11)
                    .padding(.leading, tieLength)
            }
            content
                .font(.system(size: 14))
                .lineSpacing(3)
                .foregroundStyle(.palette(\.text))
                .frame(maxWidth: 496, alignment: .leading)
                .padding(.vertical, 11)
                .padding(.trailing, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.palette(\.raised))
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
    }

    /// Lines the words up with the code.
    private var tieLength: CGFloat { max(12, gutter.width - 25) }
}
