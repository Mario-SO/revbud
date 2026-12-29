import DesignSystem
import PullRequests
import SwiftUI

/// What one person or bot wrote. A long one starts with its first lines.
struct MessageView: View {
    let message: Message
    /// Whether it stands by itself. In a thread under the code, the thread has the edge.
    var isCard = false

    @Environment(ReadingSession.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var isHovered = false

    /// Bots write long, and mostly the same.
    private var mostBlocks: Int { message.isBot ? 3 : 8 }

    var body: some View {
        let isLong = ProseView.isCut(message.text, after: mostBlocks)
        let isOpen = !isLong || session.toggledMessages.contains(message.id)

        VStack(alignment: .leading, spacing: isCard ? 0 : 6) {
            header
                .padding(.horizontal, isCard ? 12 : 0)
                .padding(.vertical, isCard ? 6 : 0)
                .background(.palette(\.text).opacity(isCard ? 0.04 : 0))
            if !message.text.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ProseView(text: message.text, mostBlocks: isOpen ? .max : mostBlocks, isRoomy: isCard).equatable()
                    if isLong {
                        Button(isOpen ? "Show less" : "Show more") { session.toggledMessages.formSymmetricDifference([message.id]) }
                            .buttonStyle(WordButtonStyle())
                            .padding(.leading, -6)
                    }
                }
                .padding(isCard ? 12 : 0)
            }
        }
        .modifier(Edge(isShown: isCard))
        .font(.system(size: 13))
        .foregroundStyle(.palette(\.text))
        .onHover { isHovered = $0 }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Face(name: message.author, isBot: message.isBot, picture: message.picture, size: 18)
            Text(message.author).fontWeight(.semibold).lineLimit(1).layoutPriority(1)
            if let deed = message.verdict?.deed {
                let isApproval = message.verdict == .approve
                StateBadge(deed.prefix(1).uppercased() + deed.dropFirst(), symbol: isApproval ? "checkmark" : "exclamationmark", color: isApproval ? \.added : \.removed)
            }
            Text(message.date, format: .relative(presentation: .named, unitsStyle: .narrow))
                .foregroundStyle(.palette(\.secondaryText))
                .lineLimit(1)
                .help(message.date.formatted(date: .long, time: .shortened))
            Spacer(minLength: 0)
            if let url = message.url {
                QuietButton("Open on GitHub", systemImage: "arrow.up.forward") { openURL(url) }
                    .focusable(false)
                    .opacity(isHovered ? 1 : 0)
            }
        }
        .font(.system(size: 12))
        .frame(height: 22)
    }
}

private struct Edge: ViewModifier {
    let isShown: Bool

    func body(content: Content) -> some View {
        if isShown { content.bordered() } else { content }
    }
}

/// A word in a line of text that can be pressed.
struct WordButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.palette(\.text))
            .padding(.horizontal, 6)
            .frame(height: 22)
            .background(
                .palette(\.text).opacity(configuration.isPressed ? 0.14 : isHovered ? 0.08 : 0), in: .rect(cornerRadius: 6)
            )
            .contentShape(.rect)
            .onHover { isHovered = $0 }
    }
}
