import DesignSystem
import PullRequests
import Reviews
import SwiftUI

/// Every comment that shows in the diff with how it starts and where it is, in reading order. Clicking one goes there.
struct CommentList: View {
    /// With their places among all comments.
    let comments: [(offset: Int, element: Comment)]
    let current: Comment.ID?
    let show: (Comment) -> Void

    @Environment(ReviewDesk.self) private var desk
    @Environment(Markup.self) private var markup
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool
    @State private var selected: Comment.ID?
    /// Where the pointer was last. Rows that slide under a still pointer must not be selected.
    @State private var pointer: CGPoint?

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(comments, id: \.element.id) { index, comment in
                        row(comment, number: markup.number(counting: index + 1))
                    }
                }
                .padding(6)
                .slimScrollBar()
            }
            .focusable()
            .focusEffectDisabled()
            .focused($isFocused)
            .onKeyPress(phases: [.down, .repeat]) { press in
                guard let step = step(for: press) else { return act(on: press) }
                select(by: step)
                scroll.scrollTo(selected)
                // A row that wasn't there yet is only found the second time.
                Task { scroll.scrollTo(selected) }
                return .handled
            }
            .onAppear {
                selected = current ?? comments.first?.element.id
                // The popover's window has to be there before it can take the keyboard.
                Task {
                    isFocused = true
                    scroll.scrollTo(selected, anchor: .center)
                }
            }
        }
        .frame(width: 360)
        .frame(maxHeight: 400)
        .fixedSize(horizontal: false, vertical: true)
        .presentationBackground(.palette(\.raised))
        .accessibilityLabel("All comments")
    }

    private func row(_ comment: Comment, number: Int) -> some View {
        CommentRow(comment: comment, number: number, isSelected: comment.id == selected) {
            show(comment)
        } delete: {
            delete(comment)
        }
        .onContinuousHover(coordinateSpace: .global) { phase in
            guard case .active(let location) = phase else { return }
            if let pointer, pointer != location { selected = comment.id }
            pointer = location
        }
        .id(comment.id)
    }

    // MARK: Keyboard

    /// The arrows, and the letters Vim uses for them.
    private func step(for press: KeyPress) -> Int? {
        switch press.key {
        case .downArrow, "j": 1
        case .upArrow, "k": -1
        default: nil
        }
    }

    private func act(on press: KeyPress) -> KeyPress.Result {
        switch press.key {
        case .return: if let comment = comments.first(where: { $0.element.id == selected })?.element { show(comment) }
        case .escape: dismiss()
        default: return .ignored
        }
        return .handled
    }

    private func select(by step: Int) {
        let comments = comments.map(\.element)
        let index = comments.firstIndex { $0.id == selected } ?? 0
        if !comments.isEmpty { selected = comments[min(max(index + step, 0), comments.count - 1)].id }
    }

    /// The next comment takes its place, so several can go one after the other.
    private func delete(_ comment: Comment) {
        if let index = comments.firstIndex(where: { $0.element.id == comment.id }) {
            let left = comments.filter { $0.element.id != comment.id }
            selected = left.isEmpty ? nil : left[min(index, left.count - 1)].element.id
        }
        desk.remove(comment.id)
    }
}

private struct CommentRow: View {
    let comment: Comment
    let number: Int
    let isSelected: Bool
    let show: () -> Void
    let delete: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: show) {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                // As wide as three digits, so every text starts at the same place.
                CommentNumber(number).frame(width: 30, alignment: .trailing)
                VStack(alignment: .leading, spacing: 3) {
                    Text(comment.excerpt)
                        .font(.system(size: 13))
                        .foregroundStyle(.palette(\.text))
                        .lineLimit(2)
                    place
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 4)
            // For the button that comes with the pointer.
            .padding(.trailing, 34)
            .padding(.vertical, 8)
            .background(.palette(\.text).opacity(isSelected ? 0.09 : 0), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .overlay(alignment: .trailing) {
            QuietButton("Delete comment", systemImage: "trash", action: delete)
                .focusable(false)
                .opacity(isHovered ? 1 : 0)
                .padding(.trailing, 4)
        }
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: "Delete comment", delete)
    }

    private var place: some View {
        HStack(spacing: 5) {
            if let path = comment.subject.path {
                Text(path.split(separator: "/").last.map(String.init) ?? path).truncationMode(.middle)
            }
            Text(comment.subject.label).fixedSize()
        }
        .font(.system(size: 11.5).monospacedDigit())
        .foregroundStyle(.palette(\.secondaryText))
        .lineLimit(1)
        .help(comment.subject.path ?? "")
    }
}
