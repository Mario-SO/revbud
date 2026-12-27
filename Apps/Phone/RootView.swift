import PullRequests
import Reviews
import SwiftUI

/// Opening → files → one file. The path is the whole navigation state.
struct RootView: View {
    @Environment(ReviewDesk.self) private var desk
    @State private var path: [Screen] = []

    var body: some View {
        NavigationStack(path: $path) {
            OpeningScreen()
                .navigationDestination(for: Screen.self) { screen in
                    if let review = desk.review {
                        switch screen {
                        case .review: ReviewScreen(review: review)
                        case .file(let path): FileScreen(review: review, path: path)
                        }
                    }
                }
        }
        .task { await desk.resume() }
        .onChange(of: desk.review?.id) { _, id in path = id == nil ? [] : [.review] }
        .onChange(of: path) { _, path in if path.isEmpty { desk.close() } }
    }
}

enum Screen: Hashable {
    case review
    case file(String)
}
