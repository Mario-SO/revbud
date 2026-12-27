import DesignSystem
import PullRequests
import SwiftUI

/// A pull request that waits for someone, with what helps to choose one.
struct WaitingRow: View {
    let waiting: WaitingPullRequest
    let showsAuthor: Bool
    /// How many comments the review of it has here already.
    let commentCount: Int?
    let isSelected: Bool

    var body: some View {
        OpeningRow(title: waiting.title, isSelected: isSelected) {
            HStack(spacing: 5) {
                Text(waiting.link.description).truncationMode(.head)
                Text("·")
                if showsAuthor {
                    Text(waiting.author).layoutPriority(1)
                    Text("·")
                }
                Text(waiting.updatedAt, format: .relative(presentation: .named, unitsStyle: .narrow)).fixedSize()
            }
        } end: {
            HStack(spacing: 8) {
                if let state { Text(state) }
                ChangeCount(additions: waiting.additions, deletions: waiting.deletions)
                if let checks = waiting.checks { CheckSymbol(state: checks) }
            }
        }
        .help("\(waiting.title)\n\(waiting.link.description)")
    }

    private var state: LocalizedStringKey? {
        if let commentCount, commentCount > 0 { return "^[\(commentCount) comment](inflect: true)" }
        if commentCount != nil { return "Started" }
        if waiting.isDraft { return "Draft" }
        return switch waiting.decision {
        case .approved: "Approved"
        case .changesRequested: "Changes requested"
        case .needsReview, nil: nil
        }
    }
}

/// One pull request in a list of them.
struct OpeningRow<Detail: View, End: View>: View {
    let title: String
    let isSelected: Bool
    @ViewBuilder let detail: Detail
    @ViewBuilder let end: End

    @State private var isHovered = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(.palette(\.text))
                detail.font(.callout).foregroundStyle(.palette(\.secondaryText))
            }
            .lineLimit(1)
            Spacer(minLength: 16)
            end.font(.callout).foregroundStyle(.palette(\.secondaryText)).fixedSize()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(.palette(\.text).opacity(isSelected ? 0.09 : isHovered ? 0.05 : 0), in: .rect(cornerRadius: 12))
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
