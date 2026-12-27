import SwiftUI

/// Drags made with something finer than a finger: Apple Pencil, a mouse or a trackpad. Fingers
/// are left alone, so they keep scrolling.
struct PrecisePointerDrag: UIGestureRecognizerRepresentable {
    let onChange: (_ start: CGPoint, _ current: CGPoint) -> Void
    let onEnd: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.allowedTouchTypes = [UITouch.TouchType.pencil, .indirectPointer].map { NSNumber(value: $0.rawValue) }
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let current = context.converter.localLocation
        let moved = context.converter.localTranslation ?? .zero
        let start = CGPoint(x: current.x - moved.x, y: current.y - moved.y)

        switch pan.state {
        case .began, .changed: onChange(start, current)
        case .ended: onEnd()
        default: break
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    /// The Pencil scrolls by default. Here it draws, so scrolling waits for this to fail.
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            other is UIPanGestureRecognizer
        }
    }
}
