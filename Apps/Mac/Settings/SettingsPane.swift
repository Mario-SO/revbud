import SwiftUI

/// The pages of Settings, in the order of the sidebar.
enum SettingsPane: String, CaseIterable, Identifiable {
    case gitHub, interface, themes, code, files, editor, shortcuts

    /// Where the pane that is open is kept, to open Settings on another.
    static let key = "settingsPane"

    /// Panes about the same thing stand together.
    static let groups: [[SettingsPane]] = [[.interface, .themes, .code], [.files, .editor, .shortcuts]]

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .gitHub: "GitHub"
        case .interface: "Interface"
        case .themes: "Themes"
        case .code: "Code"
        case .files: "Files"
        case .editor: "Editor and terminal"
        case .shortcuts: "Shortcuts"
        }
    }

    var symbol: String {
        switch self {
        case .gitHub: "person.fill"
        case .interface: "macwindow"
        case .themes: "paintpalette.fill"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .files: "folder.fill"
        case .editor: "terminal.fill"
        case .shortcuts: "command"
        }
    }

    /// The only colours in the app that don't come from the palette. They tell the panes apart,
    /// so they stay the same in every theme.
    var tile: [Color] {
        switch self {
        case .gitHub: [Color(red: 0.32, green: 0.35, blue: 0.40), Color(red: 0.13, green: 0.15, blue: 0.18)]
        case .interface: [Color(red: 0.36, green: 0.74, blue: 0.85), Color(red: 0.10, green: 0.47, blue: 0.66)]
        case .themes: [Color(red: 0.98, green: 0.55, blue: 0.36), Color(red: 0.80, green: 0.29, blue: 0.62)]
        case .code: [Color(red: 0.29, green: 0.73, blue: 0.56), Color(red: 0.07, green: 0.48, blue: 0.42)]
        case .files: [Color(red: 0.41, green: 0.69, blue: 0.98), Color(red: 0.15, green: 0.44, blue: 0.87)]
        case .editor: [Color(red: 0.63, green: 0.55, blue: 0.95), Color(red: 0.40, green: 0.31, blue: 0.79)]
        case .shortcuts: [Color(red: 0.62, green: 0.65, blue: 0.70), Color(red: 0.41, green: 0.44, blue: 0.50)]
        }
    }
}

/// A pane's symbol on its coloured tile.
struct SettingsTile: View {
    let pane: SettingsPane
    var size: CGFloat = 20

    var body: some View {
        Image(systemName: pane.symbol)
            .font(.system(size: size * (pane == .code ? 0.43 : 0.52), weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(colors: pane.tile, startPoint: .top, endPoint: .bottom),
                in: .rect(cornerRadius: size * 0.27, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
