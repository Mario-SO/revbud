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
            ForEach(discussion.messages) { MessageView(message: $0, isShort: true) }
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

/// Something one person wrote on GitHub.
struct MessageView: View {
    let message: Message
    /// In the code there is only room for the words.
    var isShort = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(message.author).fontWeight(.semibold).foregroundStyle(.palette(\.text))
                if let deed = message.verdict?.deed { Text(deed) }
                Text(message.date, format: .relative(presentation: .named, unitsStyle: .narrow))
            }
            .font(.footnote)
            .foregroundStyle(.palette(\.secondaryText))
            if !message.text.isEmpty { ProseView(Prose(message.text), limit: isShort ? 4 : nil) }
        }
        .accessibilityElement(children: .combine)
    }
}
