/// Whether the tour has been seen, or skipped. Settings starts it again.
enum TourPreference {
    static let isOver = "isTourOver"
}

/// What revbud does, doing it once, making it one's own, and then the first real pull request.
enum TourPage: Int, CaseIterable, Comparable {
    case welcome, practice, theme, start

    static func < (one: Self, other: Self) -> Bool { one.rawValue < other.rawValue }

    var next: TourPage? { TourPage(rawValue: rawValue + 1) }
}
