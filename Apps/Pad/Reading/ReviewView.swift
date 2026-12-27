import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Three columns: files, the code, and the margin where comments are written.
struct ReviewView: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @State private var markup = Markup()
    @State private var path: String?
    @State private var isMarginOpen = true
    @State private var sidebar = NavigationSplitViewVisibility.detailOnly
    @State private var isNarrow = true

    var body: some View {
        NavigationSplitView(columnVisibility: $sidebar) {
            FileSidebar(review: review, path: $path)
        } detail: {
            detail
                .inspector(isPresented: $isMarginOpen) {
                    CommentMargin(review: review, path: $path)
                        .inspectorColumnWidth(min: 280, ideal: 320, max: 420)
                }
        }
        .environment(markup)
        // Code comes first: with the margin open, a narrow window has no room for the files too.
        .onGeometryChange(for: Bool.self) { $0.size.width < 1000 } action: { isNarrow = $0 }
        .onChange(of: isNarrow, initial: true) { sidebar = isNarrow ? .detailOnly : .all }
        .onAppear { path = path ?? review.pullRequest.files.first?.path }
        .onChange(of: path) { if isNarrow { sidebar = .detailOnly } }
        .onChange(of: markup.draft) { _, draft in if draft != nil { isMarginOpen = true } }
    }

    @ViewBuilder
    private var detail: some View {
        if let file = path.flatMap(review.pullRequest.file(at:)) {
            FileView(review: review, file: file)
                .id(file.path)
                .navigationTitle(file.name)
                .navigationSubtitle(file.folder ?? review.id.description)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { tools }
        } else {
            ContentUnavailableView("Choose a file", systemImage: "doc.text")
        }
    }

    @ToolbarContentBuilder
    private var tools: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button("Comment", systemImage: "square.and.pencil") { markup.beginComment(in: review) }
                .keyboardShortcut("k")
                .disabled(markup.selection == nil)
            Button("Check for new commits", systemImage: "arrow.clockwise") { Task { await desk.lookAgain() } }
                .keyboardShortcut("r")
                .disabled(desk.activity != .idle)
            Button("Comments", systemImage: "sidebar.trailing") { isMarginOpen.toggle() }
        }
    }
}
