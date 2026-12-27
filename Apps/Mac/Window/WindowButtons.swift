import SwiftUI

extension View {
    /// Takes away the title bar. Close, minimise and zoom keep their place at the top left and
    /// show when the pointer comes near.
    func hidesTitleBar() -> some View { modifier(HiddenTitleBar()) }

    /// Says that something lies where the window's buttons are, so they have to stay away.
    func coversWindowButtons(_ isCovering: Bool) -> some View {
        preference(key: CoveredWindowButtons.self, value: isCovering)
    }
}

/// AppKit centres the window's buttons on the top row only when there is a toolbar.
struct CentersWindowButtons: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
            .sharedBackgroundVisibility(.hidden)
            // Even an empty item takes the clicks meant for what is under it.
            .hidden()
    }
}

private struct HiddenTitleBar: ViewModifier {
    @State private var areButtonsCovered = false

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(CoveredWindowButtons.self) { areButtonsCovered = $0 }
            .ignoresSafeArea()
            .background { WindowButtons(areCovered: areButtonsCovered).ignoresSafeArea() }
            .toolbar { CentersWindowButtons() }
            .toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    }
}

private struct CoveredWindowButtons: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Fades the window's own buttons, which SwiftUI has no way to reach.
private struct WindowButtons: NSViewRepresentable {
    let areCovered: Bool

    func makeNSView(context: Context) -> Fader { Fader() }

    func updateNSView(_ fader: Fader, context: Context) { fader.areCovered = areCovered }

    final class Fader: NSView {
        /// AppKit gives the buttons' place to the toolbar once they are fully transparent.
        private static let unseen = 0.01

        /// Faded buttons still take clicks, so under something else they have to go altogether.
        var areCovered = false {
            didSet { if areCovered != oldValue { coverButtons() } }
        }
        private var isPointerNear = false

        private var buttons: [NSButton] {
            [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap { window?.standardWindowButton($0) }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            buttons.forEach { $0.isHidden = areCovered }
            fadeButtons(to: Self.unseen)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)

            let height = WindowLayout.topRowMiddle * 2
            let corner = CGRect(x: 0, y: bounds.maxY - height, width: WindowLayout.windowControlsWidth, height: height)
            addTrackingArea(NSTrackingArea(rect: corner, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
        }

        override func mouseEntered(with event: NSEvent) {
            isPointerNear = true
            if !areCovered { fadeButtons(to: 1) }
        }

        override func mouseExited(with event: NSEvent) {
            isPointerNear = false
            fadeButtons(to: Self.unseen)
        }

        /// Fades them while the sidebar leaves. Those nobody sees go at once.
        private func coverButtons() {
            guard areCovered, isPointerNear else {
                buttons.forEach { $0.isHidden = areCovered }
                return fadeButtons(to: isPointerNear ? 1 : Self.unseen)
            }
            fadeButtons(to: Self.unseen) { [weak self] in
                // The sidebar may be back by now.
                guard let self, areCovered else { return }
                buttons.forEach { $0.isHidden = true }
            }
        }

        private func fadeButtons(to opacity: Double, then finish: (@MainActor () -> Void)? = nil) {
            NSAnimationContext.runAnimationGroup { animation in
                animation.duration = 0.15
                buttons.forEach { $0.animator().alphaValue = opacity }
            } completionHandler: {
                MainActor.assumeIsolated { finish?() }
            }
        }
    }
}
