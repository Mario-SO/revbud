import Accounts
import DesignSystem
import SwiftUI

/// Who revbud is on GitHub, what it shows from there, and whether it may post.
struct GitHubSettings: View {
    @Environment(Account.self) private var account
    @AppStorage(OpeningPreference.showsWaitingList) private var showsWaitingList = true
    @AppStorage(PostingPreference.isOnKey) private var postsReviews = PostingPreference.startsOn

    var body: some View {
        Form {
            Section("Account") {
                if account.connection == nil {
                    VStack(alignment: .leading, spacing: 8) {
                        SettingLabel("Open private pull requests", symbol: "lock.open")
                        SettingLabel("See which ones wait for you", symbol: "tray.full")
                        SettingLabel("Post your comments, and approve", symbol: "paperplane")
                    }
                    .padding(.vertical, 4)
                }
                GitHubConnection()
                    .padding(.vertical, 4)
                    .slimScrollBar()
            }

            Section {
                SettingSwitch(
                    "Pull requests waiting for you", "Lists them where you open one.",
                    symbol: "tray.full", isOn: $showsWaitingList
                )
                SettingSwitch(
                    "Post reviews", "Lets you put your comments on GitHub, and approve.",
                    symbol: "paperplane", isOn: $postsReviews
                )
            } header: {
                Text("What goes back and forth")
            } footer: {
                Text(postsReviews
                    ? "Nothing is posted until you press the button for it, or \(WindowCommand.postComments.keys)."
                    : "revbud only reads while posting is off.")
                    .foregroundStyle(.palette(\.secondaryText))
            }
        }
    }
}
