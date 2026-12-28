import Observation
import QuartzCore
import UIKit

/// A value on a spring. A finger can take hold of it at any time, and it carries on from where it is
/// and as fast as it was going. SwiftUI's own animations don't say where they are halfway.
@Observable
final class Glide: NSObject {
    private(set) var value: CGFloat
    @ObservationIgnored private(set) var velocity: CGFloat = 0
    @ObservationIgnored private(set) var target: CGFloat
    @ObservationIgnored var moved: (CGFloat) -> Void = { _ in }

    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var start = (distance: CGFloat(0), velocity: CGFloat(0), time: CFTimeInterval(0))
    @ObservationIgnored private var spring = (frequency: CGFloat(0), damping: CGFloat(1))
    @ObservationIgnored private var arrived: () -> Void = {}

    init(_ value: CGFloat) {
        self.value = value
        target = value
    }

    var isMoving: Bool { link != nil }

    /// Goes there at once, as under a finger.
    func place(_ value: CGFloat) {
        stop()
        target = value
        show(value)
    }

    /// - Parameters:
    ///   - velocity: What a finger let go with, in points a second. Nil to keep the present one.
    ///   - response: How long it takes, about.
    ///   - damping: Below 1 it goes a little too far, for what was thrown.
    func go(
        to target: CGFloat, velocity: CGFloat? = nil, response: CGFloat = 0.34, damping: CGFloat = 1, then arrived: @escaping () -> Void = {}
    ) {
        // Already on its way there. Starting again would take the speed out of a throw.
        if velocity == nil, link != nil, target == self.target { return self.arrived = arrived }
        self.target = target
        self.arrived = arrived
        guard !UIAccessibility.isReduceMotionEnabled, abs(target - value) > 0.3 || abs(velocity ?? self.velocity) > 1 else {
            stop()
            show(target)
            return arrived()
        }
        start = (value - target, velocity ?? self.velocity, CACurrentMediaTime())
        spring = (2 * .pi / response, damping)
        self.velocity = start.velocity
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        velocity = 0
    }

    @objc private func step(_ link: CADisplayLink) {
        let time = CGFloat(max(0, link.targetTimestamp - start.time))
        let (place, speed) = Self.motion(from: start.distance, velocity: start.velocity, frequency: spring.frequency, damping: spring.damping, at: time)
        velocity = speed
        if abs(place) < 0.25, abs(speed) < 8 {
            stop()
            show(target)
            arrived()
        } else {
            show(target + place)
        }
    }

    private func show(_ value: CGFloat) {
        guard value != self.value else { return }
        self.value = value
        moved(value)
    }

    /// Where a spring is after a while, and how fast it moves, counted from where it rests.
    static func motion(
        from distance: CGFloat, velocity: CGFloat, frequency: CGFloat, damping: CGFloat, at time: CGFloat
    ) -> (place: CGFloat, velocity: CGFloat) {
        let decay = exp(-damping * frequency * time)
        guard damping < 1 else {
            let push = velocity + frequency * distance
            return ((distance + push * time) * decay, (velocity - frequency * push * time) * decay)
        }
        let swing = frequency * (1 - damping * damping).squareRoot()
        let push = (velocity + damping * frequency * distance) / swing
        let (sine, cosine) = (sin(swing * time), cos(swing * time))
        let place = (distance * cosine + push * sine) * decay
        return (place, decay * swing * (push * cosine - distance * sine) - damping * frequency * place)
    }
}

/// Less and less the further something is pulled past its end.
func rubberBand(_ distance: CGFloat, over room: CGFloat) -> CGFloat {
    distance * room * 0.55 / (room + 0.55 * abs(distance))
}

/// Where a finger's throw would end, as a scroll view works it out.
func thrown(from value: CGFloat, velocity: CGFloat) -> CGFloat { value + velocity / 1000 * 0.99 / (1 - 0.99) }
