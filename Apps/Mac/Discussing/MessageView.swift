import DesignSystem
import PullRequests
import SwiftUI

/// What one person or bot wrote. A long one starts with its first lines.
struct MessageView: View {
    let message: Message

    @Environment(ReadingSession.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var isHovered = false

    /// Bots write long, and mostly the same.
    private var mostBlocks: Int { message.isBot ? 3 : 8 }

    var body: some View {
        let isLong = ProseView.isCut(message.text, after: mostBlocks)
        let isOpen = !isLong || session.toggledMessages.contains(message.id)

        VStack(alignment: .leading, spacing: 6) {
            header
            if !message.text.isEmpty {
                ProseView(text: message.text, mostBlocks: isOpen ? .max : mostBlocks).equatable()
            }
            if isLong {
                Button(isOpen ? "Show less" : "Show more") { session.toggledMessages.formSymmetricDifference([message.id]) }
                    .buttonStyle(WordButtonStyle())
                    .padding(.leading, -6)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(.palette(\.text))
        .onHover { isHovered = $0 }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Monogram(name: message.author, isBot: message.isBot)
            Text(message.author).fontWeight(.semibold).lineLimit(1)
            if let deed = message.verdict?.deed {
                Text(deed).foregroundStyle(.palette(message.verdict == .approve ? \.added : \.removed)).fixedSize()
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

/// Stands for someone without asking the network for their picture.
struct Monogram: View {
    let name: String
    var isBot = false

    var body: some View {
        Group {
            if isBot { Image(systemName: "gearshape.fill").font(.system(size: 8)) } else { Text(name.prefix(1).uppercased()) }
        }
        .font(.system(size: 9.5, weight: .bold))
        .foregroundStyle(.palette(\.text).opacity(0.75))
        .frame(width: 18, height: 18)
        .background(.palette(\.text).opacity(0.12), in: .circle)
        .accessibilityHidden(true)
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
