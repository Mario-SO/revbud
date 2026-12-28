import DesignSystem
import Reviews
import SwiftUI

/// A saved comment under its lines. Tapping it opens it again.
struct CommentNote: View {
    let comment: Comment
    let number: Int
    let isPosted: Bool
    /// What the author's new commits did to its code.
    let outcome: SecondPass.Outcome?
    let gutter: CGFloat

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            TiedCommentNumber(number, tieLength: max(gutter - 22, 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(comment.text).font(.subheadline).foregroundStyle(.palette(\.text))
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.palette(\.secondaryText))
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 11)
        }
        .padding(.trailing, 14)
        .background(.palette(\.raised))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Edits the comment")
    }

    private var detail: String? {
        let parts = [comment.passage == nil ? comment.subject.label : nil, outcome?.label, isPosted ? "On GitHub" : nil].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
