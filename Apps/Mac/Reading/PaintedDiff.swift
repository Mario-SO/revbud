import Appearance
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// A prototype that does what `DiffView` does, faster. Its lines are painted on one page instead
/// of being a view each. What people write between them, and what they click, are still views.
///
/// `revbud -paintsDiff YES` turns it on.
struct PaintedDiff: View {
    static let isOn = UserDefaults.standard.bool(forKey: "paintsDiff")

    let review: Review
    let pane: ReadingPane

    @Environment(ReadingSession.self) private var session
    @Environment(\.codeStyle) private var codeStyle
    @Environment(\.palette) private var palette
    @Environment(\.isPaneNarrow) private var isPaneNarrow
    @Environment(\.bottomInset) private var bottomInset
    @Environment(\.headerTrailingInset) private var trailingInset
    @Environment(\.fontResolutionContext) private var fonts
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @State private var width: CGFloat = 0
    @FocusState private var isFocused: Bool

    var body: some View {
        PaintedScroll(sight: sight, jump: pane.jump, pane: pane, session: session) { isFocused = true }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            .background(.palette(\.background))
            .modifier(DiffKeyboard(pane: pane, isFocused: $isFocused))
    }

    private var sight: DiffPage.Sight {
        let (reader, markup) = (session.reader, session.markup)
        let page = DiffRuler.Page(
            of: review, in: pane, session: session, showsDiscussions: showsDiscussions,
            style: codeStyle, width: width, isNarrow: isPaneNarrow, bottomInset: bottomInset
        )
        // Few files have any, and the others needn't be looked through.
        let marked = Set(review.comments.compactMap(\.subject.path) + [markup.selection?.path, markup.draft?.subject.path].compactMap(\.self))
        let hidden = session.commentsOnGitHub
        let outcomes = session.desk.secondPass?.outcomes

        return DiffPage.Sight(
            page: page,
            paper: DiffPage.Paper(
                palette: palette, font: codeStyle.font.resolve(in: fonts).ctFont,
                numberFont: codeStyle.font(scaledBy: 0.88).resolve(in: fonts).ctFont,
                contextFont: codeStyle.font(scaledBy: 0.86).resolve(in: fonts).ctFont, tabWidth: codeStyle.tabWidth
            ),
            viewed: Set(page.files.filter(review.hasViewed).map(\.path)),
            showsWholeFiles: reader.showsWholeFiles,
            trailingInset: trailingInset,
            numbers: Dictionary(page.comments.map { ($0.id, markup.number(of: $0, in: review)) }) { first, _ in first },
            outcomes: Dictionary(page.discussions.compactMap { discussion in
                review.comment(startingWith: discussion).flatMap { outcomes?[$0.id]?.label }.map { (discussion.id, $0) }
            }) { first, _ in first },
            marks: Dictionary(page.files.filter { marked.contains($0.path) }.map { file in
                (file.path, LineMarks(in: file, of: review, markup: markup, notesFollowLines: true, leavingOut: hidden))
            }) { first, _ in first },
            matches: reader.matches,
            cursor: pane.cursor,
            isActive: reader.focusedPane === pane && !reader.isInFileList
        )
    }
}

private struct PaintedScroll: NSViewRepresentable {
    let sight: DiffPage.Sight
    let jump: ReadingPane.Jump?
    let pane: ReadingPane
    let session: ReadingSession
    let takeKeyboard: () -> Void

    @Environment(\.syntaxHighlighter) private var highlighter

    func makeNSView(context: Context) -> NSScrollView {
        let view = NSScrollView()
        view.documentView = DiffPage(of: pane, in: session)
        view.hasVerticalScroller = true
        view.scrollerStyle = .overlay
        view.verticalScroller?.controlSize = .small
        view.automaticallyAdjustsContentInsets = false
        view.drawsBackground = false
        view.contentView.postsBoundsChangedNotifications = true
        view.contentView.postsFrameChangedNotifications = true
        return view
    }

    func updateNSView(_ view: NSScrollView, context: Context) {
        guard let diff = view.documentView as? DiffPage, sight.page.width > 0 else { return }
        diff.takeKeyboard = takeKeyboard
        diff.highlighter = highlighter
        diff.environment = context.environment
        diff.show(sight)
        diff.follow(jump)
    }

    static func dismantleNSView(_ view: NSScrollView, coordinator: ()) { (view.documentView as? DiffPage)?.leave() }
}

/// A header, or a row that is more than code. There are never more than a few.
struct RowOverPage: View {
    enum Content: Equatable {
        case header(ChangedFile, isFolded: Bool, isViewed: Bool)
        case row(DiffRow, number: Int, outcome: String?)
    }

    let content: Content
    let path: String
    let pane: ReadingPane
    let gutter: Gutter
    let width: CGFloat
    let session: ReadingSession
    /// Hears how tall it is, for as long as it changes.
    let grow: (CGFloat) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch content {
            case .header(let file, let isFolded, let isViewed):
                FileHeader(file: file, pane: pane, isFolded: isFolded, isViewed: isViewed)
            case .row(.gap(let gap), _, _):
                // It is see-through, and the painted one is behind it.
                GapRow(gap: gap, path: path).background(.palette(\.background))
            case .row(.comment(let comment), let number, _): CommentNote(comment: comment, number: number, pane: pane)
            case .row(.draft(let draft), _, _):
                // The diff doesn't hear of keys in here, and Escape leaves the comment.
                Composer(draft: draft).readsKeys(when: false) { session.perform(key: $0) }
            case .row(.discussion(let discussion), _, let outcome): DiscussionNote(discussion: discussion, outcome: outcome)
            case .row(.line, _, _), .row(.pair, _, _): EmptyView()
            }
        }
        .environment(\.gutter, gutter)
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { grow($0) }
        .frame(maxHeight: .infinity, alignment: .top)
        // Reviews are read beside the agent, so the click that brings the window forward counts.
        .allowsWindowActivationEvents(true)
        // Another row in the same view starts afresh.
        .id(path)
    }
}
