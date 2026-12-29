/// Whether the tour has been seen, or skipped. Settings starts it again.
enum TourPreference {
    static let isOver = "isTourOver"
}

/// What revbud does, doing it once, making it one's own, and then the first real pull request.
enum TourPage: Int {
    case welcome, practice, theme, start

    var next: TourPage? { TourPage(rawValue: rawValue + 1) }
}
