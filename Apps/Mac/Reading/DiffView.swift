import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Every file in one continuous scroll. Drag across lines to mark them, then press C.
struct DiffView: View {
    let review: Review
    @Binding var target: DiffTarget?
    /// The file at the top, for the sidebar to point at.
    @Binding var path: String?

    @Environment(Markup.self) private var markup
    @State private var lines = LineMap()
    @State private var isJumping = false
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                    ForEach(review.pullRequest.files) { file in
                        FileSection(review: review, file: file, lines: lines)
                    }
                }
                .tracksLines()
                .gesture(marking)
                // Reviews are read beside the agent, so the click that brings the window forward counts.
                .allowsWindowActivationEvents(true)
                .padding(.bottom, 90)
                .slimScrollBar()
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + WindowLayout.headerHeight } action: { _, top in
                guard !isJumping else { return }
                // When the pane changes width, lines wrap anew and say where they went after this.
                Task {
                    guard !isJumping else { return }
                    path = lines.place(under: top)?.path ?? path
                }
            }
            .onScrollPhaseChange { _, phase in isJumping = phase == .animating }
            .onChange(of: target) { _, target in
                guard let target else { return }
                isJumping = true
                path = target.path
                withAnimation(.snappy(duration: 0.2)) {
                    scroll.scrollTo(target, anchor: target.row == nil ? .top : .center)
                }
                self.target = nil
            }
        }
        .background(.palette(\.background))
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress("c") { comment() }
        .onKeyPress(.escape) { markup.clear(); return .handled }
        .onKeyPress("j") { showFile(after: 1) }
        .onKeyPress("k") { showFile(after: -1) }
        .onAppear { isFocused = true }
        .onChange(of: markup.draft == nil) { _, isDone in if isDone { isFocused = true } }
    }

    /// A click marks one line; dragging, or clicking again with Shift, marks up to there.
    private var marking: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(LineMap.space))
            .onChanged { drag in
                guard markup.draft == nil else { return }
                isFocused = true

                let isExtending = NSEvent.modifierFlags.contains(.shift)
                guard let start = lines.place(at: drag.startLocation.y) else { return }

                if !isExtending { markup.mark(start.position, in: start.path, extending: false) }
                if let end = lines.place(at: drag.location.y, in: start.path) {
                    markup.mark(end.position, in: start.path, extending: true)
                }
            }
    }

    private func comment() -> KeyPress.Result {
        guard markup.selection != nil else { return .ignored }
        markup.beginComment(in: review)
        return .handled
    }

    private func showFile(after offset: Int) -> KeyPress.Result {
        let files = review.pullRequest.files
        let current = files.firstIndex { $0.path == path } ?? 0
        guard files.indices.contains(current + offset) else { return .ignored }

        target = DiffTarget(path: files[current + offset].path)
        return .handled
    }
}
