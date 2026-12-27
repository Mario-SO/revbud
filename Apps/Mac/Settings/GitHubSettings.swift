import DesignSystem
import SwiftUI

/// Who revbud is on GitHub.
struct GitHubSettings: View {
    var body: some View {
        Form {
            Section {
                GitHubConnection()
                    .padding(.vertical, 2)
            } header: {
                Text("Account")
            } footer: {
                Text("Connect to open private pull requests. revbud only reads, and never writes to GitHub.")
                    .foregroundStyle(.palette(\.secondaryText))
            }
        }
    }
}
