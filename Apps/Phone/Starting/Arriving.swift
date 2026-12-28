import SwiftUI

extension View {
    /// Brings a part of a page in after the parts before it. The first ones have more of a way to
    /// come, and the gaps get shorter, so it reads as one movement.
    func arrives(_ order: Int) -> some View { modifier(Arriving(order: order)) }
}

private struct Arriving: ViewModifier {
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isHere = false

    func body(content: Content) -> some View {
        content
            .opacity(isHere ? 1 : 0)
            .offset(y: isHere || reducesMotion ? 0 : max(18 - CGFloat(order) * 3, 6))
            .blur(radius: isHere || reducesMotion ? 0 : 4)
            .onAppear {
                let delay = reducesMotion ? 0 : [0, 0.07, 0.13, 0.18, 0.22][min(order, 4)]
                withAnimation(.smooth(duration: reducesMotion ? 0.2 : 0.5).delay(delay)) { isHere = true }
            }
    }
}
