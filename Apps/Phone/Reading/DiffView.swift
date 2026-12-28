import Appearance
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The whole pull request, one file after another.
struct DiffView: UIViewRepresentable {
    let session: ReadingSession
    let review: Review
    let discussions: [Discussion]
    /// The room the bar takes from below, once it rests.
    let covered: CGFloat
    let top: CGFloat

    @Environment(\.palette) private var palette
    @Environment(\.codeStyle) private var style
    @Environment(\.syntaxHighlighter) private var highlighter
    @AppStorage(ReadingPreference.marksViewed) private var marksViewed = true

    func makeCoordinator() -> DiffController { DiffController(session: session) }

    func makeUIView(context: Context) -> UITableView { context.coordinator.table }

    func updateUIView(_ table: UITableView, context: Context) {
        context.coordinator.show(DiffController.Sight(
            files: session.reader.files, comments: session.ownComments, posted: review.posted, viewed: review.viewed,
            discussions: discussions, palette: palette, style: style, top: top, covered: covered,
            selection: session.markup.selection, draft: session.markup.draft?.subject,
            showsAim: session.moment == .tools, aim: session.aim, marksViewed: marksViewed
        ), of: review, highlighting: highlighter, jump: session.reader.focusedPane.jump)
    }

    static func dismantleUIView(_ table: UITableView, coordinator: DiffController) { coordinator.close() }
}
