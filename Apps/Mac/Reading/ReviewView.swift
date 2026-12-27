import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The main window: files on its surface, code in a pane, and one glass bar over the code.
struct ReviewView: View {
    let review: Review

    @Environment(ReviewDesk.self) private var desk
    @State private var markup = Markup()
    @State private var target: DiffTarget?
    @State private var path: String?

    var body: some View {
        SidebarLayout {
            FileSidebar(review: review, path: path) { target = DiffTarget(path: $0.path) }
        } pane: {
            DiffView(review: review, target: $target, path: $path)
                .safeAreaInset(edge: .top, spacing: 0) { ReviewNotices(review: review) }
                .overlay(alignment: .bottom) {
                    ReviewBar(review: review, target: $target).padding(.bottom, 12)
                }
        } tools: {
            QuietButton("Check for new commits", systemImage: "arrow.clockwise") {
                Task { await desk.lookAgain() }
            }
            .disabled(desk.activity != .idle)
            QuietButton("Open another pull request", systemImage: "plus") { desk.close() }
        }
        .environment(markup)
        .navigationTitle(review.pullRequest.title)
    }
}
