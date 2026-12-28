import SwiftUI

extension View {
    /// Place on the content of a scroll view. Its scroll bar floats over the content and fades
    /// when idle, even where the system is set to always show scroll bars.
    func slimScrollBar() -> some View {
        background(SlimScrollBar())
    }
}

struct SlimScrollBar: NSViewRepresentable {
    func makeNSView(context: Context) -> Finder { Finder() }

    func updateNSView(_ finder: Finder, context: Context) {
        finder.slimDown()
    }

    /// Finds the scroll view it was put in, which SwiftUI has no way to reach.
    final class Finder: NSView {
        private var styleChanges: (any NSObjectProtocol)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            slimDown()
            styleChanges = window == nil ? nil : NotificationCenter.default.addObserver(
                forName: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.slimDown() }
            }
        }

        func slimDown() {
            enclosingScrollView?.scrollerStyle = .overlay
            enclosingScrollView?.verticalScroller?.controlSize = .small
        }
    }
}
