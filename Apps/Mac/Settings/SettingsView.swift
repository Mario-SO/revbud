import Accounts
import DesignSystem
import SwiftUI

/// The Settings window, laid out like the main one: the panes are listed on the window's
/// surface, and the chosen one floats beside them.
struct SettingsView: View {
    @AppStorage(SettingsPane.key) private var pane = SettingsPane.general

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(pane: $pane)
                .frame(width: 204)

            page
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
                .scrollEdgeEffectStyle(.soft, for: .top)
                .contentMargins(.top, 6, for: .scrollContent)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .safeAreaBar(edge: .top, alignment: .leading, spacing: 0) { title }
                .id(pane)
                .floatingPane()
            .padding([.vertical, .trailing], WindowLayout.margin)
        }
        .foregroundStyle(.palette(\.text))
        .background(.palette(\.surface))
        .ignoresSafeArea()
        .toolbar { CentersWindowButtons() }
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .navigationTitle(pane.title)
        .frame(width: 740)
        .frame(minHeight: 440, idealHeight: 680, maxHeight: .infinity)
        .background { TallWindow() }
    }

    private var title: some View {
        HStack(spacing: 12) {
            SettingsTile(pane: pane, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(pane.title).font(.title2.bold())
                Text(pane.purpose).foregroundStyle(.palette(\.secondaryText))
            }
        }
        .padding(.leading, 24)
        .frame(height: 68)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private var page: some View {
        switch pane {
        case .gitHub: GitHubSettings()
        case .general: GeneralSettings()
        case .appearance: AppearanceSettings()
        case .reading: ReadingSettings()
        case .files: FilesSettings()
        case .editor: EditorSettings()
        case .shortcuts: ShortcutSettings()
        }
    }
}

/// Not a `List`, which marks the chosen row in the system's blue whatever the theme.
private struct SettingsSidebar: View {
    @Binding var pane: SettingsPane

    @Environment(Updater.self) private var updater

    var body: some View {
        VStack(spacing: 16) {
            row(.gitHub) { AccountRow() }

            ForEach(SettingsPane.groups, id: \.self) { group in
                VStack(spacing: 2) {
                    ForEach(group) { pane in
                        row(pane) {
                            HStack(spacing: 8) {
                                SettingsTile(pane: pane)
                                Text(pane.title)
                                if pane == .general, updater.available != nil {
                                    Spacer(minLength: 0)
                                    Circle().fill(.palette(\.text)).frame(width: 6, height: 6)
                                        .accessibilityLabel("A new version is ready")
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 10)
        .choosing(pane, from: SettingsPane.allCases, columns: 1) { pane = $0 }
        .accessibilityLabel("Settings")
        .padding(.top, 52)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func row(_ row: SettingsPane, @ViewBuilder label: () -> some View) -> some View {
        SidebarRow(isChosen: row == pane, choose: { pane = row }, label: label)
    }
}

private struct SidebarRow<Label: View>: View {
    let isChosen: Bool
    let choose: () -> Void
    @ViewBuilder let label: Label

    @State private var isHovered = false

    var body: some View {
        Button(action: choose) {
            label
                .fontWeight(isChosen ? .semibold : .regular)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.palette(\.text).opacity(isChosen ? 0.09 : isHovered ? 0.05 : 0), in: .rect(cornerRadius: 8))
                .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .focusable(false)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// GitHub says in the sidebar whether revbud is connected, so nobody has to look for it.
private struct AccountRow: View {
    @Environment(Account.self) private var account

    var body: some View {
        HStack(spacing: 9) {
            SettingsTile(pane: .gitHub, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(SettingsPane.gitHub.title)
                Text(status)
                    .font(.caption)
                    .fontWeight(.regular)
                    .foregroundStyle(.palette(\.secondaryText))
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var status: String {
        switch account.status {
        case .signedIn(let connection): connection.name
        case .starting, .waiting: "Connecting…"
        case .signedOut: "Not connected"
        }
    }
}

/// Opens Settings, for anyone who doesn't look in the menu.
struct SettingsButton: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        QuietButton("Settings", systemImage: "gearshape") { openSettings() }
    }
}
