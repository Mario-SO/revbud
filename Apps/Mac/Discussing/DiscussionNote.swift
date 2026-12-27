import DesignSystem
import PullRequests
import SwiftUI

/// What was said on GitHub about some lines, under them. It has no number and no pen: those are
/// the reviewer's own.
struct DiscussionNote: View {
    let discussion: Discussion
    /// What became of the code since, when it started with a comment from this review.
    var outcome: String?

    @Environment(ReadingSession.self) private var session
    @Environment(\.gutter) private var gutter

    /// What is settled starts folded.
    private var isOpen: Bool { discussion.isResolved == session.toggledMessages.contains(discussion.id + " thread") }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isOpen {
                ForEach(discussion.messages) { MessageView(message: $0) }
            }
            if let outcome {
                Text(outcome).font(.callout).foregroundStyle(.palette(\.secondaryText))
            }
            if discussion.isResolved || !isOpen {
                FoldButton(title: isOpen ? "Resolved" : discussion.summary, isOpen: isOpen, action: toggle)
                    .font(.system(size: 12))
                    .lineLimit(1)
            }
        }
        .padding(.vertical, isOpen ? 9 : 6)
        .padding(.trailing, 12)
        .frame(maxWidth: 560, alignment: .leading)
        .padding(.leading, max(12, gutter.width - 24))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.palette(\.raised).opacity(0.75))
        .overlay(alignment: .leading) { Rectangle().fill(.palette(\.text).opacity(0.2)).frame(width: 2) }
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
        .contextMenu {
            Button(isOpen ? "Fold" : "Unfold", action: toggle)
            if let url = discussion.messages[0].url { Link("Open on GitHub", destination: url) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Thread from GitHub")
    }

    private func toggle() { session.toggledMessages.formSymmetricDifference([discussion.id + " thread"]) }
}

extension Discussion {
    /// One line for all of it.
    var summary: String {
        let state = isResolved ? "Resolved" : isOutdated ? "Outdated" : nil
        return [state, "\(messages[0].author): \(messages[0].excerpt)"].compactMap(\.self).joined(separator: " · ")
    }
}

extension Message {
    /// How it starts, without its Markdown.
    var excerpt: String {
        for block in Prose(text).blocks {
            switch block.content {
            case .paragraph(let words), .heading(let words, _), .item(let words, _, _):
                return String(words.characters).replacing("\n", with: " ")
            default: continue
            }
        }
        return verdict?.deed ?? "…"
    }
}
