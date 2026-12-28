import CoreGraphics

/// Where the bar and the microphone are when the bar has a certain height. Everything follows from
/// that one number, so a finger or a spring only ever has to move one thing.
struct BarPose: Equatable {
    static let pill: CGFloat = 38
    static let tools: CGFloat = 60
    /// The least a panel can be: from here on it is all there, and can be tapped.
    static let panel: CGFloat = 150
    static let margin: CGFloat = 8
    private static let side: CGFloat = 20
    private static let gap: CGFloat = 8

    let height: CGFloat
    let left: CGFloat
    let width: CGFloat
    /// From the bottom of the screen, or from the keyboard.
    let bottom: CGFloat
    let radius: CGFloat

    let micSize: CGFloat
    let micLeft: CGFloat
    let micBottom: CGFloat
    let micOpacity: Double

    let pillOpacity: Double
    let toolsOpacity: Double
    let panelOpacity: Double
    let gripOpacity: Double

    init(height: CGFloat, pillWidth: CGFloat, in width: CGFloat) {
        let grown = ramp(height, Self.pill, Self.tools), open = ramp(height, Self.tools, Self.panel)

        // The pill and the microphone beside it are in the middle together.
        let pillLeft = (width - pillWidth - Self.gap - Self.pill) / 2
        let left = mix(mix(pillLeft, Self.side, grown), Self.margin, open)
        let right = mix(mix(pillLeft + pillWidth, width - Self.side - Self.tools - Self.gap, grown), width - Self.margin, open)
        self.height = max(height, 24)
        self.left = left
        self.width = right - left
        bottom = mix(mix(28, 24, grown), Self.margin, open)
        radius = min(self.height / 2, mix(Self.tools / 2, 44, open))

        // It goes into the bar, to where Keep will be.
        let size = mix(mix(Self.pill, Self.tools, grown), 46, open)
        micSize = size
        micLeft = mix(mix(pillLeft + pillWidth + Self.gap, width - Self.side - Self.tools, grown), width - Self.margin - 14 - size, open)
        micBottom = mix(mix(28, 24, grown), Self.margin + 14, open)
        micOpacity = 1 - ramp(height, Self.tools + 8, Self.tools + 54)

        // What was there is gone before what comes is there: two texts at once are a smear.
        pillOpacity = 1 - ramp(height, Self.pill + 1, Self.pill + 10)
        toolsOpacity = ramp(height, Self.tools - 12, Self.tools - 1) * (1 - ramp(height, Self.tools + 6, Self.tools + 46))
        panelOpacity = ramp(height, Self.tools + 40, Self.panel - 6)
        gripOpacity = ramp(height, Self.tools - 8, Self.tools)
    }
}

extension BarPose {
    /// How wide it is with the tools in it, and the microphone beside it.
    static func toolsWidth(in width: CGFloat) -> CGFloat { width - 2 * side - tools - gap }

    /// How tall it is when its upper edge is that far from the bottom of the screen. It sinks towards the
    /// edge while it grows, and a finger holds on to the upper edge.
    static func height(reaching top: CGFloat) -> CGFloat {
        let (atPill, atTools, atPanel) = (pill + 28, tools + 24, panel + margin)
        return if top < atPill { top - 28 }
        else if top < atTools { mix(pill, tools, ramp(top, atPill, atTools)) }
        else if top < atPanel { mix(tools, panel, ramp(top, atTools, atPanel)) }
        else { top - margin }
    }

    /// Where the upper edge is, from the bottom of the screen.
    static func top(at height: CGFloat) -> CGFloat {
        height + mix(mix(28, 24, ramp(height, pill, tools)), margin, ramp(height, tools, panel))
    }
}

/// How far a value is from one number to another, from 0 to 1.
func ramp(_ value: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat { min(max((value - start) / (end - start), 0), 1) }

func mix(_ one: CGFloat, _ other: CGFloat, _ share: CGFloat) -> CGFloat { one + (other - one) * share }
