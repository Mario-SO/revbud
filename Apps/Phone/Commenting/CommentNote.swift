import DesignSystem
import Reviews
import SwiftUI

/// A saved comment under its lines. Tapping it opens the composer.
struct CommentNote: View {
    let comment: Comment
    let number: Int

    var body: some View {
        HStack(alignment: .top, spacing: LineRow.spacing) {
            TiedCommentNumber(number, tieLength: LineRow.numberWidth - 18)
            Text(comment.text)
                .font(.subheadline)
                .foregroundStyle(.palette(\.text))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
        }
        .padding(.trailing, 12)
        .background(.palette(\.raised))
        .contentShape(.rect)
        .accessibilityHint("Edits the comment")
    }
}
