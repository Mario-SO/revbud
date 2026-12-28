import SwiftUI

/// Gives a little under the finger, at once. For whatever isn't drawn in glass, which does so by itself.
struct PressedStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reducesMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
            // Down at once, and back a little slower.
            .animation(.easeOut(duration: configuration.isPressed ? 0.08 : 0.18), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressedStyle {
    static var pressed: PressedStyle { PressedStyle() }
}
