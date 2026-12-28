import SwiftUI

extension View {
    /// Keeps the window where it is while the pointer is over this. What lies where the title bar
    /// would be still moves the window when it is dragged, also when it has a drag of its own.
    func keepsWindowStill() -> some View { background { StillWindow() } }
}

/// macOS moves a window by its title bar without asking the views in it. Only the window itself
/// can refuse, and it has to before the button goes down.
private struct StillWindow: NSViewRepresentable {
    func makeNSView(context: Context) -> Holder { Holder() }

    func updateNSView(_ holder: Holder, context: Context) {}

    final class Holder: NSView {
        private var isHolding = false {
            didSet { if isHolding != oldValue { window?.isMovable = !isHolding } }
        }

        override init(frame: NSRect) {
            super.init(frame: frame)
            // The click that brings the window forward can begin a drag too.
            let options: NSTrackingArea.Options = [.mouseEnteredAndExited, .activeAlways, .inVisibleRect]
            addTrackingArea(NSTrackingArea(rect: .zero, options: options, owner: self))
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        /// It may go while the pointer is over it, and then never hears that the pointer left.
        override func viewWillMove(toWindow newWindow: NSWindow?) {
            isHolding = false
            super.viewWillMove(toWindow: newWindow)
        }

        override func mouseEntered(with event: NSEvent) { isHolding = true }

        override func mouseExited(with event: NSEvent) { isHolding = false }
    }
}
