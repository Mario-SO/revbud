import Foundation
import SwiftUI

/// What people write on GitHub, cut into blocks that an app can lay out.
///
/// Foundation reads the Markdown. What is left to do here is GitHub's own: folded sections, the
/// HTML that bots mix in, line breaks that count, and addresses that are links by themselves.
public struct Prose: Hashable, Sendable {
    public struct Block: Hashable, Sendable {
        public let content: Content
        /// Blocks with the same one belong to one quotation.
        public let quote: Quote?

        public var isQuoted: Bool { quote != nil }
    }

    public struct Quote: Hashable, Sendable {
        let id: Int
        /// Set when it is there to be noticed, and quotes nobody.
        public let alert: Alert?
    }

    /// What GitHub makes of a quotation that starts with `[!NOTE]`.
    public enum Alert: String, Hashable, Sendable, CaseIterable {
        case note, tip, important, warning, caution
    }

    public indirect enum Content: Hashable, Sendable {
        case paragraph(AttributedString)
        case heading(AttributedString, level: Int)
        /// The marker is nil where an item goes on after its first paragraph.
        case item(AttributedString, marker: Marker?, depth: Int)
        case code(String, language: String?)
        /// The first row is the heading.
        case table([[AttributedString]])
        case rule
        /// A section that is folded until someone opens it.
        case section(title: String, Prose)
    }

    public enum Marker: Hashable, Sendable {
        case dot, number(Int), box(isChecked: Bool)
    }

    public let blocks: [Block]

    public init(_ markdown: String) {
        self.init(pieces: Piece.pieces(of: markdown))
    }

    private init(pieces: [Piece]) {
        blocks = pieces.flatMap { piece -> [Block] in
            switch piece {
            case .text(let text): Self.blocks(in: text)
            case .section(let title, let pieces):
                [Block(content: .section(title: title, Prose(pieces: pieces)), quote: nil)]
            }
        }
    }
}

// MARK: - Folded sections

/// A stretch of Markdown, or a `<details>` with more in it.
private enum Piece {
    case text(String)
    case section(title: String, [Piece])

    static func pieces(of markdown: String) -> [Piece] {
        var lines = markdown
            .replacing("\r\n", with: "\n")
            .replacing(/(?s)<!--.*?-->/, with: "")
            .replacing(/(?i)(<details[^>]*>|<\/details>|<\/summary>)/) { "\n\($0.output.1.lowercased())\n" }
            .split(separator: "\n", omittingEmptySubsequences: false)[...]
        return read(&lines, isInside: false)
    }

    private static func read(_ lines: inout ArraySlice<Substring>, isInside: Bool) -> [Piece] {
        var pieces: [Piece] = []
        var text: [Substring] = []
        var isInCode = false

        func flush() {
            let joined = text.joined(separator: "\n")
            if joined.contains(where: { !$0.isWhitespace }) { pieces.append(.text(joined)) }
            text = []
        }

        while let line = lines.popFirst() {
            // Quotation marks before a fold belong to whoever quoted it.
            let start = line.drop { $0.isWhitespace || $0 == ">" }
            if start.hasPrefix("```") || start.hasPrefix("~~~") { isInCode.toggle() }

            if !isInCode, start.hasPrefix("<details") {
                flush()
                let title = summary(&lines)
                pieces.append(.section(title: title, read(&lines, isInside: true)))
            } else if !isInCode, start.hasPrefix("</details>") {
                if isInside { break }
            } else {
                text.append(line)
            }
        }
        flush()
        return pieces
    }

    private static func summary(_ lines: inout ArraySlice<Substring>) -> String {
        let rest = lines.drop { $0.allSatisfy(\.isWhitespace) }
        guard let first = rest.first, first.localizedCaseInsensitiveContains("<summary") else { return "Details" }

        var title: [Substring] = []
        lines = rest
        while let line = lines.popFirst(), !line.contains("</summary>") { title.append(line) }
        let words = title.joined(separator: " ").replacing(/<[^>]+>/, with: "").trimmingCharacters(in: .whitespaces)
        // This also turns `&amp;` into what it stands for.
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnly)
        return (try? AttributedString(markdown: words, options: options)).map { String($0.characters) } ?? words
    }
}

// MARK: - HTML

private extension String {
    /// The Markdown that says the same as some HTML. What has none loses its tags and keeps its words.
    var withoutHTML: String {
        guard contains("<") else { return self }

        // Code keeps everything it has.
        let code = /(?s)```.*?(?:```|$)|`[^`\n]+`/
        var parts: [String] = []
        var start = startIndex
        for match in matches(of: code) {
            parts += [Self.markdown(from: self[start..<match.range.lowerBound]), String(self[match.range])]
            start = match.range.upperBound
        }
        return (parts + [Self.markdown(from: self[start...])]).joined()
    }

    private static func markdown(from html: Substring) -> String {
        guard html.contains("<") else { return String(html) }
        var text = String(html)
        for (tag, markdown) in replacements {
            text = text.replacingOccurrences(of: tag, with: markdown, options: [.regularExpression, .caseInsensitive])
        }
        return text
    }

    private static let replacements: KeyValuePairs = [
        #"<br\s*/?>"#: "\n",
        "<h1[^>]*>": "\n\n# ", "<h2[^>]*>": "\n\n## ", "<h[3-6][^>]*>": "\n\n### ",
        "</(h[1-6]|p|div|dd|dt|dl|tr|table)>": "\n\n",
        #"</?(b|strong)>"#: "**",
        #"</?(i|em)>"#: "*",
        #"</?(code|kbd|tt)>"#: "`",
        #"<li[^>]*>\s*"#: "\n- ",
        #"<a\s[^>]*?href="([^"]*)"[^>]*>([^<]*)</a>"#: "[$2]($1)",
        #"<img\s[^>]*?alt="([^"]+)"[^>]*>"#: "$1",
        // With the space after it, or `**<img> Minor**` would no longer be strong.
        #"<img\s[^>]*>\s*(</picture>)?[ \t]*"#: "",
        "</?[a-z][^<>]*>": "",
    ]
}

// MARK: - Markdown

private extension Prose {
    static func blocks(in markdown: String) -> [Block] {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible)
        guard let text = try? AttributedString(markdown: markdown.withoutHTML, options: options) else {
            return [Block(content: .paragraph(AttributedString(markdown)), quote: nil)]
        }

        var blocks: [Block] = []
        var startedItems = Set<Int>()
        var quotes: [Int: Quote] = [:]
        var table: (id: Int, rows: [[AttributedString]], row: Int?) = (0, [], nil)

        func finishTable() {
            if !table.rows.isEmpty { blocks.append(Block(content: .table(table.rows), quote: nil)) }
            table = (0, [], nil)
        }

        for (intent, range) in text.runs[\.presentationIntent] {
            let components = intent?.components ?? []
            var words = AttributedString(text[range]).tidied
            let quote = components.last { $0.kind == .blockQuote }?.identity
            if let quote, quotes[quote] == nil {
                let (rest, alert) = words.withoutAlert
                words = rest
                quotes[quote] = Quote(id: quote, alert: alert)
            }

            if let cell = components.first, case .tableCell = cell.kind, let row = components.dropFirst().first, let id = components.last?.identity {
                if table.id != id { finishTable() }
                if table.row != row.identity { table.rows.append([]) }
                table = (id, table.rows, row.identity)
                table.rows[table.rows.count - 1].append(words)
                continue
            }
            finishTable()

            let content: Content
            if let level = components.lazy.compactMap(\.headingLevel).first {
                content = .heading(words, level: level)
            } else if let code = components.first(where: \.isCode) {
                content = .code(String(text[range].characters).trimmingCharacters(in: .newlines), language: code.language)
            } else if components.contains(where: { $0.kind == .thematicBreak }) {
                content = .rule
            } else if let item = components.first(where: { $0.ordinal != nil }) {
                let lists = components.filter { $0.kind == .orderedList || $0.kind == .unorderedList }
                let isNew = startedItems.insert(item.identity).inserted
                let (words, box) = isNew ? words.withoutBox : (words, nil)
                let marker = box ?? (lists.first?.kind == .orderedList ? .number(item.ordinal ?? 1) : .dot)
                content = .item(words, marker: isNew ? marker : nil, depth: lists.count - 1)
            } else {
                content = .paragraph(words)
            }
            if !words.characters.isEmpty || content == .rule { blocks.append(Block(content: content, quote: quote.flatMap { quotes[$0] })) }
        }
        finishTable()
        return blocks
    }
}

private extension PresentationIntent.IntentType {
    var headingLevel: Int? { if case .header(let level) = kind { level } else { nil } }
    var ordinal: Int? { if case .listItem(let ordinal) = kind { ordinal } else { nil } }
    var isCode: Bool { if case .codeBlock = kind { true } else { false } }
    /// Without what may come after it, as in "```swift title=…".
    var language: String? {
        guard case .codeBlock(let hint) = kind else { return nil }
        return hint?.split { !$0.isLetter && !$0.isNumber && !"+#-_".contains($0) }.first.map { $0.lowercased() }
    }
}

private extension AttributedString {
    /// Only what a view draws: links, and words that are strong, slanted, struck out or code.
    var tidied: AttributedString {
        var tidy = AttributedString()
        for run in runs {
            let intent = run.inlinePresentationIntent ?? []
            guard intent.isDisjoint(with: [.inlineHTML, .blockHTML]) else { continue }

            // On GitHub a line ends where its writer ended it.
            var part = AttributedString(intent.contains(.softBreak) || intent.contains(.lineBreak) ? "\n" : String(self[run.range].characters))
            let kept = intent.intersection([.stronglyEmphasized, .emphasized, .strikethrough, .code])
            if !kept.isEmpty { part.inlinePresentationIntent = kept }
            // A picture may be anywhere, and may take a sign-in, so it stays a link.
            part.link = run.link ?? run.imageURL
            if run.imageURL != nil, part.characters.isEmpty { part = AttributedString("Image", attributes: AttributeContainer().link(run.imageURL!)) }
            if part.link == nil, !kept.contains(.code) { part.linkAddresses() }
            tidy += part
        }
        return tidy.trimmed
    }

    private mutating func linkAddresses() {
        let text = String(characters)
        for match in text.matches(of: /https?:\/\/[^\s<>()\[\]"']*[^\s<>()\[\]"'.,;:!?]/) {
            let start = characters.index(startIndex, offsetBy: text.distance(from: text.startIndex, to: match.range.lowerBound))
            let end = characters.index(start, offsetBy: match.output.count)
            self[start..<end].link = URL(string: String(match.output))
        }
    }

    private var trimmed: AttributedString {
        var text = self
        while let first = text.characters.first, first.isWhitespace { text.characters.removeFirst() }
        while let last = text.characters.last, last.isWhitespace { text.characters.removeLast() }
        return text
    }

    /// `[!NOTE]` says what kind of quotation follows. It has a line to itself.
    var withoutAlert: (AttributedString, Prose.Alert?) {
        let text = String(characters)
        let line = text.prefix { $0 != "\n" }.trimmingCharacters(in: .whitespaces).lowercased()
        guard let alert = Prose.Alert.allCases.first(where: { line == "[!\($0.rawValue)]" }) else { return (self, nil) }
        let rest = characters.firstIndex(of: "\n") ?? endIndex
        return (AttributedString(self[rest...]).trimmed, alert)
    }

    /// `[x] Done` is a box that is ticked.
    var withoutBox: (AttributedString, Prose.Marker?) {
        let start = String(characters.prefix(4)).lowercased()
        guard start == "[ ] " || start == "[x] " else { return (self, nil) }
        return (AttributedString(self[characters.index(startIndex, offsetBy: 4)...]), .box(isChecked: start == "[x] "))
    }
}
