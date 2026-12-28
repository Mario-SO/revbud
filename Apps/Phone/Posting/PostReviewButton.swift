import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Posts the comments to GitHub as they are, and says how that went in the same place. Whatever needs
/// a choice opens the sheet instead: no account, nothing to post, words that may belong to it, or a
/// review that may be on GitHub already.
struct PostReviewButton: View {
    let session: ReadingSession
    let review: Review

    @Environment(Account.self) private var account
    @Environment(ReadingSheets.self) private var sheets
    @Environment(\.openURL) private var openURL
    /// The GitHub mark is as tall as the words beside it.
    @ScaledMetric(relativeTo: .body) private var markSize = 19.0

    private enum Step: CaseIterable { case post, finish, posting, posted }

    var body: some View {
        let step = step

        Button { press(step) } label: {
            HStack(spacing: 8) {
                ZStack {
                    switch step {
                    case .post, .finish: Image(.github).resizable().scaledToFit().transition(.blurReplace)
                    case .posting: ProgressView().controlSize(.small).tint(PaletteStyle.palette(\.onPen)).transition(.blurReplace)
                    case .posted: Image(systemName: "checkmark").fontWeight(.semibold).transition(.blurReplace)
                    }
                }
                .frame(width: markSize, height: markSize)
                .accessibilityHidden(true)
                ZStack(alignment: .leading) {
                    // As wide as the longest of them, so that the button stays as it is under the finger.
                    ForEach([Step.post, .posting, .posted], id: \.self) { Text(title(of: $0)).hidden() }
                    Text(title(of: step)).contentTransition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.18), value: step)
        }
        .buttonStyle(.mainAction)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .fixedSize()
        .accessibilityLabel(step == .posted ? "Posted. Open on GitHub" : title(of: step))
        .sensoryFeedback(.success, trigger: session.postedPage) { $1 != nil }
    }

    private var step: Step {
        if session.desk.isPosting { return .posting }
        if session.postedPage != nil { return .posted }
        return review.unpostedComments.isEmpty ? .finish : .post
    }

    private func title(of step: Step) -> String {
        switch step {
        case .post: "Post review"
        case .finish: "Finish review"
        case .posting: "Posting"
        case .posted: "Posted"
        }
    }

    private func press(_ step: Step) {
        switch step {
        case .posting: break
        case .posted: if let page = session.postedPage { openURL(page) }
        case .finish: sheets.open = .posting
        case .post:
            let toPost = ReviewToPost(review, verdict: .comment, words: "")
            let isSimple = toPost.saysSomething && session.words.isEmpty && session.desk.postingProblem == nil
            // A verdict that was looked at and left is not meant any more.
            if isSimple { session.verdict = .comment }
            guard account.connection != nil, isSimple else { return sheets.open = .posting }
            Task {
                let page = await session.post(toPost)
                // The bar may show something else by now, and nothing goes over what is being written.
                if page != nil {
                    if session.moment != .comments { session.say("Your review is on GitHub.") }
                } else if let problem = session.desk.postingProblem {
                    if session.isWriting || sheets.open != nil { session.say(problem.explanation) } else { sheets.open = .posting }
                }
            }
        }
    }
}

/// What takes more than a tap: a verdict, or words about all of it.
struct VerdictMenu: View {
    let session: ReadingSession
    let review: Review

    @Environment(Account.self) private var account
    @Environment(ReadingSheets.self) private var sheets

    var body: some View {
        Menu {
            // GitHub lets nobody approve their own.
            if account.connection?.name.lowercased() != review.pullRequest.author.lowercased() {
                Button("Approve", systemImage: "checkmark") { open(.approve) }
                Button("Request changes", systemImage: "arrow.uturn.backward") { open(.requestChanges) }
            }
            Button("Comment on all of it", systemImage: "text.bubble") { open(.comment) }
        } label: {
            HStack(spacing: 5) {
                Text("Verdict")
                Image(systemName: "chevron.down").font(.caption.weight(.semibold))
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.palette(\.text))
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(.palette(\.text).opacity(0.1), in: .capsule)
            .contentShape(.capsule)
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Approve, request changes or comment on all of it")
    }

    private func open(_ verdict: Verdict) {
        session.verdict = verdict
        sheets.open = .posting
    }
}
