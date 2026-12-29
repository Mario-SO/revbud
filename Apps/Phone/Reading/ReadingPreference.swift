/// How much of a pull request to show, kept between reviews.
enum ReadingPreference {
    static let hidesWhitespace = "hidesWhitespace"
    static let showsDiscussions = "showsDiscussions"
    /// Whether a file counts as viewed once its end has been on screen.
    static let marksViewed = "marksViewedWhileReading"
}
