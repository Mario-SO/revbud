import Reading
import Testing

struct KeySequenceTests {
    @Test(arguments: [
        ("j", ReadingCommand.move(.lines(1))),
        ("12k", .move(.lines(-12))),
        ("10j", .move(.lines(10))),
        ("gg", .move(.toTop)),
        ("40G", .move(.toLine(40))),
        ("2]c", .move(.changes(2))),
        ("J", .markLines(1)),
        ("3K", .markLines(-3)),
        ("]f", .move(.files(1))),
        ("zM", .foldAll),
        ("m", .toggleViewed),
        ("gt", .turnTab(1)),
        ("3gt", .goToTab(3)),
        ("2gT", .turnTab(-2)),
    ])
    func reads(_ keys: String, as command: ReadingCommand) {
        var sequence = KeySequence()
        let readings = keys.map { sequence.add(Keystroke($0)) }

        #expect(readings.dropLast().allSatisfy { $0 == .unfinished })
        #expect(readings.last == .command(command))
        #expect(sequence.isEmpty)
    }

    @Test func readsControlApartFromTheKeyAlone() {
        var sequence = KeySequence()
        #expect(sequence.add(Keystroke("w", isControl: true)) == .unfinished)
        #expect(sequence.text == "⌃w")
        #expect(sequence.add(Keystroke("v")) == .command(.split(.right)))
    }

    @Test func startsAgainAfterKeysThatDoNothing() {
        var sequence = KeySequence()
        _ = sequence.add(Keystroke("g"))
        #expect(sequence.add(Keystroke("x")) == .nothing)
        #expect(sequence.add(Keystroke("j")) == .command(.move(.lines(1))))
    }

    @Test func aZeroAloneIsNotACount() {
        var sequence = KeySequence()
        #expect(sequence.add(Keystroke("0")) == .nothing)
    }

    @Test func noKeysHideOthers() {
        for binding in KeyBinding.all {
            let longer = KeyBinding.all.filter { $0.keys != binding.keys && $0.keys.hasPrefix(binding.keys) }
            #expect(longer.isEmpty, "\(binding.keys) hides \(longer.map(\.keys))")
        }
    }
}
