import SwiftUI

/// Gives way a little the moment it is pressed, so the click is felt before anything happens.
struct PressedStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reducesMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressedStyle {
    static var pressed: PressedStyle { PressedStyle() }
}
