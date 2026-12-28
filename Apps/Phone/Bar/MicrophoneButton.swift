import Appearance
import DesignSystem
import SwiftUI

/// The main action: a tap starts listening, and so does holding it, until the finger lets go.
struct MicrophoneButton: View {
    let session: ReadingSession
    let size: CGFloat
    /// Glass doesn't fade with its view, so it has to go by itself. The finger may still be down on it.
    let isThere: Bool

    @Environment(\.palette) private var palette
    @State private var pressedAt: Date?

    var body: some View {
        Image(systemName: "mic.fill")
            .font(.system(size: 13 + (size - 38) * 0.36, weight: .semibold))
            .foregroundStyle(.palette(\.onPen))
            .opacity(isThere ? 1 : 0)
            .frame(width: size, height: size)
            .contentShape(.circle.inset(by: -6))
            .glassEffect(isThere ? .regular.tint(Color(palette.pen)).interactive() : .identity, in: .circle)
            .gesture(press)
            .sensoryFeedback(.impact(weight: .medium), trigger: pressedAt) { $1 != nil }
            .accessibilityElement()
            .accessibilityLabel("Speak a comment")
            .accessibilityValue(session.subject?.label ?? "")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { session.speak() }
            .accessibilityHidden(!isThere)
    }

    private var press: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard pressedAt == nil else { return }
                pressedAt = .now
                // At once: waiting to see whether it is a tap would swallow the first word.
                session.speak()
            }
            .onEnded { _ in
                let held = pressedAt.map { Date.now.timeIntervalSince($0) } ?? 0
                pressedAt = nil
                if held > 0.5 { session.keepSpoken() }
            }
    }
}
