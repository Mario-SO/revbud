import DesignSystem
import Foundation
import Testing

struct ProseTests {
    @Test func aPictureLeavesNothingBehind() {
        let prose = Prose("**<picture><img src=\"a.svg\" alt=\"\"></picture> Minor** · **Quick win**")
        guard case .paragraph(let words) = prose.blocks.first?.content else { return #expect(Bool(false)) }
        #expect(String(words.characters) == "Minor · Quick win")
    }

    @Test func readsTheBlocksPeopleWrite() {
        let prose = Prose("""
            ## Why
            One line
            and another, see https://example.com/a?b=1.

            - [x] done
            - [ ] not yet
              - deeper

            1. first

            > quoted

            ```swift
            let a = "<b>"
            ```
            ---
            | a | b |
            |---|---|
            | 1 | 2 |
            """)

        #expect(prose.blocks.map(\.content).map(describe) == [
            "2# Why", "One line\nand another, see https://example.com/a?b=1.", "0[x] done", "0[ ] not yet", "1• deeper", "01. first",
            "quoted", "code swift let a = \"<b>\"", "---", "a|b/1|2",
        ])
        #expect(prose.blocks.map(\.isQuoted).filter(\.self).count == 1)

        guard case .paragraph(let text) = prose.blocks[1].content else { Issue.record("No paragraph"); return }
        #expect(text.runs.compactMap(\.link).map(\.absoluteString) == ["https://example.com/a?b=1"])
    }

    @Test func foldsWhatWasFolded() {
        let prose = Prose("""
            Before
            <details>
            <summary>🧩 <b>Steps</b> (2)</summary>

            Inside <!-- not this -->

            <details><summary>More</summary>

            Deep
            </details>
            </details>
            After
            """)
        #expect(prose.blocks.map(\.content).map(describe) == ["Before", "[🧩 Steps (2): Inside, [More: Deep]]", "After"])
    }

    @Test func keepsTheWordsInHTML() {
        let prose = Prose(#"<h3>Hi</h3><p>A <a href="https://a.b/c">link</a>,<br>`<T>` and <picture><img src="x" alt="Minor"></picture></p>"#)
        #expect(prose.blocks.map(\.content).map(describe) == ["3# Hi", "A link,\n<T> and Minor"])
    }

    @Test func readsEntitiesInTheTitleOfAFold() {
        let prose = Prose("<details><summary>Pull or `replay` (reviewers &amp; agents)</summary>\n\nInside\n</details>")
        #expect(prose.blocks.map(\.content).map(describe) == ["[Pull or replay (reviewers & agents): Inside]"])
    }

    @Test func tellsAlertsFromQuotations() {
        let prose = Prose("""
            > [!WARNING]
            > Careful
            >
            > - with this

            Between

            > [!NOTE] is how it starts

            > [!tip]
            >
            > Later
            """)
        #expect(prose.blocks.map(\.content).map(describe) == ["Careful", "0• with this", "Between", "[!NOTE] is how it starts", "Later"])
        #expect(prose.blocks.map(\.quote?.alert) == [.warning, .warning, nil, nil, .tip])
        #expect(prose.blocks.map(\.isQuoted) == [true, true, false, true, true])
        #expect(prose.blocks[0].quote == prose.blocks[1].quote)
    }

    @Test func saysNothingAboutNothing() {
        #expect(Prose("").blocks.isEmpty)
        #expect(Prose("<!-- only a comment -->\n\n").blocks.isEmpty)
    }

    private func describe(_ content: Prose.Content) -> String {
        func plain(_ text: AttributedString) -> String { String(text.characters) }
        return switch content {
        case .paragraph(let text): plain(text)
        case .heading(let text, let level): "\(level)# \(plain(text))"
        case .item(let text, let marker, let depth):
            switch marker {
            case .dot: "\(depth)• \(plain(text))"
            case .number(let number): "\(depth)\(number). \(plain(text))"
            case .box(let isChecked): "\(depth)[\(isChecked ? "x" : " ")] \(plain(text))"
            case nil: "\(depth) \(plain(text))"
            }
        case .code(let code, let language): "code \(language ?? "-") \(code)"
        case .table(let rows): rows.map { $0.map(plain).joined(separator: "|") }.joined(separator: "/")
        case .rule: "---"
        case .section(let title, let prose): "[\(title): \(prose.blocks.map(\.content).map(describe).joined(separator: ", "))]"
        }
    }
}
