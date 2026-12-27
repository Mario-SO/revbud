import DesignSystem
import Prompts
import SwiftUI

/// A few keys to try on the sample. Each step is ticked when it is done, not when it is read.
struct LessonPage: View {
    let page: TourPage
    let practice: Practice

    var body: some View {
        TourColumn(title, introduction) {
            VStack(spacing: 0) {
                ForEach(steps.indices, id: \.self) { index in
                    if index > 0 { Rectangle().fill(.palette(\.text).opacity(0.08)).frame(height: 1).padding(.leading, 42) }
                    LessonRow(step: steps[index], practice: practice)
                }
            }
            .background(.palette(\.raised), in: .rect(cornerRadius: 12, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.palette(\.text).opacity(0.08)) }
            .arrives(2)

            if page == .handingOver, practice.done.contains(.copying), let review = practice.desk.review, let prompt = FixPrompt(for: review) {
                CopiedPrompt(text: prompt.text)
            }

            Text(note)
                .font(.system(size: 13))
                .lineSpacing(3)
                .foregroundStyle(.palette(\.secondaryText))
                .fixedSize(horizontal: false, vertical: true)
                .arrives(3)
        }
    }
}

// MARK: - What each page says

private extension LessonPage {
    var title: LocalizedStringKey {
        switch page {
        case .moving: "Move around"
        case .marking: "Mark some lines"
        case .commenting: "Say what should change"
        default: "Hand it over"
        }
    }

    var introduction: LocalizedStringKey {
        switch page {
        case .moving: "This is a real diff, and it has the keyboard. Try these on it."
        case .marking: "The loop at the cursor never gives up, so a dead address keeps it busy forever. Mark its lines, whichever way you like."
        case .commenting: "Write it the way you would tell the author: “Give up after five tries”, for example."
        default: "Your comments become one prompt, together with the code they are about."
        }
    }

    var steps: [LessonStep] {
        switch page {
        case .moving: [
            LessonStep(.lines, "Line by line", keys: ["j", "k"]),
            LessonStep(.changes, "Change by change", keys: ["]c", "[c"]),
            LessonStep(.files, "File by file", keys: ["]f", "[f"]),
        ]
        case .marking: [
            LessonStep(.sweeping, "Hold Shift and move", keys: ["J", "K"]),
            LessonStep(.marking, "Or start, then move", keys: ["V", "j"]),
            LessonStep(.dragging, "Or drag across them", symbol: "cursorarrow.motionlines"),
        ]
        case .commenting: [
            LessonStep(.commenting, "Comment on what is marked", keys: ["c"]),
            LessonStep(.saving, "Write, then save it", keys: ["⌘↩"]),
        ]
        default: [LessonStep(.copying, "Copy the prompt", keys: [WindowCommand.copyPrompt.keys])]
        }
    }

    var note: LocalizedStringKey {
        switch page {
        case .moving: "**]c** is two keys, one after the other: first **]**, then **c**. The arrow keys and scrolling work too."
        case .marking: "**Esc** lets go of them."
        case .commenting: "With nothing marked, **c** is about the line you are on. **e** changes a comment, and **⇧C** is about the whole file."
        default: "To put your comments on GitHub instead, press **\(WindowCommand.postComments.keys)** in a review. They are posted at once, under the lines they are about."
        }
    }
}

struct LessonStep {
    let step: Practice.Step
    let title: LocalizedStringKey
    /// By their names in `KeyBinding`.
    var keys: [String] = []
    /// For what is done with the pointer.
    var symbol: String?

    init(_ step: Practice.Step, _ title: LocalizedStringKey, keys: [String] = [], symbol: String? = nil) {
        self.step = step
        self.title = title
        self.keys = keys
        self.symbol = symbol
    }
}

private struct LessonRow: View {
    let step: LessonStep
    let practice: Practice

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        let isDone = practice.done.contains(step.step)

        HStack(spacing: 10) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 17, weight: isDone ? .semibold : .light))
                .foregroundStyle(.palette(isDone ? \.text : \.secondaryText))
                .contentTransition(reducesMotion ? .opacity : .symbolEffect(.replace))
                .frame(width: 18)
            Text(step.title).font(.system(size: 14))
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                ForEach(step.keys, id: \.self) { LessonKeys(keys: $0, presses: practice.presses[$0] ?? 0, isDone: isDone && step.keys.count == 1) }
                if let symbol = step.symbol {
                    Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(.palette(\.secondaryText)).frame(height: 30)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 58)
        .animation(reducesMotion ? nil : .snappy(duration: 0.25), value: isDone)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? "Done" : "")
    }
}

/// Keys as they are on a keyboard, large enough to find. They go down with the real ones.
private struct LessonKeys: View {
    let keys: String
    let presses: Int
    /// Lights them even if nobody heard them, as those that a menu or a button takes.
    let isDone: Bool

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(KeyCaps.caps(in: written).enumerated()), id: \.offset) { cap(String($0.element)) }
        }
        .keyframeAnimator(initialValue: 0.0, trigger: presses) { [reducesMotion] content, depth in
            content.offset(y: reducesMotion ? 0 : depth)
        } keyframes: { _ in
            CubicKeyframe(2.5, duration: 0.06)
            SpringKeyframe(0, duration: 0.3, spring: .snappy)
        }
        .accessibilityElement()
        .accessibilityLabel(written)
    }

    /// Capitals are Shift and a letter, which not everyone reads out of `J`.
    private var written: String {
        guard let key = keys.first, keys.count == 1, key.isUppercase else { return keys }
        return "⇧\(key)"
    }

    private func cap(_ text: String) -> some View {
        let isLit = presses > 0 || isDone
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)

        return Text(text)
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(.palette(isLit ? \.surface : \.text))
            .padding(.horizontal, 7)
            .frame(minWidth: 30, minHeight: 28)
            .background(.palette(isLit ? \.text : \.background), in: shape)
            .overlay { shape.strokeBorder(.palette(\.text).opacity(0.18)) }
            // The side of the key, which makes it one.
            .background { shape.fill(.palette(\.text).opacity(isLit ? 0.55 : 0.22)).offset(y: 2.5) }
            .animation(.easeOut(duration: 0.12), value: isLit)
    }
}

/// The start of what is on the clipboard now, because a prompt nobody has seen is hard to trust.
private struct CopiedPrompt: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("On your clipboard, for Claude Code, Codex or whatever you use:")
                .font(.system(size: 13))
                .foregroundStyle(.palette(\.secondaryText))
                .fixedSize(horizontal: false, vertical: true)
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .lineSpacing(3)
                .frame(maxWidth: .infinity, maxHeight: 230, alignment: .topLeading)
                .padding(12)
                .mask { LinearGradient(stops: [.init(color: .black, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
                .background(.palette(\.background), in: .rect(cornerRadius: 10, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.palette(\.text).opacity(0.1)) }
        }
        .arrives(0)
    }
}
