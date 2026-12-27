import DesignSystem
import Reading
import Reviews
import SwiftUI

/// The one piece of glass over the code: every comment by number, and the way out.
struct ReviewBar: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(Reader.self) private var reader
    @Environment(Markup.self) private var markup
    @Environment(ReadingSession.self) private var session
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn

    var body: some View {
        // Writing a comment has a main action of its own.
        if markup.draft != nil {
            EmptyView()
        } else if !review.comments.isEmpty {
            bar {
                CommentStrip(review: review)
                // The way out is never what gives way.
                HStack(spacing: 6) {
                    postButton
                    CopyPromptButton(review: review)
                }
                .fixedSize()
            }
        } else if reader.files.contains(where: { !$0.hunks.isEmpty }) {
            bar {
                Text(markup.selection == nil ? "Press c to comment on a line, or hold ⇧ and move to mark several" : "Press c to comment")
                    .foregroundStyle(.palette(\.text))
                    .padding(.trailing, 7)
                postButton
            }
        }
    }

    /// Also without a comment, because a review may only approve.
    @ViewBuilder
    private var postButton: some View {
        if postsReviews, desk.canPost {
            Button("Post…") { session.perform(.postReview) }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .help("Post to GitHub (⌥⌘P)")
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
