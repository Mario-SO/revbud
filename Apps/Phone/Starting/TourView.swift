import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// The first launch. Whoever finishes it has reviewed something, and the last page opens their first
/// real pull request, so nothing is left between the tour and the app.
struct TourView: View {
    let finish: () -> Void

    @Environment(ReviewDesk.self) private var desk
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var page = TourPage.welcome

    var body: some View {
        ZStack {
            switch page {
            case .welcome: WelcomePage(goOn: goOn).transition(turning)
            case .practice: PracticePage(goOn: goOn).transition(turning)
            case .theme: ThemePage(goOn: goOn).transition(turning)
            case .start: StartPage(finish: finish).transition(turning)
            }
        }
        .foregroundStyle(.palette(\.text))
        .background { Rectangle().fill(.palette(\.surface)).ignoresSafeArea() }
        .sensoryFeedback(.selection, trigger: page)
        // The pull request is there, and so is the app.
        .onChange(of: desk.review?.id) { _, id in if id != nil { finish() } }
        .onAppear { if desk.review != nil { desk.close() } }
    }

    private func goOn() {
        guard let next = page.next else { return finish() }
        withAnimation(reducesMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.45)) { page = next }
    }

    /// It goes one way only, so what comes always comes from there. What leaves is gone sooner.
    private var turning: AnyTransition {
        reducesMotion ? .opacity : .asymmetric(
            insertion: .offset(x: 60).combined(with: .opacity),
            removal: .offset(x: -40).combined(with: .opacity).animation(.easeOut(duration: 0.18))
        )
    }
}

/// What every page of the tour has at its bottom.
struct TourButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(.mainAction)
            .buttonBorderShape(.capsule)
            .controlSize(.extraLarge)
    }
}
