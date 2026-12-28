import DesignSystem
import Prompts
import Reviews
import SwiftUI

/// Everything the reviewer said, and the two ways out: to GitHub, or to a coding agent.
struct CommentsPanel: View {
    let session: ReadingSession
    let review: Review
    let tallest: CGFloat

    @AppStorage(PostingPreference.isOn) private var posts = true
    @State private var copied: FixPrompt?
    @State private var listHeight: CGFloat = 0

    /// The practice review has nowhere to go.
    private var canPost: Bool { posts && session.desk.canPost }

    var body: some View {
        let comments = session.ownComments

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title(for: comments)).font(.headline)
                    Text("\(review.pullRequest.files.count(where: review.hasViewed)) of ^[\(review.pullRequest.files.count) file](inflect: true) viewed")
                        .font(.caption).foregroundStyle(.palette(\.secondaryText))
                }
                Spacer(minLength: 0)
                if let removed = session.desk.removedComments.last {
                    Button("Undo delete") { session.desk.putBackComment() }.buttonStyle(.quiet).controlSize(.small).id(removed.id)
                } else if canPost, !review.unpostedComments.isEmpty {
                    VerdictMenu(session: session, review: review)
                }
            }
            .padding(.leading, 20)
            .padding(.trailing, 14)
            .frame(height: 66)

            if comments.isEmpty {
                Text("Tap a line, then say what should change.")
                    .font(.subheadline)
                    .foregroundStyle(.palette(\.secondaryText))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 14)
            } else {
                ScrollView {
                    VStack(spacing: 0) { ForEach(comments) { row($0) } }
                        .onGeometryChange(for: CGFloat.self, of: \.size.height) { listHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(listHeight, max(tallest - 150, 120)))
            }
            buttons
                .padding(14)
        }
        .foregroundStyle(.palette(\.text))
        .sensoryFeedback(.success, trigger: copied) { $1 != nil }
    }

    /// GitHub's copies are in the code and in the conversation, and not repeated here.
    private func title(for comments: [Comment]) -> LocalizedStringKey {
        if review.comments.isEmpty { "No comments yet" }
        else if comments.isEmpty { "^[\(review.comments.count) comment](inflect: true) on GitHub" }
        else { "^[\(comments.count) comment](inflect: true)" }
    }

    private func row(_ comment: Comment) -> some View {
        Button { session.show(comment) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 11) {
                CommentNumber(review.number(of: comment))
                VStack(alignment: .leading, spacing: 2) {
                    Text(comment.excerpt).font(.subheadline).lineLimit(3).multilineTextAlignment(.leading)
                    Text(detail(of: comment)).font(.caption).foregroundStyle(.palette(\.secondaryText)).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 9)
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .contextMenu {
            Button("Edit", systemImage: "pencil") { session.edit(comment) }
            Button("Delete", systemImage: "trash", role: .destructive) { session.desk.remove(comment.id) }
        }
    }

    private func detail(of comment: Comment) -> String {
        [
            comment.subject.path?.split(separator: "/").last.map(String.init), comment.subject.label,
            session.desk.secondPass?.outcomes[comment.id]?.label, review.posted.contains(comment.id) ? "On GitHub" : nil,
        ].compactMap(\.self).joined(separator: " · ")
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            if let prompt = FixPrompt(for: review) {
                let isCopied = copied == prompt
                Button(isCopied ? "Copied" : "Copy prompt") { copy(prompt) }
                    .buttonStyle(WayOutStyle(isMain: !canPost))
                    .contentTransition(.opacity)
                    .animation(.easeOut(duration: 0.15), value: isCopied)
                    .contextMenu { ShareLink("Share prompt", item: prompt.text) }
            }
            Spacer(minLength: 0)
            if canPost {
                PostReviewButton(session: session, review: review)
            }
        }
    }

    private func copy(_ prompt: FixPrompt) {
        UIPasteboard.general.string = prompt.text
        copied = prompt
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = nil
        }
    }
}

/// The prompt is the main way out when posting is turned off, and otherwise the other one.
private struct WayOutStyle: PrimitiveButtonStyle {
    let isMain: Bool

    func makeBody(configuration: Configuration) -> some View {
        if isMain {
            Button(configuration).buttonStyle(.mainAction).buttonBorderShape(.capsule).controlSize(.large)
        } else {
            Button(configuration).buttonStyle(.quiet)
        }
    }
}
