import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// What the reviewer must know before trusting what is on screen. One at a time, the most
/// important first.
struct ReadingNotices: View {
    let session: ReadingSession
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var seen: Set<String> = []

    private struct Notice: Equatable {
        let words: String
        var action: String?
        var stays = true
    }

    var body: some View {
        ZStack {
            if let notice {
                HStack(spacing: 10) {
                    Text(notice.words).font(.footnote.weight(.medium)).frame(maxWidth: .infinity, alignment: .leading)
                    if let action = notice.action {
                        Button { desk.moveOn() } label: {
                            Text(action).font(.footnote.weight(.semibold)).frame(minHeight: 32).contentShape(.rect)
                        }
                        .buttonStyle(.pressed)
                    } else if notice.stays {
                        Button { seen.insert(notice.words) } label: {
                            Label("Close", systemImage: "xmark")
                                .labelStyle(.iconOnly).font(.footnote.weight(.semibold)).frame(width: 32, height: 32).contentShape(.rect)
                        }
                        .buttonStyle(.pressed)
                    }
                }
                .foregroundStyle(.palette(\.text))
                .padding(.leading, 18)
                .padding(.trailing, 14)
                .padding(.vertical, 8)
                .frame(minHeight: 48)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24, style: .continuous))
                .transition(reducesMotion ? AnyTransition.opacity : .move(edge: .top).combined(with: .opacity))
                .id(notice.words)
            }
        }
        .animation(.spring(duration: 0.35, bounce: 0), value: notice)
    }

    private var notice: Notice? {
        var notices: [Notice] = []
        if let news = session.news { notices.append(Notice(words: news, stays: false)) }
        if desk.hasUnsavedChanges { notices.append(Notice(words: "Your last change could not be saved to this iPhone.")) }
        if let problem = desk.problem { notices.append(Notice(words: problem.reason.explanation)) }
        if let pass = desk.secondPass { notices.append(Notice(words: pass.announcement, action: "Move on")) }
        if let warning = review.pullRequest.warningAboutMissingFiles { notices.append(Notice(words: warning)) }
        return notices.first { !seen.contains($0.words) }
    }
}
