import Accounts
import Appearance
import DesignSystem
import Reading
import SwiftUI

struct SettingsScreen: View {
    @Environment(Account.self) private var account
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TourPreference.isOver) private var isTourOver = true
    @AppStorage(OpeningPreference.showsWaitingList) private var showsWaitingList = true
    @AppStorage(PostingPreference.isOn) private var postsReviews = true
    @PreferredTheme private var theme

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        NavigationLink { ThemeSettings() } label: {
                            LabeledContent { Text(theme.matchesSystem ? "Automatic" : theme.single.name) } label: { Label("Theme", systemImage: "paintpalette") }
                        }
                        NavigationLink { ReadingSettings() } label: { Label("Reading", systemImage: "text.alignleft") }
                        NavigationLink { VoiceSettings() } label: { Label("Voice", systemImage: "mic") }
                    }
                    Section {
                        NavigationLink {
                            Form { Section { GitHubConnection() }.raisedRows(); if account.connection != nil { disconnect } }
                                .onSurface().navigationTitle("GitHub").navigationBarTitleDisplayMode(.inline)
                        } label: {
                            LabeledContent { Text(account.connection?.name ?? "Not connected") } label: { Label("GitHub", systemImage: "person.crop.circle") }
                        }
                        Toggle(isOn: $showsWaitingList) { Label("Pull requests waiting for you", systemImage: "tray.full") }
                        Toggle(isOn: $postsReviews) { Label("Post reviews", systemImage: "paperplane") }
                    } footer: {
                        Text(postsReviews ? "Nothing is posted until you press the button for it." : "revbud only reads while posting is off.")
                    }
                    Section {
                        Button {
                            dismiss()
                            isTourOver = false
                        } label: { Label("Take the tour again", systemImage: "sparkles") }
                        Link(destination: URL(string: "https://revbud.app")!) { Label("revbud.app", systemImage: "globe") }
                        Link(destination: URL(string: "https://revbud.app/privacy")!) { Label("Privacy", systemImage: "hand.raised") }
                    } footer: {
                        Text("revbud \(version)").frame(maxWidth: .infinity).padding(.top, 8)
                    }
                }
                .raisedRows()
                .foregroundStyle(.palette(\.text))
            }
            .onSurface()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
        .usesGreenSwitches()
    }

    private var disconnect: some View {
        Section { Button("Disconnect", role: .destructive) { Task { await account.disconnect() } } }.raisedRows()
    }

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
}

extension View {
    /// The palette tints controls like text, and a switch that is on would be white on white.
    func usesGreenSwitches() -> some View { toggleStyle(GreenSwitch()) }
}

/// Tints the switch and nothing around it.
private struct GreenSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration).toggleStyle(.switch).tint(PaletteStyle.palette(\.added))
    }
}
