import SwiftUI

/// The pages of Settings, in the order of the sidebar.
enum SettingsPane: String, CaseIterable, Identifiable {
    case gitHub, general, appearance, reading, files, editor, shortcuts

    /// Where the pane that is open is kept, to open Settings on another.
    static let key = "settingsPane"

    /// Panes about the same thing stand together.
    static let groups: [[SettingsPane]] = [[.general, .appearance, .reading], [.files, .editor, .shortcuts]]

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .gitHub: "GitHub"
        case .general: "General"
        case .appearance: "Appearance"
        case .reading: "Reading"
        case .files: "Files"
        case .editor: "Editor and terminal"
        case .shortcuts: "Shortcuts"
        }
    }

    /// What it is for, under its title.
    var purpose: LocalizedStringKey {
        switch self {
        case .gitHub: "Your account, and what goes back and forth"
        case .general: "Your version, updates and the tour"
        case .appearance: "The theme, its accent, and the type of the code"
        case .reading: "How a pull request is laid out"
        case .files: "What to leave out of a review"
        case .editor: "From revbud to your code, and back"
        case .shortcuts: "Everything your keyboard can do here"
        }
    }

    var symbol: String {
        switch self {
        case .gitHub: "person.fill"
        case .general: "gearshape.fill"
        case .appearance: "paintpalette.fill"
        case .reading: "plus.forwardslash.minus"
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
        case .general: [Color(red: 0.62, green: 0.65, blue: 0.70), Color(red: 0.41, green: 0.44, blue: 0.50)]
        case .appearance: [Color(red: 0.98, green: 0.55, blue: 0.36), Color(red: 0.80, green: 0.29, blue: 0.62)]
        case .reading: [Color(red: 0.29, green: 0.73, blue: 0.56), Color(red: 0.07, green: 0.48, blue: 0.42)]
        case .files: [Color(red: 0.41, green: 0.69, blue: 0.98), Color(red: 0.15, green: 0.44, blue: 0.87)]
        case .editor: [Color(red: 0.63, green: 0.55, blue: 0.95), Color(red: 0.40, green: 0.31, blue: 0.79)]
        case .shortcuts: [Color(red: 0.36, green: 0.74, blue: 0.85), Color(red: 0.10, green: 0.47, blue: 0.66)]
        }
    }
}

/// A pane's symbol on its coloured tile.
struct SettingsTile: View {
    let pane: SettingsPane
    var size: CGFloat = 20

    var body: some View {
        Image(systemName: pane.symbol)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                LinearGradient(colors: pane.tile, startPoint: .top, endPoint: .bottom),
                in: .rect(cornerRadius: size * 0.27, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
