import DesignSystem
import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form { PalettePreference() }
            .formStyle(.grouped)
            .frame(width: 420)
    }
}
