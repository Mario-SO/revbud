import SwiftUI

extension View {
    /// Brings a part of a page in after the parts before it.
    func arrives(_ order: Int) -> some View { modifier(Arriving(order: order)) }
}

private struct Arriving: ViewModifier {
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isHere = false

    func body(content: Content) -> some View {
        content
            .opacity(isHere ? 1 : 0)
            .offset(y: isHere || reducesMotion ? 0 : 16)
            .blur(radius: isHere || reducesMotion ? 0 : 5)
            .onAppear {
                let motion = Animation.smooth(duration: reducesMotion ? 0.2 : 0.5)
                withAnimation(motion.delay(0.1 + 0.055 * Double(order))) { isHere = true }
            }
    }
}
