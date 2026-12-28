import DesignSystem
import SwiftUI

/// Every button in the bar's panels but the main one. Glass on glass can't be told apart, so it is
/// only a shade.
struct QuietStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.titleOnly)
            .font(.body.weight(.medium))
            .foregroundStyle(.palette(configuration.role == .destructive ? \.removed : \.text))
            .lineLimit(1)
            .padding(.horizontal, 17)
            .frame(minHeight: 48)
            .background(.palette(\.text).opacity(configuration.isPressed ? 0.17 : 0.1), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: configuration.isPressed ? 0.08 : 0.18), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == QuietStyle {
    static var quiet: QuietStyle { QuietStyle() }
}
