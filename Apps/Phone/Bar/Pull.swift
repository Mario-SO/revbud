import SwiftUI
import UIKit

/// A finger that pulls the bar, wherever on it that finger came down. A drag of SwiftUI's waits for
/// the buttons and lists under it, and only moves the bar once they are done with the finger.
struct Pull: UIGestureRecognizerRepresentable {
    enum Event {
        case began
        /// How far up the finger went since it began, in points.
        case moved(CGFloat)
        /// How fast it was going up, in points a second.
        case ended(CGFloat)
    }

    let isEnabled: Bool
    let act: (Event) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Referee { Referee() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pan.isEnabled = isEnabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        if pan.isEnabled != isEnabled { pan.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began:
            // It moved a little before it counted as pulling, and the bar should not jump after it.
            pan.setTranslation(.zero, in: nil)
            act(.began)
        case .changed: act(.moved(-pan.translation(in: nil).y))
        case .ended: act(.ended(-pan.velocity(in: nil).y))
        case .cancelled, .failed: act(.ended(0))
        default: break
        }
    }

    /// Whose finger it is: the bar's, or that of a list in it that can still scroll that way.
    final class Referee: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer, let view = pan.view else { return false }
            let speed = pan.velocity(in: view)
            guard abs(speed.y) > abs(speed.x) else { return false }
            guard let list = list(under: pan.location(in: view), in: view) else { return true }
            let first = -list.adjustedContentInset.top
            let last = max(first, list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height)
            return speed.y > 0 ? list.contentOffset.y <= first + 1 : list.contentOffset.y >= last - 1
        }

        /// A list waits until it is clear that the bar doesn't want the finger, which is at once.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && other.view is UIScrollView && !(other.view is UITableView)
        }

        private func list(under point: CGPoint, in view: UIView) -> UIScrollView? {
            var hit = view.hitTest(point, with: nil)
            while let found = hit {
                if let list = found as? UIScrollView { return list is UITableView || !list.isScrollEnabled ? nil : list }
                hit = found.superview
            }
            return nil
        }
    }
}
