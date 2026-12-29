import Accounts
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// A pull request to read: the code has the whole screen, and one bar floats on it.
struct ReadingScreen: View {
    let review: Review
    let leave: () -> Void
    /// Set in the tour, where nothing comes from GitHub.
    var practice: Practice?
    /// Room at the top for something that lies over the code.
    var topRoom: CGFloat = 0

    @Environment(ReviewDesk.self) private var desk
    @Environment(Account.self) private var account
    @Environment(\.dictation) private var dictation
    @AppStorage(ReadingPreference.hidesWhitespace) private var hidesWhitespace = false
    @AppStorage(ReadingPreference.showsDiscussions) private var showsDiscussions = true
    @FileFilterPreference private var filter
    /// What was viewed when the review was opened, or when viewed files were to be hidden.
    @State private var viewedBefore: Set<String> = []
    @State private var session: ReadingSession?
    @State private var sheets = ReadingSheets()
    @State private var covered: CGFloat = 100
    @State private var keyboard: CGFloat = 0

    var body: some View {
        GeometryReader { room in
            let top = room.safeAreaInsets.top + topRoom
            let screen = CGSize(
                width: room.size.width, height: room.size.height + room.safeAreaInsets.top + room.safeAreaInsets.bottom
            )
            ZStack(alignment: .top) {
                Rectangle().fill(.palette(\.background)).ignoresSafeArea()
                if let session {
                    DiffView(
                        session: session, review: review, discussions: discussions,
                        covered: covered + (session.moment == .writing ? keyboard : 0), top: top + 2
                    )
                    .ignoresSafeArea()
                    if session.reader.files.isEmpty, !review.pullRequest.files.isEmpty { nothingLeft }
                    veil(room.safeAreaInsets.top)
                    ReadingNotices(session: session, review: review)
                        .padding(.horizontal, 14)
                        .padding(.top, 6)
                }
            }
            .overlay {
                if let session {
                    ReadingBar(session: session, review: review, screen: screen, top: top, covered: $covered, leave: leave)
                        .environment(sheets)
                        .ignoresSafeArea(.container)
                }
            }
        }
        .ignoresSafeArea(.keyboard, edges: session?.moment == .writing ? [] : .bottom)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .onAppear(perform: begin)
        .onChange(of: review.id) { session = nil; begin() }
        .onChange(of: What(pullRequest: review.pullRequest.head, comments: review.comments, filter: filter, showsAll: $filter.isShowingAll(of: review))) { read() }
        .onChange(of: $filter.hidesViewedFiles) {
            viewedBefore = review.viewed
            read()
        }
        .onChange(of: showsDiscussions) { session?.showsDiscussions = showsDiscussions }
        .onChange(of: hidesWhitespace) { session?.reader.ignoresWhitespace = hidesWhitespace }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect, frame.height > 0 else { return }
            keyboard = frame.height
        }
        // It takes about six of the sixty requests an hour that GitHub allows without an account.
        .task(id: account.connection) { if practice == nil, account.connection != nil, desk.conversation == nil { await desk.readConversation() } }
        .sheet(item: $sheets.open) { sheet in
            switch sheet {
            case .about: AboutSheet(review: review)
            case .posting: if let session { PostingSheet(session: session, review: review) }
            case .settings: SettingsScreen()
            }
        }
    }

    private struct What: Equatable {
        let pullRequest: Branch
        let comments: [Comment]
        let filter: FileFilter
        let showsAll: Bool
    }

    private var discussions: [Discussion] { showsDiscussions ? desk.conversation?.discussions ?? [] : [] }

    private func begin() {
        guard session == nil else { return }
        viewedBefore = review.viewed
        let new = ReadingSession(review, on: desk, files: $filter.files(in: review, viewedBefore: review.viewed), hearingWith: dictation)
        new.reader.ignoresWhitespace = hidesWhitespace
        new.showsDiscussions = showsDiscussions
        practice?.follow(new)
        session = new
        read()
    }

    private func read() {
        let quoted = Dictionary(grouping: review.comments.compactMap(\.passage), by: \.path).mapValues { $0.flatMap(\.lines) }
        session?.reader.read(review.pullRequest, files: $filter.files(in: review, viewedBefore: viewedBefore), quoted: quoted)
    }

    /// Someone hid every file there is, or viewed them all.
    private var nothingLeft: some View {
        VStack(spacing: 14) {
            Text("Every file is hidden").font(.headline).foregroundStyle(.palette(\.text))
            Button("Show them for now") { $filter.showAll(true, of: review) }.buttonStyle(.quiet)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Code goes out of sight before it is under the clock.
    private func veil(_ height: CGFloat) -> some View {
        Rectangle()
            .fill(.palette(\.background))
            .mask { LinearGradient(stops: [.init(color: .black, location: 0.62), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            .frame(height: height + 8)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}
