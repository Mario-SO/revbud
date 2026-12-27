import DesignSystem
import SwiftUI

extension View {
    /// Makes a group of options work like radio buttons: one stop for the Tab key, and arrows
    /// that move the choice. Where nothing is chosen yet, arrows only point, and Space or Return
    /// chooses.
    func choosing<Option: Hashable>(
        _ chosen: Option?, from options: [Option], columns: Int, choose: @escaping (Option) -> Void
    ) -> some View {
        modifier(Choosing(chosen: chosen, options: options, columns: columns, choose: choose))
    }

    /// The ring around the chosen option, and a wider, softer one while the keyboard is on it.
    func choiceRing(_ option: some Hashable, isChosen: Bool, in shape: some InsettableShape) -> some View {
        modifier(ChoiceRing(option: option, isChosen: isChosen, shape: shape))
    }
}

private struct Choosing<Option: Hashable>: ViewModifier {
    let chosen: Option?
    let options: [Option]
    let columns: Int
    let choose: (Option) -> Void

    @FocusState private var isFocused: Bool
    @State private var usesKeyboard = false
    @State private var pointed: Option?

    /// What the arrows start from.
    private var current: Option? { chosen ?? pointed ?? options.first }

    func body(content: Content) -> some View {
        content
            .environment(\.optionWithKeyboard, isFocused && usesKeyboard ? current as AnyHashable? : nil)
            .simultaneousGesture(TapGesture().onEnded { click() })
            .accessibilityElement(children: .contain)
            .focusable()
            .focusEffectDisabled()
            .focused($isFocused)
            .onChange(of: isFocused) { usesKeyboard = isFocused && NSApp.currentEvent?.type == .keyDown }
            .onMoveCommand(perform: move)
            .onKeyPress(keys: [.space, .return]) { _ in
                guard chosen == nil, let current else { return .ignored }
                choose(current)
                return .handled
            }
    }

    /// After a click the arrows carry on from there, but the ring for the keyboard waits.
    private func click() {
        isFocused = true
        usesKeyboard = false
    }

    private func move(_ direction: MoveCommandDirection) {
        usesKeyboard = true
        guard let current, let index = options.firstIndex(of: current) else { return }

        let next = switch direction {
        case .left: index - 1
        case .right: index + 1
        case .up: index - columns
        case .down: index + columns
        @unknown default: index
        }
        guard options.indices.contains(next), next != index else { return }
        if chosen == nil { pointed = options[next] } else { choose(options[next]) }
    }
}

private struct ChoiceRing<Option: Hashable, Outline: InsettableShape>: ViewModifier {
    let option: Option
    let isChosen: Bool
    let shape: Outline

    @Environment(\.optionWithKeyboard) private var optionWithKeyboard

    func body(content: Content) -> some View {
        content.background {
            if isChosen { shape.inset(by: -4).strokeBorder(.palette(\.text), lineWidth: 2) }
            if optionWithKeyboard == AnyHashable(option) {
                shape.inset(by: -7).strokeBorder(.palette(\.text).opacity(0.3), lineWidth: 3)
            }
        }
    }
}

private extension EnvironmentValues {
    /// The option the keyboard is on, in the group that has it.
    @Entry var optionWithKeyboard: AnyHashable?
}
