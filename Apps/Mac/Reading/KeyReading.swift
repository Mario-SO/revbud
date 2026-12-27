import Reading
import SwiftUI

extension View {
    /// Turns keys into commands while this view has the keyboard.
    ///
    /// - Parameter isReading: `false` while someone types in a field inside this view, whose
    ///   letters come through here before they reach the field. Only Escape is read then.
    func readsKeys(when isReading: Bool = true, _ perform: @escaping (ReadingCommand) -> Void) -> some View {
        modifier(KeyReading(isReading: isReading, perform: perform))
    }
}

private struct KeyReading: ViewModifier {
    let isReading: Bool
    let perform: (ReadingCommand) -> Void

    @State private var keys = KeySequence()

    func body(content: Content) -> some View {
        content
            .onKeyPress(phases: [.down, .repeat]) { read($0) }
            .overlay(alignment: .bottomTrailing) {
                if !keys.isEmpty { UnfinishedKeys(text: keys.text) }
            }
            // Forgets half a command nobody finished, so it can't surprise anyone later.
            .task(id: keys) {
                guard !keys.isEmpty, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
                keys = KeySequence()
            }
    }

    private func read(_ press: KeyPress) -> KeyPress.Result {
        guard !press.modifiers.contains(.command) else { return .ignored }

        if press.key == .escape {
            if keys.isEmpty { perform(.cancel) } else { keys = KeySequence() }
            return .handled
        }
        guard isReading, let stroke = Keystroke(press) else { return .ignored }

        switch keys.add(stroke) {
        case .command(let command):
            perform(command)
            return .handled
        case .unfinished:
            return .handled
        case .nothing:
            return .ignored
        }
    }
}

private extension Keystroke {
    /// Keyboards put `[` and `/` in different places, so what counts is the character that comes
    /// out. The arrows and their neighbours do what the letters do.
    init?(_ press: KeyPress) {
        let isControl = press.modifiers.contains(.control)

        switch press.key {
        case .downArrow: self.init(press.modifiers.contains(.shift) ? "J" : "j")
        case .upArrow: self.init(press.modifiers.contains(.shift) ? "K" : "k")
        case .leftArrow: self.init("h")
        case .rightArrow: self.init("l")
        case .pageDown: self.init("d", isControl: true)
        case .pageUp: self.init("u", isControl: true)
        case .end: self.init("G")
        default:
            guard let character = isControl ? press.key.character : press.characters.first else { return nil }
            self.init(character, isControl: isControl)
        }
    }
}

/// What was typed of a command that needs more keys, where Vim shows it.
private struct UnfinishedKeys: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(.palette(\.text))
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(.palette(\.raised), in: .rect(cornerRadius: 7))
            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(.palette(\.text).opacity(0.12)) }
            .padding(12)
            .accessibilityHidden(true)
    }
}
