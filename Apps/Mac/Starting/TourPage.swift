import Foundation

/// Whether the tour has been seen, or skipped. The Help menu starts it again.
enum TourPreference {
    static let isOver = "isTourOver"
}

/// The pages of the tour, in order: what revbud is, how it looks, how to review with it, and what
/// it takes to open the first pull request.
enum TourPage: Int, CaseIterable, Comparable {
    case welcome, theme, moving, marking, commenting, handingOver, connecting, ready

    static func < (one: Self, other: Self) -> Bool { one.rawValue < other.rawValue }

    var next: TourPage? { TourPage(rawValue: rawValue + 1) }
    var previous: TourPage? { TourPage(rawValue: rawValue - 1) }

    /// The first and the last have the window to themselves. The others are beside the code.
    var isBesideCode: Bool { self != .welcome && self != .ready }

    /// Whether the person reviews the sample here, and not only looks at it.
    var isPractice: Bool { self >= .moving && self <= .handingOver }
}
