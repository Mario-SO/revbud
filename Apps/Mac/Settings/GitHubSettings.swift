import DesignSystem
import SwiftUI

/// Who revbud is on GitHub, what it shows from there, and whether it may post.
struct GitHubSettings: View {
    @AppStorage(OpeningPreference.showsWaitingList) private var showsWaitingList = true
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn

    var body: some View {
        Form {
            Section {
                GitHubConnection()
                    .padding(.vertical, 2)
            } header: {
                Text("Account")
            } footer: {
                quiet("Connect to open private pull requests, and to see which ones wait for you.")
            }

            Section("Reading") {
                Toggle(isOn: $showsWaitingList) {
                    Text("Pull requests waiting for you")
                    quiet("Lists them where you open one, with the ones you opened.")
                }
                Toggle(isOn: $showsDiscussions) {
                    Text("Comments from GitHub in the diff")
                    quiet("Shows what others said under the lines it is about. All of it is beside the diff too.")
                }
            }

            Section {
                Toggle(isOn: $postsReviews) {
                    Text("Post reviews to GitHub")
                    quiet("Puts your comments under the lines they are about, and lets you approve. It takes a token that may write to pull requests.")
                }
            } header: {
                Text("Posting")
            } footer: {
                quiet(postsReviews
                    ? "Nothing is posted until you press the button for it, or \(WindowCommand.postComments.keys). Your comments are then posted at once."
                    : "While this is off, revbud only reads, and never writes to GitHub.")
            }
        }
    }

    private func quiet(_ words: LocalizedStringKey) -> some View {
        Text(words).foregroundStyle(.palette(\.secondaryText))
    }
}
