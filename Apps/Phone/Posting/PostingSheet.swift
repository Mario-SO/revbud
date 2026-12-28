import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The last look before a review goes to GitHub: what kind it is, what it says, and where each
/// comment will be.
struct PostingSheet: View {
    @Bindable var session: ReadingSession
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var page: URL?

    var body: some View {
        NavigationStack {
            Form {
                if let page {
                    posted(page)
                } else if let connection = account.connection {
                    form(as: connection)
                } else {
                    Section {
                        GitHubConnection(owner: review.id.owner)
                    } header: {
                        Text("Connect GitHub to post this review")
                    }
                    .raisedRows()
                }
            }
            .onSurface()
            .navigationTitle("Post to GitHub")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }.disabled(desk.isPosting)
                }
            }
        }
        .presentationDetents([.medium, .large])
        // Whether it was posted must not be missed.
        .interactiveDismissDisabled(desk.isPosting)
        .sensoryFeedback(.success, trigger: page) { $1 != nil }
        .onDisappear { desk.dismissPostingProblem() }
    }

    @ViewBuilder
    private func form(as connection: Connection) -> some View {
        // GitHub lets nobody approve their own.
        let isOwn = connection.name.lowercased() == review.pullRequest.author.lowercased()
        let toPost = ReviewToPost(review, verdict: isOwn ? .comment : session.verdict, words: session.words)

        // First, because it may be why the sheet is open.
        if let problem = desk.postingProblem { Section { trouble(problem) }.raisedRows() }

        Section {
            if !isOwn {
                Picker("Verdict", selection: $session.verdict) {
                    ForEach(Verdict.allCases, id: \.self) { Text($0.action).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            TextField("Say something about all of it", text: $session.words, axis: .vertical).lineLimit(2...8)
        }
        .raisedRows()

        Section {
            contents(of: toPost)
        } footer: {
            Text("Posts as \(connection.name), for everyone who can see \(review.id.repositoryName).")
        }
        .raisedRows()

        Section {
            Button { Task { page = await session.post(toPost) } } label: {
                ZStack {
                    Text("Post review").opacity(desk.isPosting ? 0 : 1)
                    if desk.isPosting { ProgressView() }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.mainAction)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(!toPost.saysSomething || desk.isPosting)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    /// Says where each comment goes, so that nothing is a surprise on GitHub.
    @ViewBuilder
    private func contents(of toPost: ReviewToPost) -> some View {
        let inText = toPost.comments.count - toPost.notes.count
        let before = review.comments.count - toPost.comments.count

        if !toPost.notes.isEmpty { Label("^[\(toPost.notes.count) comment](inflect: true) under the lines", systemImage: "text.bubble") }
        if inText > 0 { Label("^[\(inText) comment](inflect: true) in the text, because GitHub’s diff has no lines for them", systemImage: "text.alignleft") }
        if before > 0 { Label("^[\(before) comment](inflect: true) already on GitHub, left out", systemImage: "checkmark") }
        if desk.secondPass != nil {
            Label("There are newer commits. This is posted on \(toPost.revision.description), which you read.", systemImage: "clock.arrow.circlepath")
        }
        if !toPost.saysSomething {
            Label(
                toPost.verdict == .requestChanges ? "GitHub wants a few words on what to change" : "Nothing to post yet. Write a comment, or approve.",
                systemImage: "pencil"
            )
        }
    }

    @ViewBuilder
    private func trouble(_ problem: PostingProblem) -> some View {
        Text(problem.explanation).foregroundStyle(.palette(\.removed))
        switch problem {
        case .mayNotWrite, .notSignedIn: GitHubConnection(owner: review.id.owner, replacesToken: true)
        case .unanswered: Button("Look at the pull request") { openURL(review.id.url) }
        case .offline, .refused: EmptyView()
        }
    }

    private func posted(_ page: URL) -> some View {
        Section {
            Label("Your review is on GitHub.", systemImage: "checkmark.circle.fill")
            Button("Open on GitHub") { openURL(page) }
            Button("Done") { dismiss() }
        }
        .raisedRows()
    }
}
