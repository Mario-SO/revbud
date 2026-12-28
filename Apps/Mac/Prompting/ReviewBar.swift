import DesignSystem
import Reading
import Reviews
import SwiftUI

/// The one piece of glass over the code: every comment by number, and the ways out.
struct ReviewBar: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(Reader.self) private var reader
    @Environment(Markup.self) private var markup
    @Environment(ReadingSession.self) private var session
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn
    @State private var reveal = PostButton.Reveal()

    var body: some View {
        // Writing a comment has a main action of its own.
        if markup.draft == nil, !review.comments.isEmpty || reader.files.contains(where: { !$0.hunks.isEmpty }) {
            GrowingRightwards(growth: canPost ? reveal.growth : 0) {
                HStack(spacing: 10) {
                    comments
                    // The way out is never what gives way.
                    if !review.comments.isEmpty { CopyPromptButton(review: review).fixedSize() }
                    // Also without a comment, because a review may only approve.
                    if canPost { PostButton(review: review, reveal: $reveal) }
                }
                .padding(.leading, 14)
                .padding(.trailing, canPost || !review.comments.isEmpty ? 7 : 14)
                .frame(height: 44)
                .glassEffect(.regular, in: .capsule)
            }
        }
    }

    private var canPost: Bool { postsReviews && desk.canPost }

    @ViewBuilder
    private var comments: some View {
        if review.comments.isEmpty {
            hint(markup.selection == nil ? "Press c to comment on a line, or hold ⇧ and move to mark several" : "Press c to comment")
        } else if session.ownComments.isEmpty {
            // GitHub's copies have no numbers, and `]t` goes through them.
            hint("^[\(review.comments.count) comment](inflect: true) on GitHub")
        } else {
            CommentStrip(review: review)
        }
    }

    private func hint(_ words: LocalizedStringKey) -> some View {
        Text(words).foregroundStyle(.palette(\.text)).lineLimit(1)
    }
}

/// Centres a bar as if it hadn't grown, and lets it grow to the right from there, so that nothing
/// in it moves. Where there is no room on the right, it moves as far as it has to.
private struct GrowingRightwards: Layout {
    var growth: CGFloat

    var animatableData: CGFloat {
        get { growth }
        set { growth = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        return CGSize(width: max(size.width, proposal.replacingUnspecifiedDimensions(by: size).width), height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let bar = subviews.first else { return }
        let width = bar.sizeThatFits(ProposedViewSize(bounds.size)).width
        let left = min(bounds.midX - (width - growth) / 2, bounds.maxX - width)
        bar.place(at: CGPoint(x: max(bounds.minX, left), y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
    }
}
