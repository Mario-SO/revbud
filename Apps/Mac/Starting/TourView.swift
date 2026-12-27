import Accounts
import Appearance
import DesignSystem
import Reviews
import SwiftUI

/// The first launch: a short tour in the main window. The code on the right is a real diff that
/// stays there from page to page, so whoever has finished has already reviewed something.
///
/// It moves more than the rest of the app, also when a key starts it. That rule is about keys that
/// are pressed hundreds of times a day, and this is seen once.
struct TourView: View {
    let finish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.palette) private var palette
    @Environment(Account.self) private var account
    @State private var page = TourPage.welcome
    /// The review that writes itself on the first page.
    @State private var demo = Practice()
    /// The one for the person.
    @State private var practice = Practice()

    private static let columnWidth: CGFloat = 392

    var body: some View {
        GeometryReader { window in
            let frame = codeFrame(in: window.size)

            ZStack(alignment: .topLeading) {
                switch page {
                case .welcome:
                    WelcomePage(start: goOn, skip: finish)
                        .frame(maxWidth: .infinity)
                        .transition(leaving)
                case .ready:
                    ReadyPage(goBack: goBack, finish: finish)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(leaving)
                default:
                    column
                        .frame(width: Self.columnWidth)
                        .transition(leaving)
                }

                // Over the words, which it passes on its way.
                code
                    .modifier(PaneFrame(frame: frame, size: frame.size, isFocused: false))
                    .accessibilityHidden(!page.isBesideCode)
            }
            .frame(width: window.size.width, height: window.size.height, alignment: .topLeading)
            .clipped()
        }
        .foregroundStyle(.palette(\.text))
        .animation(reducesMotion ? nil : .easeOut(duration: 0.25), value: palette)
        .animation(.easeOut(duration: 0.25), value: account.connection)
        .task { await practice.prepare() }
        .task { await demo.play(atOnce: reducesMotion) }
        .navigationTitle("Welcome to revbud")
    }

    // MARK: The code

    /// Below the words at first and beside them after that. At the end it has left.
    private func codeFrame(in window: CGSize) -> CGRect {
        let height = max(0, window.height - 2 * WindowLayout.margin)

        guard page.isBesideCode else {
            let width = min(max(0, window.width - 120), 840)
            return CGRect(
                x: (window.width - width) / 2,
                y: page == .welcome ? WelcomePage.height : window.height + 40,
                width: width, height: height
            )
        }
        return CGRect(
            x: Self.columnWidth, y: WindowLayout.margin,
            width: max(0, window.width - Self.columnWidth - WindowLayout.margin), height: height
        )
    }

    private var code: some View {
        ZStack {
            if page >= .connecting {
                // Once connected there is something better to look at than the form.
                if account.connection == nil { GitHubFormPicture().transition(.opacity) } else { WaitingPicture().transition(.opacity) }
            } else if page.isPractice {
                SampleReview(practice: practice, offersPrompt: page == .handingOver).transition(.opacity)
            } else {
                // Only to look at, so the keyboard stays with the page.
                SampleReview(practice: demo, offersPrompt: false)
                    .disabled(true)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
    }

    // MARK: The column beside it

    private var column: some View {
        VStack(spacing: 0) {
            HStack {
                TourProgress(page: page)
                Spacer()
                Button("Skip tour", action: finish).buttonStyle(WordButtonStyle()).focusable(false)
            }
            .font(.system(size: 12))
            .foregroundStyle(.palette(\.secondaryText))
            .padding(.leading, WindowLayout.windowControlsWidth)
            .padding(.trailing, 28)
            .frame(height: WindowLayout.topRowMiddle * 2)
            .arrives(0)

            ZStack {
                words
                    .id(page)
                    .transition(leaving)
            }
            .frame(maxHeight: .infinity)
        }
        .overlay(alignment: .bottom) { footer.arrives(4) }
    }

    @ViewBuilder
    private var words: some View {
        switch page {
        case .theme: ThemePage()
        case .connecting: ConnectingPage()
        default: LessonPage(page: page, practice: practice)
        }
    }

    private var footer: some View {
        TourFooter(page: page, practice: practice, goBack: goBack, goOn: goOn)
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
            .padding(.top, 14)
            // Words that scroll under the buttons fade out before them.
            .background {
                Rectangle().fill(.palette(\.surface)).mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3)], startPoint: .top, endPoint: .bottom)
                }
            }
    }

    // MARK: Going through it

    private func goOn() { if let next = page.next { go(to: next) } else { finish() } }

    private func goBack() { if let previous = page.previous { go(to: previous) } }

    private func go(to page: TourPage) {
        practice.prepare(for: page)
        withAnimation(reducesMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.55)) { self.page = page }
    }

    /// What leaves is gone before what comes is there. The parts of a page arrive by themselves.
    private var leaving: AnyTransition {
        .asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.12)))
    }
}

/// The sample with everything a review has around its code, as far as the tour needs it.
private struct SampleReview: View {
    let practice: Practice
    /// Whether the bar with the way out is there.
    let offersPrompt: Bool

    @Environment(\.codeStyle) private var codeStyle
    @State private var barHeight: CGFloat = 0

    var body: some View {
        if let review = practice.desk.review, let session = practice.session {
            DiffView(review: review, pane: session.reader.focusedPane)
                .environment(\.bottomInset, offersPrompt ? barHeight : 0)
                .overlay(alignment: .bottom) { if offersPrompt { bar(for: review) } }
                .overlay { if session.panel == .keys { KeyList() } }
                .environment(\.codeStyle, inOneColumn)
                .environment(practice.desk)
                .environment(session)
                .environment(session.reader)
                .environment(session.markup)
                .asksBeforeLosingAComment(in: session)
                .onChange(of: session.markup.selection) { practice.noticeMarks() }
                .onChange(of: session.markup.draft == nil) { practice.noticeMarks() }
                .onChange(of: review.comments) { practice.noticeComments() }
                .onChange(of: session.copied) { practice.noticeCopy() }
        }
    }

    private func bar(for review: Review) -> some View {
        ReviewBar(review: review)
            .padding(12)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { barHeight = $0 }
            .background {
                // The menus are about the person's own review, so here the shortcut needs a button.
                Button("Copy prompt") { practice.session?.perform(.copyPrompt) }
                    .keyboardShortcut(WindowCommand.copyPrompt.shortcut)
                    .opacity(0)
                    .accessibilityHidden(true)
            }
    }

    /// There is little room beside the column, whatever the person chose for their reviews.
    private var inOneColumn: CodeStyle {
        var style = codeStyle
        style.isSplit = false
        return style
    }
}

/// How far along the tour is.
private struct TourProgress: View {
    let page: TourPage

    var body: some View {
        let pages = TourPage.allCases.filter(\.isBesideCode)

        HStack(spacing: 5) {
            ForEach(pages, id: \.self) { step in
                Capsule()
                    .fill(.palette(\.text).opacity(step == page ? 0.9 : step < page ? 0.45 : 0.15))
                    .frame(width: step == page ? 20 : 6, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \((pages.firstIndex(of: page) ?? 0) + 1) of \(pages.count)")
    }
}

/// Back and on. Going on is always possible, and becomes the main action once the page is done.
private struct TourFooter: View {
    let page: TourPage
    let practice: Practice
    let goBack: () -> Void
    let goOn: () -> Void

    @Environment(Account.self) private var account

    var body: some View {
        HStack {
            Button("Back", action: goBack)
                .buttonStyle(.borderless)
                .keyboardShortcut("[")
                .help("Back (⌘[)")
            Spacer()
            next
        }
        .controlSize(.large)
        .focusable(false)
    }

    @ViewBuilder
    private var next: some View {
        if page == .connecting, account.connection == nil {
            // No key for this one: Return is for the token.
            Button("Not now", action: goOn).buttonStyle(.bordered).buttonBorderShape(.capsule)
        } else if isDone {
            button.buttonStyle(.mainAction).buttonBorderShape(.capsule)
        } else {
            button.buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
    }

    private var button: some View {
        Button(action: goOn) {
            HStack {
                Text("Continue")
                ShortcutHint("↩")
            }
        }
        // Return belongs to a comment while one is being written.
        .keyboardShortcut(practice.session?.isWriting == true && page.isPractice ? nil : .defaultAction)
    }

    private var isDone: Bool { practice.isDone(with: page) }
}
