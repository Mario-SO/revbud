import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// For a review that takes a choice: approving, asking for changes, or saying something about it
/// all. It is also where to read why GitHub didn't take the comments.
struct PostingPanel: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(ReadingSession.self) private var session
    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn
    @State private var page: URL?
    @FocusState private var focus: Focus?

    private enum Focus {
        /// The panel itself takes the keys when there is nothing to write in.
        case panel, words
    }

    private var isPosting: Bool { session.isPosting }

    var body: some View {
        PanelOverDiff(width: 540, close: close) {
            VStack(alignment: .leading, spacing: 0) {
                header
                Rectangle().fill(.palette(\.text).opacity(0.08)).frame(height: 1)
                Group {
                    if let page {
                        posted(page)
                    } else if !postsReviews {
                        Text("Posting is off. Turn it on in Settings.")
                    } else if let connection = account.connection {
                        form(as: connection)
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Connect GitHub to post this review.")
                            GitHubConnection(owner: review.id.owner)
                        }
                    }
                }
                .padding(20)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(.palette(\.text))
        .focusable()
        .focusEffectDisabled()
        .focused($focus, equals: .panel)
        .onKeyPress(.escape) {
            close()
            return .handled
        }
        .onKeyPress(keys: [.return], phases: .down) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            if page == nil { post() } else { close() }
            return .handled
        }
        .onDisappear(perform: letGo)
        .onAppear { Task { focus = account.connection == nil ? .panel : .words } }
        // The field lets go of the keyboard while it can't be used, and is gone afterwards.
        .onChange(of: isPosting) { Task { focus = isPosting || page != nil ? .panel : .words } }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("Post to GitHub").font(.system(size: 14, weight: .semibold))
            Text(review.id.description)
                .font(.system(size: 12.5))
                .foregroundStyle(.palette(\.secondaryText))
                .lineLimit(1)
                .truncationMode(.head)
            Spacer(minLength: 0)
            QuietButton("Close", systemImage: "xmark", action: close).focusable(false)
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .frame(height: 46)
    }

    // MARK: Before

    private func form(as connection: Connection) -> some View {
        @Bindable var session = session
        let toPost = ReviewToPost(review, verdict: verdict(of: connection), words: session.words)

        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Picker("Verdict", selection: $session.verdict) {
                    ForEach(Verdict.allCases, id: \.self) { Text($0.action).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .disabled(isOwn(connection))
                if isOwn(connection) { quiet("This pull request is yours, and GitHub only lets others approve it.") }
            }

            TextField("Say something about all of it", text: $session.words, axis: .vertical)
                .textFieldStyle(.plain)
                .tint(PaletteStyle.palette(\.pen))
                .lineLimit(3...10)
                .focused($focus, equals: .words)
                .padding(10)
                .background(.palette(\.background), in: .rect(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.palette(\.text).opacity(0.12)) }

            VStack(alignment: .leading, spacing: 7) { contents(of: toPost) }

            if let problem = desk.postingProblem { trouble(problem) }

            HStack(spacing: 14) {
                quiet("Posts as \(connection.name), for everyone who can see \(review.id.repositoryName).")
                Spacer(minLength: 0)
                Button(action: post) {
                    HStack {
                        // Both take up room, so the button keeps its width.
                        ZStack {
                            Text("Post review").opacity(isPosting ? 0 : 1)
                            ProgressView().controlSize(.small).opacity(isPosting ? 1 : 0)
                        }
                        ShortcutHint("⌘↩")
                    }
                }
                .buttonStyle(.mainAction)
                .disabled(!toPost.saysSomething || isPosting)
                .fixedSize()
            }
        }
        .disabled(isPosting)
    }

    /// Says where each comment goes, so that nothing is a surprise on GitHub.
    @ViewBuilder
    private func contents(of toPost: ReviewToPost) -> some View {
        let inText = toPost.comments.count - toPost.notes.count
        let before = review.comments.count - toPost.comments.count

        if !toPost.notes.isEmpty {
            line("text.bubble", "^[\(toPost.notes.count) comment](inflect: true) under the lines")
        }
        if inText > 0 {
            line("text.alignleft", "^[\(inText) comment](inflect: true) in the text, because GitHub’s diff has no lines for them")
        }
        if before > 0 {
            line("checkmark", "^[\(before) comment](inflect: true) already on GitHub, left out")
        }
        if desk.secondPass != nil {
            line("clock.arrow.circlepath", "There are newer commits. This is posted on \(toPost.revision.description), which you read.")
        }
        if !toPost.saysSomething {
            line("pencil", toPost.verdict == .requestChanges ? "GitHub wants a few words on what to change" : "Nothing to post yet. Write a comment, or approve.")
        }
    }

    private func line(_ symbol: String, _ words: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).font(.system(size: 11)).frame(width: 14)
            Text(words).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.palette(\.secondaryText))
    }

    private func trouble(_ problem: PostingProblem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(problem.explanation)
                .foregroundStyle(.palette(\.removed))
                .fixedSize(horizontal: false, vertical: true)
            switch problem {
            case .mayNotWrite, .notSignedIn: GitHubConnection(owner: review.id.owner, replacesToken: true)
            case .unanswered: Button("Look at the pull request") { openURL(review.id.url) }
            case .offline, .refused: EmptyView()
            }
        }
    }

    private func quiet(_ words: LocalizedStringKey) -> some View {
        Text(words)
            .font(.system(size: 12))
            .foregroundStyle(.palette(\.secondaryText))
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: After

    private func posted(_ page: URL) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(.palette(\.added))
            Text("Your review is on GitHub.")
            Spacer()
            Button("Open on GitHub") { openURL(page) }
            Button(action: close) {
                HStack {
                    Text("Done")
                    ShortcutHint("⌘↩")
                }
            }
            .buttonStyle(.mainAction)
        }
    }

    // MARK: Posting

    private func isOwn(_ connection: Connection) -> Bool {
        connection.name.lowercased() == review.pullRequest.author.lowercased()
    }

    private func verdict(of connection: Connection) -> Verdict { isOwn(connection) ? .comment : session.verdict }

    private func post() {
        guard postsReviews, let connection = account.connection else { return }
        let toPost = ReviewToPost(review, verdict: verdict(of: connection), words: session.words)
        guard toPost.saysSomething else { return }

        session.post(toPost) { page in
            guard let page else { return }
            self.page = page
            session.words = ""
            session.verdict = .comment
        }
    }

    /// Stays until GitHub has answered: whether it was posted must not be missed.
    private func close() { if !isPosting { session.panel = nil } }

    /// Words stay for the next time. A verdict without any was only looked at.
    private func letGo() {
        if !session.hasUnfinishedWords { session.verdict = .comment }
        desk.dismissPostingProblem()
    }
}
