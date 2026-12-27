import SwiftUI

extension View {
    /// Takes away the title bar. Close, minimise and zoom keep their place at the top left and
    /// show when the pointer comes near.
    func hidesTitleBar() -> some View {
        ignoresSafeArea()
            .background { WindowButtons().ignoresSafeArea() }
            .toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    }
}

/// Fades the window's own buttons, which SwiftUI has no way to reach.
private struct WindowButtons: NSViewRepresentable {
    func makeNSView(context: Context) -> Fader { Fader() }

    func updateNSView(_ fader: Fader, context: Context) {}

    final class Fader: NSView {
        /// AppKit gives the buttons' place to the toolbar once they are fully transparent.
        private static let unseen = 0.01

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            fadeButtons(to: Self.unseen)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)

            let height = WindowLayout.topRowMiddle * 2
            let corner = CGRect(x: 0, y: bounds.maxY - height, width: WindowLayout.windowControlsWidth, height: height)
            addTrackingArea(NSTrackingArea(rect: corner, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
        }

        override func mouseEntered(with event: NSEvent) { fadeButtons(to: 1) }

        override func mouseExited(with event: NSEvent) { fadeButtons(to: Self.unseen) }

        private func fadeButtons(to opacity: Double) {
            NSAnimationContext.runAnimationGroup { animation in
                animation.duration = 0.15
                for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                    window?.standardWindowButton(kind)?.animator().alphaValue = opacity
                }
            }
        }
    }
}
