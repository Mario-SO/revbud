import Accounts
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
    @AppStorage(ReadingPreference.hidesWhitespaceKey) private var hidesWhitespace = false
    @AppStorage(ReadingPreference.showsWholeFiles) private var showsWholeFiles = false
    @AppStorage(ReadingPreference.usesTabs) private var usesTabs = false
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @AppStorage(ReadingPreference.isConversationShown) private var isConversationShown = false
    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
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

        SidebarLayout(isInUse: session.reader.isInFileList || session.reader.carried != nil) {
            FileSidebar(review: review)
        } pane: {
            WithConversation(review: review) {
                PaneGrid(review: review)
                    .environment(\.bottomInset, bottomHeight)
                    .overlay(alignment: .bottom) { bottom.staysAmidPanes() }
            }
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
        .onChange(of: files, initial: true) { read(files) }
        .onChange(of: review.pullRequest.head) { read(files) }
        .onChange(of: review.comments) { session.reader.keep(review.quotedLines) }
        .onChange(of: hidesWhitespace, initial: true) { session.reader.ignoresWhitespace = hidesWhitespace }
        .onChange(of: showsDiscussions, initial: true) { session.showsDiscussions = showsDiscussions }
        .onChange(of: showsWholeFiles, initial: true) { session.reader.showsWholeFiles = showsWholeFiles }
        // After the files are known, so that the first tab is the first of them.
        .onChange(of: usesTabs, initial: true) { session.reader.useTabs(usesTabs) }
        .task(id: needsConversation) {
            guard needsConversation else { return }
            // A review from before revbud kept the description has to be read again for it.
            if review.pullRequest.state == nil { await desk.lookAgain() }
            await desk.readConversation()
        }
        .onChange(of: isSidebarShown) { if !isSidebarShown { session.reader.isInFileList = false } }
        .onChange(of: desk.removedComments.count) { before, now in if now > before { offerUndo() } }
        .onAppear { quitting.session = session }
        .onDisappear { undoManager?.removeAllActions(withTarget: desk) }
        .asksBeforeLosingAComment(in: session)
        .onChange(of: codeStyle.isSplit, initial: true) { session.reader.isSplitDiff = codeStyle.isSplit }
    }

    private func read(_ files: [ChangedFile]) {
        session.reader.read(review.pullRequest, files: files, quoted: review.quotedLines)
    }

    /// Without an account GitHub answers few requests an hour, and this takes several. Then it is
    /// only read when someone asks for it, and not because the panel was left open.
    private var needsConversation: Bool {
        guard desk.conversation == nil else { return false }
        return account.connection == nil ? session.wantsConversation : isConversationShown || showsDiscussions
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
        case .posting: PostingPanel(review: review)
        case .editor(let question): EditorPanel(question: question)
        case nil: EmptyView()
        }
    }
}

private extension Review {
    /// The lines its comments are about, by path.
    var quotedLines: [String: [DiffLine]] {
        Dictionary(comments.compactMap(\.passage).map { ($0.path, $0.lines) }, uniquingKeysWith: +)
    }
}
