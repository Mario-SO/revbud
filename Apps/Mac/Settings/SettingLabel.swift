import DesignSystem
import SwiftUI

/// What a setting is called and what it does, with a picture to find it by.
struct SettingLabel: View {
    let title: LocalizedStringKey
    let words: LocalizedStringKey?
    let symbol: String

    init(_ title: LocalizedStringKey, _ words: LocalizedStringKey? = nil, symbol: String) {
        self.title = title
        self.words = words
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.palette(\.text).opacity(0.75))
                .frame(width: 28, height: 28)
                .background(.palette(\.text).opacity(0.07), in: .rect(cornerRadius: 7, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let words {
                    Text(words).font(.callout).foregroundStyle(.palette(\.secondaryText))
                }
            }
        }
        .padding(.vertical, 1)
    }
}

/// A setting that is on or off.
struct SettingSwitch: View {
    let label: SettingLabel
    @Binding var isOn: Bool

    init(_ title: LocalizedStringKey, _ words: LocalizedStringKey, symbol: String, isOn: Binding<Bool>) {
        label = SettingLabel(title, words, symbol: symbol)
        _isOn = isOn
    }

    var body: some View { Toggle(isOn: $isOn) { label } }
}
