import DesignSystem
import PullRequests
import SwiftUI

/// Something one person wrote on GitHub.
struct MessageView: View {
    enum Place {
        /// Under the code, where there is only room for the words.
        case code
        /// By itself, with its head set apart. A long one starts with its first lines.
        case card
    }

    let message: Message
    let place: Place

    @State private var isOpen = false

    /// Bots write long, and mostly the same.
    private var most: Int { message.isBot ? 3 : 8 }

    var body: some View {
        switch place {
        case .code:
            VStack(alignment: .leading, spacing: 6) {
                head
                if !message.text.isEmpty { ProseView(Prose(message.text), limit: 4) }
            }
            .accessibilityElement(children: .contain)
        case .card:
            VStack(alignment: .leading, spacing: 0) {
                head
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.palette(\.text).opacity(0.045))
                if !message.text.isEmpty {
                    let prose = Prose(message.text)
                    VStack(alignment: .leading, spacing: 10) {
                        ProseView(prose, limit: isOpen ? nil : most, saysMore: false)
                        if prose.blocks.count > most {
                            Button { isOpen.toggle() } label: {
                                Text(isOpen ? "Show less" : "Show more")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.palette(\.text))
                                    .frame(minHeight: 32)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.pressed)
                        }
                    }
                    .padding(14)
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private var head: some View {
        HStack(spacing: 7) {
            Face(name: message.author, isBot: message.isBot, picture: message.picture, size: 22)
            Text(message.author).fontWeight(.semibold).foregroundStyle(.palette(\.text)).lineLimit(1)
            if let deed = message.verdict?.deed {
                let isApproval = message.verdict == .approve
                StateBadge(deed.prefix(1).uppercased() + deed.dropFirst(), symbol: isApproval ? "checkmark" : "exclamationmark", color: isApproval ? \.added : \.removed)
            }
            Text(message.date, format: .relative(presentation: .named, unitsStyle: .narrow)).lineLimit(1).layoutPriority(1)
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .foregroundStyle(.palette(\.secondaryText))
    }
}
