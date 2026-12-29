import DesignSystem
import PullRequests
import SwiftUI

/// What others said on GitHub about the lines above.
struct DiscussionNote: View {
    let discussion: Discussion
    /// For one the reviewer started here.
    let outcome: String?
    let gutter: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(discussion.messages) { MessageView(message: $0, place: .code) }
            if let outcome { Text(outcome).font(.caption).foregroundStyle(.palette(\.secondaryText)) }
            if discussion.isResolved {
                Label("Resolved", systemImage: "checkmark").font(.caption).foregroundStyle(.palette(\.secondaryText))
            }
        }
        .padding(.vertical, 12)
        .padding(.leading, gutter)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.palette(\.raised))
        .overlay(alignment: .leading) { Rectangle().fill(.palette(\.secondaryText).opacity(0.5)).frame(width: 2) }
    }
}
