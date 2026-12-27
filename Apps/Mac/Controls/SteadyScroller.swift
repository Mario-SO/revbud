import AppKit

/// A scroll bar that shows what it is told and not what its scroll view thinks. A lazy stack
/// makes up its height as it goes, and a knob that follows that changes size and jumps.
final class SteadyScroller: NSScroller {
    /// Scrolls to where the knob was taken, from 0 to 1.
    var drag: (Double) -> Void = { _ in }

    private var isDragged = false

    override class var isCompatibleWithOverlayScrollers: Bool { true }

    func show(_ progress: Double, share: Double) {
        super.knobProportion = share
        // Under the pointer the knob is where the pointer took it.
        if !isDragged { super.doubleValue = progress }
    }

    // The scroll view sets both whenever its content moves or changes size.
    override var doubleValue: Double {
        get { super.doubleValue }
        set {}
    }

    override var knobProportion: CGFloat {
        get { super.knobProportion }
        set {}
    }

    /// Anything but moving the knob goes by what is in view, which the scroll view knows best.
    override func mouseDown(with event: NSEvent) {
        let slot = rect(for: .knobSlot)
        let knob = rect(for: .knob).height
        let length = slot.height - knob
        let part = testPart(event.locationInWindow)
        guard length > 0, part == .knob || (part != .noPart && jumpsToClicks(with: event)) else { return super.mouseDown(with: event) }

        isDragged = true
        defer { isDragged = false }
        if part != .knob { take(to: (y(of: event) - slot.minY - knob / 2) / length) }
        let start = doubleValue - y(of: event) / length

        while let event = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), event.type != .leftMouseUp {
            take(to: start + y(of: event) / length)
        }
    }

    private func take(to progress: Double) {
        let progress = min(max(progress, 0), 1)
        guard progress != doubleValue else { return }
        super.doubleValue = progress
        drag(progress)
    }

    /// The system's setting for clicks beside the knob. Option does the other thing.
    private func jumpsToClicks(with event: NSEvent) -> Bool {
        UserDefaults.standard.bool(forKey: "AppleScrollerPagingBehavior") != event.modifierFlags.contains(.option)
    }

    /// Downwards, as the knob counts.
    private func y(of event: NSEvent) -> Double {
        let y = convert(event.locationInWindow, from: nil).y
        return isFlipped ? y : -y
    }
}
