import SwiftUI

extension View {
    /// Place on the content of a scroll view. Its scroll bar floats over the content and fades
    /// when idle, even where the system is set to always show scroll bars.
    ///
    /// - Parameter scroller: Takes the place of the scroll view's own.
    func slimScrollBar(_ scroller: NSScroller? = nil) -> some View {
        background(SlimScrollBar(scroller: scroller))
    }
}

private struct SlimScrollBar: NSViewRepresentable {
    let scroller: NSScroller?

    func makeNSView(context: Context) -> Finder { Finder() }

    func updateNSView(_ finder: Finder, context: Context) {
        finder.scroller = scroller
        finder.slimDown()
    }

    /// Finds the scroll view it was put in, which SwiftUI has no way to reach.
    final class Finder: NSView {
        var scroller: NSScroller?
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
            if let scroller, let view = enclosingScrollView, view.verticalScroller !== scroller { view.verticalScroller = scroller }
            enclosingScrollView?.scrollerStyle = .overlay
            enclosingScrollView?.verticalScroller?.controlSize = .small
        }
    }
}
