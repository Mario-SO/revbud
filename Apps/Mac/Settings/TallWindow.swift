import SwiftUI

/// Does to the Settings window what SwiftUI doesn't offer for its scene: lets the person make
/// it taller, and keeps its buttons on the same row as in the main window.
struct TallWindow: NSViewRepresentable {
    func makeNSView(context: Context) -> Reach { Reach() }

    func updateNSView(_ reach: Reach, context: Context) {}

    final class Reach: NSView {
        override func viewWillMove(toWindow newWindow: NSWindow?) {
            super.viewWillMove(toWindow: newWindow)
            NotificationCenter.default.removeObserver(self)
            guard let newWindow else { return }

            newWindow.toolbarStyle = .unified
            NotificationCenter.default.addObserver(
                self, selector: #selector(letResize), name: NSWindow.didUpdateNotification, object: newWindow
            )
        }

        /// SwiftUI takes this away again whenever it sets the window up, so once is not enough.
        @objc private func letResize() {
            guard let window, !window.styleMask.contains(.resizable) else { return }
            window.styleMask.insert(.resizable)
        }
    }
}
