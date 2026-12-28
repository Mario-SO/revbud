import DesignSystem
import Prompts
import PullRequests
import Reviews
import SwiftUI

/// What someone may want next. Pulling the bar up shows more, so there is no button for that.
struct ToolRow: View {
    let session: ReadingSession
    let review: Review
    let leave: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            tool("Previous", "chevron.up") { session.moveToChange(backwards: true) }
            tool("Next", "chevron.down") { session.moveToChange(backwards: false) }
            Button { session.turn(to: .comments) } label: {
                ToolLabel("Comments") {
                    let count = session.ownComments.count
                    if count == 0 { Image(systemName: "text.bubble") } else { CommentNumber(count) }
                }
            }
            MoreMenu(session: session, review: review, leave: leave)
        }
        .buttonStyle(.pressed)
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    private func tool(_ title: LocalizedStringKey, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { ToolLabel(title) { Image(systemName: symbol) } }.buttonRepeatBehavior(.enabled)
    }
}

struct ToolLabel<Symbol: View>: View {
    private let title: LocalizedStringKey
    private let symbol: Symbol

    init(_ title: LocalizedStringKey, @ViewBuilder symbol: () -> Symbol) {
        self.title = title
        self.symbol = symbol()
    }

    var body: some View {
        VStack(spacing: 3) {
            symbol.font(.system(size: 17, weight: .medium)).frame(height: 22)
            Text(title).font(.system(size: 10, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(.palette(\.text))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
    }
}

/// What is wanted less often.
private struct MoreMenu: View {
    let session: ReadingSession
    let review: Review
    let leave: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(ReadingSheets.self) private var sheets

    var body: some View {
        Menu {
            if let path = session.place?.path, let file = session.reader.pullRequest.file(at: path) {
                Section(file.name) {
                    Button("Comment on the whole file", systemImage: "text.bubble") { session.comment(on: .file(path)) }
                    let isViewed = review.viewed.contains(path)
                    Button(isViewed ? "Mark as not viewed" : "Mark as viewed", systemImage: isViewed ? "circle" : "checkmark.circle") {
                        session.desk.mark([path], asViewed: !isViewed)
                    }
                }
            }
            Section("Pull request") {
                Button("Comment on all of it", systemImage: "text.bubble") { session.comment(on: .pullRequest) }
                Button("Description and checks", systemImage: "text.alignleft") { sheets.open = .about }
                Button("Look for new commits", systemImage: "arrow.clockwise") { Task { await session.desk.lookAgain() } }
                Button("Open on GitHub", systemImage: "safari") { openURL(review.id.url) }
            }
            Section {
                Button("Settings", systemImage: "gearshape") { sheets.open = .settings }
                Button("Close pull request", systemImage: "xmark", action: leave)
            }
        } label: {
            ToolLabel("More") { Image(systemName: "ellipsis") }
        }
        .menuOrder(.fixed)
    }
}
