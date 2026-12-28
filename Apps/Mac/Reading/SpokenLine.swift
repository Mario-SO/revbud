import AppKit
import PullRequests

/// A painted line, for VoiceOver.
final class SpokenLine: NSAccessibilityElement {
    struct Place: Hashable {
        let path: String
        let position: LinePosition
        let side: Int
    }

    private weak var page: DiffPage?
    /// On the page.
    var place = CGRect.zero

    static func on(_ page: DiffPage) -> SpokenLine {
        let line = SpokenLine()
        line.page = page
        line.setAccessibilityRole(.staticText)
        line.setAccessibilityParent(page)
        return line
    }

    nonisolated override init() { super.init() }

    /// Asked for each time, because the page scrolls.
    nonisolated override func accessibilityFrame() -> NSRect {
        nonisolated(unsafe) let line = self // It is only ever asked on the main thread.
        return MainActor.assumeIsolated {
            guard let page = line.page, let window = page.window else { return .zero }
            return window.convertToScreen(page.convert(line.place, to: nil))
        }
    }

    nonisolated override func isAccessibilityFocused() -> Bool { false }

    nonisolated override func setAccessibilityFocused(_ isFocused: Bool) { if isFocused { bring() } }

    /// What VoiceOver asks for when it goes to something out of view.
    nonisolated private static let scrollToVisible = NSAccessibility.Action(rawValue: "AXScrollToVisible")

    nonisolated override func accessibilityActionNames() -> [NSAccessibility.Action] { [Self.scrollToVisible] }

    nonisolated override func accessibilityPerformAction(_ action: NSAccessibility.Action) { if action == Self.scrollToVisible { bring() } }

    nonisolated private func bring() {
        nonisolated(unsafe) let line = self
        MainActor.assumeIsolated { line.page?.bring(line.place) }
    }
}
