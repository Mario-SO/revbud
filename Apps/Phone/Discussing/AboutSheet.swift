import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// What the author wrote, what the checks found and what others said about all of it.
struct AboutSheet: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(review.pullRequest.title).font(.title3.bold())
                            Text(about).font(.footnote).foregroundStyle(.palette(\.secondaryText))
                        }
                        if let text = review.pullRequest.description, !text.isEmpty {
                            ProseView(Prose(text))
                        } else {
                            Text("\(review.pullRequest.author) wrote no description.").foregroundStyle(.palette(\.secondaryText))
                        }
                    }
                    conversation
                }
                .raisedRows()
            }
            .listSectionSpacing(12)
            .onSurface()
            .navigationTitle(review.id.description)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
            .refreshable { await desk.readConversation() }
        }
        .task { if desk.conversation == nil { await desk.readConversation() } }
    }

    private var about: String {
        [review.pullRequest.state?.label, review.pullRequest.author, review.pullRequest.head.name].compactMap(\.self).joined(separator: " · ")
    }

    @ViewBuilder
    private var conversation: some View {
        if let conversation = desk.conversation {
            if let checks = conversation.checks, !checks.isEmpty {
                Section(checks.announcement) {
                    ForEach(Array(checks.sorted { $0.state.rawValue < $1.state.rawValue }.enumerated()), id: \.offset) { _, check in
                        Button { check.url.map { openURL($0) } } label: { CheckRow(check: check) }
                    }
                }
            }
            if !conversation.messages.isEmpty {
                ForEach(conversation.messages) { message in
                    Section {
                        MessageView(message: message, place: .card).listRowInsets(EdgeInsets())
                    } header: {
                        if message.id == conversation.messages.first?.id { Text("Conversation") }
                    }
                }
            }
        } else if let problem = desk.conversationProblem {
            Section { Text(problem.explanation).foregroundStyle(.palette(\.removed)) }
        } else {
            Section { ProgressView().frame(maxWidth: .infinity) }
        }
    }
}

private struct CheckRow: View {
    let check: Check

    var body: some View {
        HStack(spacing: 10) {
            CheckSymbol(state: check.state)
            Text(check.name).foregroundStyle(.palette(\.text)).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            if let detail = check.detail { Text(detail).font(.footnote).foregroundStyle(.palette(\.secondaryText)).lineLimit(1) }
        }
    }
}

struct CheckSymbol: View {
    let state: Check.State

    var body: some View {
        Image(systemName: state.symbol).foregroundStyle(color).accessibilityLabel(state.label)
    }

    private var color: PaletteStyle {
        switch state {
        case .failed: .palette(\.removed)
        case .passed: .palette(\.added)
        case .needsAction, .running, .skipped: .palette(\.secondaryText)
        }
    }
}
