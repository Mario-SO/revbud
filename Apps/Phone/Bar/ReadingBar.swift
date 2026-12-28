import Appearance
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The one bar, as large as the moment needs: a pill while reading, tools when someone wants them,
/// and pulled up the outline of the file and the map of them all. Speaking and writing happen in it too.
struct ReadingBar: View {
    let session: ReadingSession
    let review: Review
    /// The whole screen, whatever the keyboard covers.
    let screen: CGSize
    let top: CGFloat
    /// How much of the screen it will cover once it rests.
    @Binding var covered: CGFloat
    let leave: () -> Void

    /// What it shows when it is taller than the tools.
    private enum Panel: Hashable { case browsing, speaking, writing, comments }

    private struct Grip {
        let height: CGFloat
        /// Its upper edge, from the bottom of the screen.
        let top: CGFloat
    }

    @State private var glide = Glide(BarPose.pill)
    @State private var pillWidth = Glide(120)
    @State private var panel = Panel.browsing
    @State private var heights: [Panel: CGFloat] = [:]
    @State private var grip: Grip?
    @State private var snaps = 0
    /// While the panel is drawn for the first time, too faint to see. What has no opacity isn't drawn.
    @State private var isWarmingUp = false
    @Environment(\.palette) private var palette

    var body: some View {
        let pose = BarPose(height: glide.value, pillWidth: pillWidth.value, in: screen.width)

        // Close together they flow into one another, which is how the microphone leaves the bar and comes back.
        GlassEffectContainer(spacing: 6) {
            ZStack(alignment: .bottomLeading) {
                bar(pose)
                    .padding(.leading, pose.left)
                    .padding(.bottom, pose.bottom)
                MicrophoneButton(session: session, size: pose.micSize, isThere: pose.micOpacity > 0.25)
                    .opacity(pose.micOpacity)
                    .allowsHitTesting(pose.micOpacity > 0.6)
                    .padding(.leading, pose.micLeft)
                    .padding(.bottom, pose.micBottom)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .onChange(of: session.moment, initial: true) { settle() }
        .onChange(of: heights) { if grip == nil { settle() } }
        .onChange(of: session.place, initial: true) { _, place in
            pillWidth.go(to: PlaceLabel.width(of: place, atMost: screen.width - 150), response: 0.28)
        }
        .sensoryFeedback(.selection, trigger: snaps)
        // It lies on the code: any larger and there would be none left to see.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func bar(_ pose: BarPose) -> some View {
        let shape = RoundedRectangle(cornerRadius: pose.radius, style: .continuous)

        return ZStack(alignment: .top) {
            contents(pose)
                .frame(width: screen.width - 2 * BarPose.margin)
                .opacity(isWarmingUp ? max(pose.panelOpacity, 0.002) : pose.panelOpacity)
                .allowsHitTesting(pose.panelOpacity > 0.8)
                .accessibilityHidden(pose.panelOpacity < 0.5)
            // Always there, though not to be seen: making it takes longer than a frame under a finger.
            row.frame(width: max(pose.width, BarPose.toolsWidth(in: screen.width)))
                .opacity(pose.toolsOpacity)
                .allowsHitTesting(pose.toolsOpacity > 0.6)
                .accessibilityHidden(pose.toolsOpacity < 0.6)
            if pose.pillOpacity > 0 {
                PlaceLabel(place: session.place)
                    .frame(height: pose.height)
                    .opacity(pose.pillOpacity)
            }
            if canPull {
                Capsule()
                    .fill(.palette(\.text).opacity(0.3))
                    .frame(width: 34, height: 4)
                    .padding(.top, 5)
                    .opacity(pose.gripOpacity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: pose.width, height: pose.height, alignment: .top)
        .clipShape(shape)
        .contentShape(shape)
        // Not interactive: that glass gives way under a finger like a button, and this one is pulled.
        .glassEffect(.regular, in: shape)
        .onTapGesture { if session.moment == .reading { session.turn(to: .tools) } }
        .gesture(Pull(isEnabled: canPull, act: pull))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Show the outline") { session.turn(to: .outline) }
        .accessibilityAction(named: "Show the map") { session.turn(to: .map) }
    }

    /// What is as low as the tools.
    @ViewBuilder
    private var row: some View {
        ZStack {
            if session.moment == .marked {
                MarkedRow(session: session).transition(.blurReplace)
            } else {
                ToolRow(session: session, review: review, leave: leave).transition(.blurReplace)
            }
        }
        .animation(.easeOut(duration: 0.18), value: session.moment == .marked)
        .frame(height: BarPose.tools)
    }

    private func contents(_ pose: BarPose) -> some View {
        let isTall = pose.height > BarPose.tools + 2, isBrowsing = panel == .browsing

        return ZStack(alignment: .top) {
            BrowsingPanel(
                session: session, review: review, isAwake: isBrowsing && pose.height > BarPose.pill + 0.5,
                openness: isBrowsing ? ramp(pose.height, restingHeight(of: .outline), restingHeight(of: .map)) : 0,
                size: CGSize(width: screen.width - 2 * BarPose.margin, height: restingHeight(of: .map))
            ) { heights[.browsing] = $0 } made: {
                isWarmingUp = true
                Task {
                    try? await Task.sleep(for: .milliseconds(300))
                    isWarmingUp = false
                }
            }
            .opacity(isBrowsing ? 1 : 0)
            .allowsHitTesting(isBrowsing)
            .accessibilityHidden(!isBrowsing)
            if isTall {
                switch panel {
                case .browsing: EmptyView()
                case .speaking: SpeakingPanel(session: session).measured { heights[.speaking] = $0 }.transition(.blurReplace)
                case .writing: WritingPanel(session: session).measured { heights[.writing] = $0 }.transition(.blurReplace)
                case .comments:
                    CommentsPanel(session: session, review: review, tallest: screen.height * 0.62).measured { heights[.comments] = $0 }.transition(.blurReplace)
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: panel)
    }
}

// MARK: - How tall it is

extension ReadingBar {
    private func restingHeight(of moment: ReadingSession.Moment) -> CGFloat {
        switch moment {
        case .reading: BarPose.pill
        case .tools, .marked: BarPose.tools
        case .outline: min(max(heights[.browsing] ?? 340, 210), screen.height * 0.58)
        case .map: screen.height - top - 2 * BarPose.margin
        case .speaking: max(heights[.speaking] ?? 210, BarPose.panel)
        case .writing: max(heights[.writing] ?? 170, BarPose.panel)
        case .comments: max(heights[.comments] ?? 300, BarPose.panel)
        }
    }

    private func settle(velocity: CGFloat? = nil) {
        switch session.moment {
        case .outline, .map: panel = .browsing
        case .speaking: panel = .speaking
        case .writing: panel = .writing
        case .comments: panel = .comments
        // It keeps what it showed while it goes down.
        case .reading, .tools, .marked: break
        }
        let height = restingHeight(of: session.moment)
        // Only what was thrown goes a little too far.
        glide.go(to: height, velocity: velocity, response: 0.34, damping: abs(velocity ?? 0) > 700 ? 0.86 : 1)

        let resting = BarPose(height: height, pillWidth: pillWidth.target, in: screen.width)
        // The keyboard is on its way when someone starts to write.
        covered = resting.height + resting.bottom
    }
}

// MARK: - Pulling it

extension ReadingBar {
    private var canPull: Bool {
        switch session.moment {
        case .reading, .tools, .outline, .map, .comments: true
        case .marked, .speaking, .writing: false
        }
    }

    private func pull(_ event: Pull.Event) {
        switch event {
        case .began:
            if [.reading, .tools].contains(session.moment) { panel = .browsing }
            // Wherever it is on its way to, it is in the hand now.
            glide.stop()
            grip = Grip(height: glide.value, top: BarPose.top(at: glide.value))
        case .moved(let distance):
            guard let grip else { return }
            let tallest = restingHeight(of: panel == .comments ? .comments : .map)
            let height = BarPose.height(reaching: grip.top + distance)
            glide.place(
                height > tallest ? tallest + rubberBand(height - tallest, over: 60)
                    : height < BarPose.pill ? BarPose.pill - rubberBand(BarPose.pill - height, over: 26) : height
            )
        case .ended(let velocity):
            guard let grip else { return }
            self.grip = nil
            let next = moment(at: glide.value, from: grip.height, velocity: velocity)
            if next != session.moment { snaps += 1 }
            session.turn(to: next)
            settle(velocity: velocity)
        }
    }

    /// Where it was thrown to. A flick always gets somewhere, however short it was.
    private func moment(at height: CGFloat, from start: CGFloat, velocity: CGFloat) -> ReadingSession.Moment {
        let stops: [ReadingSession.Moment] = panel == .comments ? [.reading, .tools, .comments] : [.reading, .tools, .outline, .map]
        if velocity < -1300, start > BarPose.tools + 20 { return .reading }

        let end = thrown(from: height, velocity: velocity)
        let nearest = stops.min { abs(restingHeight(of: $0) - end) < abs(restingHeight(of: $1) - end) } ?? .reading
        if velocity > 350, restingHeight(of: nearest) <= start + 1 { return stops.first { restingHeight(of: $0) > start + 8 } ?? nearest }
        if velocity < -350, restingHeight(of: nearest) >= start - 1 { return stops.last { restingHeight(of: $0) < start - 8 } ?? nearest }
        return nearest
    }
}

extension View {
    /// Says how tall it would like to be, and gets that.
    func measured(_ take: @escaping (CGFloat) -> Void) -> some View {
        fixedSize(horizontal: false, vertical: true).onGeometryChange(for: CGFloat.self, of: \.size.height, action: take)
    }
}
