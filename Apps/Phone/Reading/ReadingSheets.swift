import Observation

/// What lies over the whole review, one at a time.
@Observable
final class ReadingSheets {
    enum Sheet: Hashable, Identifiable {
        case about, posting, settings
        var id: Self { self }
    }

    var open: Sheet?
}
