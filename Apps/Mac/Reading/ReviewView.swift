import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The main window: files on its surface, code in panes, and one glass bar over the code.
struct ReviewView: View {
    let review: Review

    @State private var session: ReadingSession
    @FileFilterPreference private var filter
    @AppStorage(SidebarPreference.isShown) private var isSidebarShown = true
    @Environment(ReviewDesk.self) private var desk
    @Environment(\.codeStyle) private var codeStyle
    @Environment(\.undoManager) private var undoManager
    @Environment(Quitting.self) private var quitting
    /// What the bar and the notices cover, for the panes to stay clear of.
    @State private var bottomHeight: CGFloat = 0

    init(review: Review, desk: ReviewDesk) {
        self.review = review
        session = ReadingSession(review, on: desk, files: review.pullRequest.files)
    }

    var body: some View {
        let files = _filter.files(in: review)

        SidebarLayout {
            FileSidebar(review: review)
        } pane: {
            PaneGrid(review: review)
                .environment(\.bottomInset, bottomHeight)
                .overlay(alignment: .bottom) { bottom }
                .overlay { panel }
        } tools: {
            QuietButton("Go to file", systemImage: "magnifyingglass") { session.perform(.goToFile) }
            QuietButton("Check for new commits", systemImage: "arrow.clockwise") { session.perform(.lookAgain) }
            .disabled(desk.activity != .idle)
            QuietButton("Open another pull request", systemImage: "plus") { session.perform(.openPullRequest) }
        }
        // Wherever the keyboard is, even on a button beside the panel.
        .onKeyPress(.escape) {
            guard session.panel != nil else { return .ignored }
            session.panel = nil
            return .handled
        }
        .overlay { CarriedLabel() }
        .environment(session)
        .environment(session.reader)
        .environment(session.markup)
        .focusedSceneValue(\.readingSession, session)
        .navigationTitle(review.pullRequest.title)
        .onChange(of: files, initial: true) { session.reader.read(review.pullRequest, files: files) }
        .onChange(of: review.pullRequest.head) { session.reader.read(review.pullRequest, files: files) }
        .onChange(of: isSidebarShown) { if !isSidebarShown { session.reader.isInFileList = false } }
        .onChange(of: desk.removedComments.count) { before, now in if now > before { offerUndo() } }
        .onAppear { quitting.session = session }
        .onDisappear { undoManager?.removeAllActions(withTarget: desk) }
        .asksBeforeLosingAComment(in: session)
        .onChange(of: codeStyle.isSplit, initial: true) { session.reader.isSplitDiff = codeStyle.isSplit }
    }

    private func offerUndo() {
        undoManager?.registerUndo(withTarget: desk) { desk in MainActor.assumeIsolated { desk.putBackComment() } }
        undoManager?.setActionName("Delete Comment")
    }

    private var bottom: some View {
        VStack(spacing: 8) {
            ReviewNotices(review: review)
            ReviewBar(review: review)
        }
        .padding(12)
        // Out of the way of whatever is carried here.
        .opacity(session.reader.carried == nil ? 1 : 0)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { bottomHeight = $0 }
    }

    @ViewBuilder
    private var panel: some View {
        switch session.panel {
        case .search: SearchBar()
        case .files: CommandPalette(startsWith: .files, review: review)
        case .commands: CommandPalette(startsWith: .commands, review: review)
        case .keys: KeyList()
        case nil: EmptyView()
        }
    }
}
