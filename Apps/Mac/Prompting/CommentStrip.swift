import DesignSystem
import Reading
import Reviews
import SwiftUI

/// The numbers of the comments that show in the diff in one line, which scrolls when there are many. Then there is also
/// a button that lists them all.
struct CommentStrip: View {
    let review: Review

    @Environment(ReadingSession.self) private var session
    @Environment(Markup.self) private var markup

    @State private var width: CGFloat = 0
    @State private var hidden = Hidden()
    @State private var scroll = ScrollPosition()
    @State private var isListOpen = false

    /// Room for eight numbers of one digit, or seven of two.
    private static let widest: CGFloat = 192
    /// The strip fades out over this much where it goes on.
    private static let fade: CGFloat = 18
    /// Around the numbers, for the line around the current one.
    private static let margin: CGFloat = 3
    private nonisolated static let space = "CommentStrip"

    var body: some View {
        let current = session.currentComment

        HStack(spacing: 2) {
            ScrollView(.horizontal) {
                numbers(current: current?.id)
                    .padding(Self.margin)
                    .coordinateSpace(.named(Self.space))
                    .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            }
            .scrollPosition($scroll)
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .onScrollGeometryChange(for: Hidden.self) { Hidden($0) } action: { hidden = $1 }
            .mask { fades }
            .frame(maxWidth: min(width, Self.widest))
            .padding(-Self.margin)

            // The list stays open while deleting leaves room for all of them.
            if hidden.isAnything || isListOpen {
                QuietButton("Show all comments", systemImage: "ellipsis") { isListOpen.toggle() }
                    .popover(isPresented: $isListOpen, arrowEdge: .top) {
                        CommentList(comments: comments, current: current?.id, show: show)
                    }
            }
        }
    }

    private func numbers(current: Comment.ID?) -> some View {
        HStack(spacing: 6) {
            ForEach(comments, id: \.element.id) { index, comment in
                Button { show(comment) } label: {
                    CommentNumber(markup.number(counting: index + 1), isCurrent: comment.id == current)
                }
                .buttonStyle(.pressed)
                .help(comment.excerpt)
                .accessibilityAddTraits(comment.id == current ? .isSelected : [])
                .background {
                    if comment.id == current {
                        Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { bring($0) }
                    }
                }
            }
        }
    }

    /// With their places among all comments, which are their numbers in the prompt.
    private var comments: [(offset: Int, element: Comment)] {
        let hidden = session.commentsOnGitHub
        return review.comments.enumerated().filter { !hidden.contains($0.element.id) }
    }

    /// Scrolls until a number is clear of the fades and the one beyond it shows, or not at all.
    /// It never slides: the cursor moves by keys, many times a minute.
    private func bring(_ number: CGRect) {
        let start = number.minX - Self.fade
        let end = number.maxX + Self.fade
        let next = number.width + 6

        if start < hidden.before {
            scroll.scrollTo(x: max(0, start - next))
        } else if end > hidden.before + hidden.shown {
            scroll.scrollTo(x: min(end + next, width) - hidden.shown)
        }
    }

    private var fades: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: min(hidden.before, Self.fade))
            Rectangle()
            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: min(hidden.after, Self.fade))
        }
    }

    private func show(_ comment: Comment) {
        session.show(comment)
        isListOpen = false
    }
}

/// How much of the strip is out of sight on each side, and how much isn't.
private struct Hidden: Equatable {
    var before: CGFloat = 0
    var after: CGFloat = 0
    var shown: CGFloat = 0

    init() {}

    init(_ geometry: ScrollGeometry) {
        // Rounded, so that a hair's breadth is nothing.
        before = max(0, geometry.visibleRect.minX.rounded())
        after = max(0, (geometry.contentSize.width - geometry.visibleRect.maxX).rounded())
        shown = geometry.visibleRect.width
    }

    var isAnything: Bool { before + after > 0 }
}
