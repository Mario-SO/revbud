import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The state of things in one line of the sidebar. It opens the rest beside the diff.
struct ConversationButton: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(ReadingSession.self) private var session
    @AppStorage(ReadingPreference.isConversationShown) private var isShown = false
    @State private var isHovered = false

    var body: some View {
        Button { session.toggleConversation() } label: {
            HStack(spacing: 6) {
                if let checks = desk.conversation?.checks, let summary = checks.summary {
                    CheckSymbol(state: summary).accessibilityHidden(true)
                    Text(checks.announcement)
                } else {
                    Image(systemName: "text.alignleft").font(.system(size: 11)).frame(width: 13)
                    Text("Description")
                }
                Spacer(minLength: 4)
                if count > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "bubble.left").font(.system(size: 10))
                        Text(count, format: .number).monospacedDigit()
                    }
                    .accessibilityElement()
                    .accessibilityLabel("^[\(count) comment](inflect: true) on GitHub")
                }
            }
            .font(.system(size: 12))
            .lineLimit(1)
            .foregroundStyle(.palette(isHovered || isShown ? \.text : \.secondaryText))
            .padding(.horizontal, 7)
            .frame(height: 26)
            .background(.palette(\.text).opacity(isShown ? 0.09 : isHovered ? 0.06 : 0), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .onHover { isHovered = $0 }
        .help("Description, comments and checks (i)")
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    private var count: Int {
        guard let conversation = desk.conversation else { return 0 }
        return conversation.messages.count + conversation.discussions.count
    }
}
