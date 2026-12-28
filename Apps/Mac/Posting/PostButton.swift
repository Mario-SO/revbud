import Accounts
import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Posts the comments to GitHub. It is only GitHub's mark until the pointer or the keyboard is on
/// it, and then says what it will do. It says how that went in the same place.
///
/// It is the last thing in the bar. The mark stays where it is and the words come out to its
/// right, so nothing moves under the pointer.
struct PostButton: View {
    let review: Review
    @Binding var reveal: Reveal

    @Environment(ReviewDesk.self) private var desk
    @Environment(ReadingSession.self) private var session
    @Environment(Account.self) private var account
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isHovered = false
    @FocusState private var focus: Focus?

    private enum Focus { case button, menu }

    private static let markWidth: CGFloat = 30

    /// How far the words are out.
    struct Reveal: Equatable {
        var isOpen = false
        /// The room they take.
        var width: CGFloat = 0

        var growth: CGFloat { isOpen ? width : 0 }
    }

    var body: some View {
        let step = step

        // The words are cut off by the edge and never squeezed.
        Uncovered(width: Self.markWidth + reveal.growth) {
            HStack(spacing: 0) {
                Button { press(step) } label: { label(for: step) }
                    .buttonStyle(.pressed)
                    .focused($focus, equals: .button)
                    .accessibilityLabel(step.title(isOwn: isOwn))
                    .help(step == .posted ? "Open on GitHub" : "\(step.title(isOwn: isOwn)) (\(WindowCommand.postComments.keys))")
                menu
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { reveal.width = $0 - Self.markWidth }
        }
        .frame(height: 30)
        .background(.palette(\.text).opacity(reveal.isOpen ? 0.08 : 0))
        .clipShape(.capsule)
        // As tall as the bar, so that its edge isn't a place where the pointer is lost.
        .frame(height: 44)
        .contentShape(.rect)
        .contextMenu { choices }
        .onHover { isHovered in
            self.isHovered = isHovered
            open(animated: true)
        }
        .onChange(of: focus) { open(animated: false) }
        // It opens for a key too, which nothing may slow down. It closes by itself, much later.
        .onChange(of: hasNews, initial: true) { open(animated: !hasNews) }
        .onDisappear { reveal.isOpen = false }
    }

    // MARK: What it says

    private func label(for step: Step) -> some View {
        HStack(spacing: 5) {
            ZStack {
                switch step {
                case .posting: ProgressView().controlSize(.small)
                case .posted: Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold))
                case .post, .finish, .choose, .trouble:
                    // The same picture that stands for GitHub's files, in one colour.
                    Image(decorative: "file/github").renderingMode(.template).resizable().frame(width: 21, height: 21)
                }
            }
            .frame(width: Self.markWidth, height: 30)

            ZStack(alignment: .leading) {
                // Everything it says from the click on takes up room, so its width stays.
                ForEach(step.titlesToCome(after: session.sent?.count), id: \.self) { Text($0).hidden() }
                Text(step.title(isOwn: isOwn))
            }
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .modifier(Fading(isShown: reveal.isOpen, reducesMotion: reducesMotion))
            .padding(.trailing, 4)
        }
        .foregroundStyle(.palette(\.text))
        .contentShape(.rect)
    }

    private var menu: some View {
        Menu { choices } label: { Label("Approve or request changes", systemImage: "chevron.down") }
            .menuStyle(.quiet)
            .focused($focus, equals: .menu)
            .help("Approve or request changes")
            .padding(.trailing, 4)
            .modifier(Fading(isShown: reveal.isOpen, reducesMotion: reducesMotion))
            .allowsHitTesting(reveal.isOpen)
            .disabled(session.isPosting)
    }

    /// What takes more than a click.
    @ViewBuilder
    private var choices: some View {
        if !isOwn {
            Button("Approve…") { session.finishReview(as: .approve) }
            Button("Request Changes…") { session.finishReview(as: .requestChanges) }
        }
        Button("Comment on All of It…") { session.finishReview(as: .comment) }
    }

    // MARK: What it does

    private var step: Step {
        if session.isPosting { return .posting }
        if session.sent?.page != nil { return .posted }
        if desk.postingProblem != nil { return .trouble }
        if session.hasUnfinishedWords { return .finish }
        let count = review.unpostedComments.count
        return count > 0 ? .post(count) : .choose
    }

    private func press(_ step: Step) {
        if step == .posted, let page = session.sent?.page { openURL(page) } else { session.perform(.postComments) }
    }

    /// GitHub lets nobody approve their own.
    private var isOwn: Bool { account.connection?.name.lowercased() == review.pullRequest.author.lowercased() }

    // MARK: Opening

    private var hasNews: Bool { [.posting, .posted, .trouble].contains(step) }

    /// The words have a long way to come out, so they start gently and take 280 ms, or it looks
    /// like a jump. They leave sooner than they came: nobody is reading them any more. Springs,
    /// because they turn round at the speed they have.
    private static let opening = Animation.smooth(duration: 0.35)
    private static let closing = Animation.smooth(duration: 0.25)

    /// Turns round from where it is when the pointer leaves halfway.
    private func open(animated: Bool) {
        let isOpen = isHovered || focus != nil || hasNews
        guard reveal.isOpen != isOpen else { return }
        var transaction = Transaction(animation: reducesMotion ? nil : isOpen ? Self.opening : Self.closing)
        if !animated {
            transaction.animation = nil
            transaction.disablesAnimations = true
        }
        withTransaction(transaction) { reveal.isOpen = isOpen }
    }
}

extension PostButton {
    private enum Step: Hashable {
        case post(Int)
        /// Words were written in the panel and not posted.
        case finish
        /// There is no comment to post, so only a verdict is left.
        case choose
        case posting, posted, trouble

        func title(isOwn: Bool) -> String {
            switch self {
            case .post(1): "Post comment to GitHub"
            case .post(let count): "Post \(count) comments to GitHub"
            case .finish: "Finish review on GitHub…"
            case .choose: isOwn ? "Comment on GitHub…" : "Approve or request changes…"
            case .posting: "Posting…"
            case .posted: "Posted. Open on GitHub"
            case .trouble: "See what went wrong…"
            }
        }

        /// - Parameter count: How many comments are on their way, or just were.
        func titlesToCome(after count: Int?) -> [String] {
            let steps: [Step] = switch self {
            case .post: [.posting, .posted]
            case .posting, .posted: [.posting, .posted] + (count.map { $0 > 0 ? [.post($0)] : [] } ?? [])
            case .finish, .choose, .trouble: []
            }
            return steps.map { $0.title(isOwn: false) }
        }
    }
}

/// As much of something as there is room for, from its left end on. It is a layout and not a frame
/// because the bar has to know how wide it is on the way, and a frame only tells where it is going.
private struct Uncovered: Layout {
    var width: CGFloat

    var animatableData: CGFloat {
        get { width }
        set { width = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: width, height: subviews.first?.sizeThatFits(.unspecified).height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
    }
}

/// Comes in with the edge that uncovers it. Without movement, it still fades.
private struct Fading: ViewModifier {
    let isShown: Bool
    let reducesMotion: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .transaction(value: isShown) { transaction in
                if reducesMotion, !transaction.disablesAnimations { transaction.animation = .easeOut(duration: 0.12) }
            }
    }
}
