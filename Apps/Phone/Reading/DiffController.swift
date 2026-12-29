import Appearance
import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI
import UIKit

/// Keeps the table in step with the review. Every row's height is known before it is drawn, so going
/// to a line lands on it, however far away it is.
final class DiffController: NSObject {
    /// All that decides what the diff looks like.
    struct Sight: Equatable {
        var files: [ChangedFile]
        var comments: [Comment]
        var posted: Set<Comment.ID>
        var viewed: Set<String>
        var discussions: [Discussion]
        var palette: Palette
        var style: CodeStyle
        var top: CGFloat
        var covered: CGFloat
        var selection: Selection?
        /// What is being written about.
        var draft: Comment.Subject?
        var showsAim: Bool
        var aim: Comment.Subject?
        var marksViewed: Bool
    }

    enum Row: Hashable {
        case header
        /// Why there are no lines.
        case nothing
        case diff(DiffRow)

        var id: DiffRow.ID? { if case .diff(let row) = self { row.id } else { nil } }
    }

    private struct Part {
        let file: ChangedFile
        var rows: [Row]
        var heights: [CGFloat]
    }

    let table = UITableView(frame: .zero, style: .plain)
    private let session: ReadingSession
    private var review: Review?
    private var sight: Sight?
    private var highlighter: (any SyntaxHighlighter)?
    private var parts: [Part] = []
    private var paper: CodePaper?

    private var lineHeights: [String: (file: ChangedFile, heights: [LinePosition: CGFloat])] = [:]
    /// The width and the type those are for.
    private var measuredFor = ""
    private var noteHeights: [NoteKey: CGFloat] = [:]
    private var coloring: [String: (file: ChangedFile, highlights: SyntaxHighlights, changes: WordChanges)] = [:]
    private var colorers: [String: Task<Void, Never>] = [:]
    private var marks: [String: LineMarks] = [:]

    private let glide = Glide(0)
    private var lastJump: ReadingPane.Jump?
    private var turn = (offset: CGFloat(0), isDown: false)
    private var last = (offset: CGFloat(0), time: CFTimeInterval(0))
    private var stroke: Stroke?
    private let ticks = UISelectionFeedbackGenerator()
    private let bump = UIImpactFeedbackGenerator(style: .medium)

    /// How far below the top the line is that someone is probably reading.
    private static let readingHeight: CGFloat = 150

    /// It says so once it is on GitHub, which takes another line.
    private struct Said: Hashable {
        let comment: Comment
        let isPosted: Bool
        let outcome: String?
    }

    private struct NoteKey: Hashable {
        let content: AnyHashable
        let width: CGFloat
    }

    init(session: ReadingSession) {
        self.session = session
        super.init()
        table.dataSource = self
        table.delegate = self
        table.register(LineCell.self, forCellReuseIdentifier: LineCell.identifier)
        table.register(UITableViewCell.self, forCellReuseIdentifier: "note")
        table.separatorStyle = .none
        table.estimatedRowHeight = 0
        table.estimatedSectionHeaderHeight = 0
        table.estimatedSectionFooterHeight = 0
        table.sectionHeaderTopPadding = 0
        table.contentInsetAdjustmentBehavior = .never
        table.allowsSelection = false
        table.keyboardDismissMode = .none
        table.accessibilityLabel = "Changes"

        glide.moved = { [weak self] in self?.table.contentOffset.y = $0 }
        session.lookForAim = { [weak self] in self?.aim() }

        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        tap.delegate = self
        table.addGestureRecognizer(tap)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(held))
        hold.minimumPressDuration = 0.22
        hold.delegate = self
        table.addGestureRecognizer(hold)
    }

    func close() {
        colorers.values.forEach { $0.cancel() }
        glide.stop()
        stroke?.link.invalidate()
    }
}

// MARK: - Taking a new look

extension DiffController {
    func show(_ new: Sight, of review: Review, highlighting highlighter: any SyntaxHighlighter, jump: ReadingPane.Jump?) {
        let old = sight
        self.review = review
        self.highlighter = highlighter
        let width = table.bounds.width
        guard width > 0 else {
            // It has no size yet. The table asks again once it does.
            return DispatchQueue.main.async { [weak self] in
                guard let self, table.bounds.width > 0 else { return }
                show(new, of: review, highlighting: highlighter, jump: jump)
            }
        }
        sight = new
        table.backgroundColor = UIColor(cgColor: .of(new.palette.background))
        table.indicatorStyle = new.palette.isDark ? .white : .black
        setInsets()

        let paper = CodePaper(
            palette: new.palette, style: new.style, width: width, scale: table.traitCollection.displayScale, digits: digits(in: new.files, old: old)
        )
        let sameLines = old?.files == new.files && self.paper?.style == paper.style && self.paper?.width == paper.width && self.paper?.digits == paper.digits
        self.paper = paper
        if old?.comments != new.comments || old?.selection != new.selection || old?.draft != new.draft || !sameLines { marks = [:] }

        if !sameLines {
            rebuild()
        } else if old?.comments != new.comments || old?.discussions != new.discussions || old?.posted != new.posted {
            updateNotes()
        } else if old != new {
            refreshVisible()
        }

        if let jump, jump != lastJump {
            lastJump = jump
            go(to: jump.cursor, placement: jump.placement, atOnce: old == nil)
        } else if old?.selection != new.selection || old?.draft != new.draft || old?.covered != new.covered {
            if stroke == nil { reveal() }
        }
        if old == nil { arrive() }
    }

    private func digits(in files: [ChangedFile], old: Sight?) -> Int {
        if let old, old.files == files, let paper { return paper.digits }
        let longest = files.lazy.compactMap { file in
            (file.hunks.last?.lines.last).map { max($0.newNumber ?? 0, $0.oldNumber ?? 0) }
        }.max() ?? 0
        return String(longest).count
    }

    private func setInsets() {
        guard let sight else { return }
        let insets = UIEdgeInsets(top: sight.top, left: 0, bottom: max(sight.covered + 24, 150), right: 0)
        guard table.contentInset != insets else { return }
        let offset = table.contentOffset.y
        // The room at the top is only known for sure once the screen is all there.
        let isAtStart = offset <= -table.contentInset.top + 1
        table.contentInset = insets
        table.verticalScrollIndicatorInsets = insets
        if !parts.isEmpty { table.contentOffset.y = isAtStart ? -insets.top : offset }
    }

    private func arrive() {
        if lastJump == nil { table.contentOffset.y = -table.contentInset.top }
        last = (table.contentOffset.y, CACurrentMediaTime())
        turn = (table.contentOffset.y, false)
        settle()
    }

    /// All rows anew. What is at the top stays there.
    private func rebuild() {
        guard let sight else { return }
        measure(sight.files)
        let anchor = parts.isEmpty ? nil : firstInView()
        parts = sight.files.map(part)
        table.reloadData()
        table.layoutIfNeeded()
        if let anchor, let place = indexPath(of: anchor.cursor) {
            glide.stop()
            table.contentOffset.y = table.rectForRow(at: place).minY - anchor.distance
        }
    }

    /// Comments that came, went or changed, each in its own place.
    private func updateNotes() {
        guard let sight else { return }
        let new = sight.files.map(part)
        var (gone, come) = ([IndexPath](), [IndexPath]())
        for (section, (old, new)) in zip(parts, new).enumerated() where old.rows != new.rows {
            for change in new.rows.difference(from: old.rows) {
                switch change {
                case .remove(let offset, _, _): gone.append(IndexPath(row: offset, section: section))
                case .insert(let offset, _, _): come.append(IndexPath(row: offset, section: section))
                }
            }
        }
        table.performBatchUpdates {
            parts = new
            table.deleteRows(at: gone, with: .fade)
            table.insertRows(at: come, with: .fade)
        }
        refreshVisible()
    }

    private func refreshVisible() {
        for cell in table.visibleCells {
            guard let place = table.indexPath(for: cell) else { continue }
            configure(cell, at: place)
        }
    }

    private func part(_ file: ChangedFile) -> Part {
        let comments = sight?.comments.filter { $0.subject.path == file.path } ?? []
        let discussions = sight?.discussions.filter { $0.path == file.path && !$0.isOutdated } ?? []
        var rows = [Row.header] + file.rows(comments: comments, discussions: discussions).map(Row.diff)
        if file.hunks.isEmpty { rows.append(.nothing) }
        return Part(file: file, rows: rows, heights: rows.map { height(of: $0, in: file) })
    }
}

// MARK: - How tall things are

extension DiffController {
    private func measure(_ files: [ChangedFile]) {
        guard let paper else { return }
        let key = "\(paper.width) \(paper.style.size) \(paper.digits)"
        if key != measuredFor {
            lineHeights = [:]
            measuredFor = key
        }
        let missing = files.filter { lineHeights[$0.path]?.file != $0 }
        let lines = missing.map { $0.hunks.flatMap(\.lines) }
        var heights = paper.heights(of: Array(lines.joined()))[...]
        for (file, lines) in zip(missing, lines) {
            lineHeights[file.path] = (file, Dictionary(zip(lines.map(\.id), heights.prefix(lines.count)), uniquingKeysWith: { first, _ in first }))
            heights = heights.dropFirst(lines.count)
        }
    }

    private func height(of row: Row, in file: ChangedFile) -> CGFloat {
        switch row {
        case .header: noteHeight(of: FileHeaderRow.sample, for: "header")
        case .nothing: noteHeight(of: view(of: row, in: file), for: file.explanationWithoutLines)
        case .diff(.line(let line)): lineHeights[file.path]?.heights[line.id] ?? 20
        case .diff(.gap): CodePaper.gapHeight
        case .diff(.comment(let comment)): noteHeight(of: view(of: row, in: file), for: Said(
            comment: comment, isPosted: sight?.posted.contains(comment.id) == true,
            outcome: session.desk.secondPass?.outcomes[comment.id]?.label
        ))
        case .diff(.discussion(let discussion)):
            noteHeight(of: view(of: row, in: file), for: [AnyHashable(discussion), AnyHashable(outcome(for: discussion))])
        case .diff: 0
        }
    }

    private func noteHeight(of view: some View, for content: some Hashable) -> CGFloat {
        let width = table.bounds.width
        let key = NoteKey(content: content, width: width)
        if let known = noteHeights[key] { return known }
        let ruler = UIHostingController(rootView: view)
        ruler.safeAreaRegions = []
        let height = ruler.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height.rounded(.up)
        noteHeights[key] = height
        return height
    }
}

// MARK: - Rows

extension DiffController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int { parts.count }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { parts[section].rows.count }

    func tableView(_ tableView: UITableView, heightForRowAt place: IndexPath) -> CGFloat { parts[place.section].heights[place.row] }

    func tableView(_ tableView: UITableView, cellForRowAt place: IndexPath) -> UITableViewCell {
        let isLine = if case .diff(.line) = parts[place.section].rows[place.row] { true } else { false }
        let cell = tableView.dequeueReusableCell(withIdentifier: isLine ? LineCell.identifier : "note", for: place)
        configure(cell, at: place)
        return cell
    }

    private func configure(_ cell: UITableViewCell, at place: IndexPath) {
        guard let paper, parts.indices.contains(place.section), parts[place.section].rows.indices.contains(place.row) else { return }
        let part = parts[place.section], row = part.rows[place.row]
        color(part.file)

        if let cell = cell as? LineCell, case .diff(.line(let line)) = row {
            let known = coloring[part.file.path]
            cell.show(LineCell.Content(
                line: line, paper: paper, highlights: known?.highlights ?? .none,
                changes: paper.style.showsWordChanges ? known?.changes[line.id] ?? [] : [],
                mark: marks(in: part.file)[line], aim: aim(at: line, in: part.file)
            ))
        } else {
            cell.selectionStyle = .none
            cell.backgroundColor = .clear
            cell.contentConfiguration = UIHostingConfiguration { Unmoved { view(of: row, in: part.file) } }
                .margins(.all, 0).minSize(width: 0, height: 0)
        }
    }

    @ViewBuilder
    private func view(of row: Row, in file: ChangedFile) -> some View {
        Group {
            switch row {
            case .header:
                FileHeaderRow(file: file, isViewed: sight?.viewed.contains(file.path) == true, isMarked: sight?.draft == .file(file.path)) { [weak self] in
                    self?.session.desk.mark([file.path], asViewed: $0)
                }
            case .nothing:
                Text(file.explanationWithoutLines)
                    .font(.subheadline)
                    .foregroundStyle(.palette(\.secondaryText))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 18)
            case .diff(.gap(let gap)): GapRow(gap: gap, gutter: paper?.gutter ?? 40)
            case .diff(.comment(let comment)):
                CommentNote(
                    comment: comment, number: review?.number(of: comment) ?? 0, isPosted: sight?.posted.contains(comment.id) == true,
                    outcome: session.desk.secondPass?.outcomes[comment.id], gutter: paper?.gutter ?? 40
                )
            case .diff(.discussion(let discussion)): DiscussionNote(discussion: discussion, outcome: outcome(for: discussion), gutter: paper?.gutter ?? 40)
            case .diff: EmptyView()
            }
        }
        .environment(\.palette, sight?.palette ?? PaletteCollection.dark)
        .environment(\.syntaxHighlighter, highlighter ?? EnvironmentValues().syntaxHighlighter)
    }

    /// What the author's new commits did to the code of a comment that GitHub's copy is shown for.
    private func outcome(for discussion: Discussion) -> String? {
        review?.comment(startingWith: discussion).flatMap { session.desk.secondPass?.outcomes[$0.id]?.label }
    }

    private func marks(in file: ChangedFile) -> LineMarks {
        if let known = marks[file.path] { return known }
        let new = review.map { LineMarks(in: file, of: $0, markup: session.markup, notesFollowLines: true, leavingOut: session.commentsOnGitHub) } ?? .none
        marks[file.path] = new
        return new
    }

    private func aim(at line: DiffLine, in file: ChangedFile) -> LineCell.Aim? {
        guard let sight, sight.showsAim, sight.selection == nil, let passage = sight.aim?.passage, passage.path == file.path, passage.contains(line.id) else { return nil }
        return LineCell.Aim(isFirst: passage.lines[0].id == line.id, isLast: passage.lastPosition == line.id)
    }

    /// Finds the colours and the changed words of a file the first time some of it shows.
    private func color(_ file: ChangedFile) {
        guard coloring[file.path]?.file != file, colorers[file.path] == nil, !file.hunks.isEmpty, let highlighter else { return }
        colorers[file.path] = Task { [weak self] in
            async let changes = Self.changes(in: file)
            let found = await (highlighter.highlight(file), changes)
            guard let self, !Task.isCancelled else { return }
            colorers[file.path] = nil
            coloring[file.path] = (file, found.0, found.1)
            refreshVisible()
        }
    }

    @concurrent private static func changes(in file: ChangedFile) async -> WordChanges { WordChanges(in: file) }
}

// MARK: - Scrolling

extension DiffController {
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        glide.stop()
        turn.offset = scrollView.contentOffset.y
        last = (scrollView.contentOffset.y, CACurrentMediaTime())
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView.isTracking || scrollView.isDecelerating, stroke == nil else { return }
        let offset = scrollView.contentOffset.y, now = CACurrentMediaTime()
        let speed = abs(offset - last.offset) / max(now - last.time, 0.004)
        let isDown = offset > last.offset
        defer { last = (offset, now) }

        // As the bars of the system: quick to go, and a little slower to come back.
        if isDown != turn.isDown { turn = (last.offset, isDown) }
        let isInside = offset > -scrollView.contentInset.top && offset < end
        if isInside, isDown, offset - turn.offset > 14 { session.scrolled(down: true) }
        if isInside, !isDown, turn.offset - offset > 34 { session.scrolled(down: false) }

        read()
        // Flying past a file is not reading it.
        if isDown, isInside || offset >= end, speed < 3200 { noteEnds() }
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate: Bool) { if !willDecelerate { settle() } }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { settle() }

    func scrollViewDidScrollToTop(_ scrollView: UIScrollView) { settle() }

    private func settle() {
        read()
        aim()
    }

    /// As far as it goes.
    private var end: CGFloat { max(-table.contentInset.top, table.contentSize.height + table.contentInset.bottom - table.bounds.height) }

    private func read() {
        guard let place = table.indexPathForRow(at: CGPoint(x: 1, y: readingLine)), let cursor = cursor(near: place) else { return }
        session.read(cursor)
    }

    /// Near the ends, where nothing can scroll to reading height, it moves towards them.
    private var readingLine: CGFloat {
        let (offset, first, last) = (table.contentOffset.y, -table.contentInset.top, end)
        let share = last > first ? min(max((offset - first) / (last - first), 0), 1) : 0
        let height = table.bounds.height - table.contentInset.bottom - table.contentInset.top
        let fromTop = min(Self.readingHeight, max(20, offset - first + 40))
        let nearEnd = max(0, 1 - (last - offset) / 300)
        return offset + table.contentInset.top + fromTop + (share > 0.5 ? nearEnd * max(0, height - fromTop - 30) : 0)
    }

    private func cursor(near place: IndexPath) -> DiffCursor? {
        let part = parts[place.section]
        func position(_ row: Row) -> LinePosition? { if case .diff(.line(let line)) = row { line.id } else { nil } }
        let found = part.rows[place.row...].lazy.compactMap(position).first ?? part.rows[...place.row].reversed().lazy.compactMap(position).first
        return DiffCursor(path: part.file.path, position: found)
    }

    /// What a comment would be about: the change at reading height, or the closest one in view.
    private func aim() {
        guard let visible = table.indexPathsForVisibleRows, !visible.isEmpty, let sight else { return }
        let line = readingLine
        let bottom = table.contentOffset.y + table.bounds.height - max(sight.covered, 90)
        let top = table.contentOffset.y + table.contentInset.top

        var closest: (distance: CGFloat, file: ChangedFile, position: LinePosition)?
        for place in visible {
            let part = parts[place.section]
            guard case .diff(.line(let changed)) = part.rows[place.row], changed.kind != .unchanged, !changed.text.allSatisfy(\.isWhitespace) else { continue }
            let frame = table.rectForRow(at: place)
            guard frame.minY >= top, frame.maxY <= bottom else { continue }
            let distance = max(frame.minY - line, line - frame.maxY, 0)
            if closest.map({ distance < $0.distance }) ?? true { closest = (distance, part.file, changed.id) }
        }
        guard let closest else {
            return session.take(aim: table.indexPathForRow(at: CGPoint(x: 1, y: line)).map { .file(parts[$0.section].file.path) })
        }
        let change = Passage(changeAt: closest.position, in: closest.file)
        // All of a new file is one change. Nobody means that.
        let passage = change.map { $0.lines.count > 24 } == true ? Passage(statementAt: closest.position, in: closest.file) : change
        session.take(aim: passage.map(Comment.Subject.lines))
    }

    /// A file is viewed once its end went past the middle of the screen, where nobody scrolls it without
    /// having read it. The last ones never get there, so there the end of everything counts.
    private func noteEnds() {
        guard sight?.marksViewed == true, let review else { return }
        let isAtEnd = table.contentOffset.y >= end - 1
        let bottom = table.contentOffset.y + table.bounds.height * (isAtEnd ? 1 : 0.5), top = table.contentOffset.y + table.contentInset.top
        let ended = (table.indexPathsForVisibleRows ?? []).filter { place in
            guard place.row == parts[place.section].rows.count - 1 else { return false }
            let edge = table.rectForRow(at: place).maxY
            return edge <= bottom && edge > top
        }.map { parts[$0.section].file.path }
        let new = Set(ended).subtracting(review.viewed)
        if !new.isEmpty { session.desk.mark(new, asViewed: true) }
    }
}

// MARK: - Going somewhere

extension DiffController {
    private func indexPath(of cursor: DiffCursor) -> IndexPath? {
        guard let section = parts.firstIndex(where: { $0.file.path == cursor.path }) else { return nil }
        guard let position = cursor.position else { return IndexPath(row: 0, section: section) }
        let row = parts[section].rows.firstIndex { $0.id == .line(position) }
        return IndexPath(row: row ?? 0, section: section)
    }

    private func firstInView() -> (cursor: DiffCursor, distance: CGFloat)? {
        let top = table.contentOffset.y + table.contentInset.top
        for place in table.indexPathsForVisibleRows ?? [] {
            guard case .diff(.line(let line)) = parts[place.section].rows[place.row] else { continue }
            let frame = table.rectForRow(at: place)
            if frame.minY >= top { return (DiffCursor(path: parts[place.section].file.path, position: line.id), frame.minY - table.contentOffset.y) }
        }
        return nil
    }

    private func go(to cursor: DiffCursor, placement: ReadingPane.Jump.Placement, atOnce: Bool) {
        guard var place = indexPath(of: cursor) else { return }
        // The start of a file is its name.
        if placement == .top, place.row <= 2 { place.row = 0 }
        let frame = table.rectForRow(at: place)
        let below: CGFloat = switch placement {
        case .top: place.row == 0 ? 0 : 60
        case .middle, .anywhere, .back: Self.readingHeight - 20
        }
        scroll(to: frame.minY - table.contentInset.top - below, atOnce: atOnce)
    }

    /// Far away it jumps most of the way: thousands of lines rushing by tell nobody anything.
    private func scroll(to offset: CGFloat, atOnce: Bool = false) {
        let target = min(max(offset, -table.contentInset.top), end)
        let distance = target - table.contentOffset.y
        table.setContentOffset(table.contentOffset, animated: false)
        guard !atOnce, abs(distance) > 1 else {
            table.contentOffset.y = target
            return settle()
        }
        let start = abs(distance) > 1400 ? target - (distance > 0 ? 420 : -420) : table.contentOffset.y
        glide.place(start)
        table.contentOffset.y = start
        glide.go(to: target, response: 0.42) { [weak self] in self?.settle() }
    }

    /// Keeps what is marked in view when the bar grows over it.
    private func reveal() {
        guard let sight, let subject = sight.draft ?? session.markedPassage.map(Comment.Subject.lines), let path = subject.path else { return }
        let first = subject.passage.map { DiffCursor(path: path, position: $0.lines[0].id) } ?? DiffCursor(path: path)
        let last = subject.passage.map { DiffCursor(path: path, position: $0.lastPosition) } ?? first
        guard let start = indexPath(of: first).map(table.rectForRow), let end = indexPath(of: last).map(table.rectForRow) else { return }

        let offset = glide.isMoving ? glide.target : table.contentOffset.y
        let top = offset + table.contentInset.top + 8, bottom = offset + table.bounds.height - sight.covered - 14
        guard start.minY < top || end.maxY > bottom else { return }
        let toEnd = end.maxY - (table.bounds.height - sight.covered - 14), toStart = start.minY - table.contentInset.top - 8
        // If it doesn't fit, the end shows: that is where the words go.
        scroll(to: end.maxY > bottom ? toEnd : toStart)
    }
}

// MARK: - Marking with a finger

extension DiffController: UIGestureRecognizerDelegate {
    private struct Stroke {
        let path: String
        let link: CADisplayLink
        var point: CGPoint
        var last: LinePosition?
    }

    /// The buttons in a row take their own touches.
    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let place = table.indexPathForRow(at: touch.location(in: table)) else { return true }
        return parts[place.section].rows[place.row] != .header
    }

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        guard let place = table.indexPathForRow(at: gesture.location(in: table)) else { return }
        let part = parts[place.section]
        // A panel over the code goes first.
        if [.outline, .map, .comments].contains(session.moment) { return session.turn(to: .reading) }

        switch part.rows[place.row] {
        case .diff(.line(let line)):
            ticks.selectionChanged()
            session.tap(line.id, in: part.file.path)
        case .diff(.comment(let comment)): session.edit(comment)
        case .diff(.gap(let gap)): session.open(gap, in: part.file.path)
        case .diff(.discussion), .diff(.pair), .diff(.draft), .header, .nothing: break
        }
    }

    @objc private func held(_ gesture: UILongPressGestureRecognizer) {
        let point = gesture.location(in: table.superview)
        switch gesture.state {
        case .began:
            guard !session.isWriting, let place = table.indexPathForRow(at: gesture.location(in: table)), case .diff(.line(let line)) = parts[place.section].rows[place.row] else { return }
            glide.stop()
            table.isScrollEnabled = false
            bump.impactOccurred()
            ticks.prepare()
            let link = CADisplayLink(target: self, selector: #selector(pull))
            link.add(to: .main, forMode: .common)
            stroke = Stroke(path: parts[place.section].file.path, link: link, point: point, last: line.id)
            session.stroke(line.id, in: parts[place.section].file.path, isFirst: true)
        case .changed:
            stroke?.point = point
            extend()
        case .ended, .cancelled, .failed:
            guard let stroke else { return }
            stroke.link.invalidate()
            self.stroke = nil
            table.isScrollEnabled = true
            session.finishStroke()
            reveal()
        default: break
        }
    }

    /// Near the edges the code goes on under the finger.
    @objc private func pull(_ link: CADisplayLink) {
        guard let stroke, let sight else { return }
        let y = stroke.point.y - table.frame.minY
        let (top, bottom) = (table.contentInset.top + 40, table.bounds.height - max(sight.covered, 90) - 40)
        let past = y < top ? y - top : y > bottom ? y - bottom : 0
        guard past != 0 else { return }
        let step = min(max(past / 6, -11), 11)
        table.contentOffset.y = min(max(table.contentOffset.y + step, -table.contentInset.top), end)
        extend()
    }

    private func extend() {
        guard var stroke, let place = table.indexPathForRow(at: table.convert(stroke.point, from: table.superview)) else { return }
        let part = parts[place.section]
        guard part.file.path == stroke.path, case .diff(.line(let line)) = part.rows[place.row], line.id != stroke.last else { return }
        stroke.last = line.id
        self.stroke = stroke
        ticks.selectionChanged()
        session.stroke(line.id, in: stroke.path, isFirst: false)
    }
}

/// A row stays where it is under the clock and at the bottom edge, like the code around it, instead of
/// making room for them.
private struct Unmoved<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { room in
            content
                .frame(width: room.size.width)
                .fixedSize(horizontal: false, vertical: true)
                .offset(y: -room.safeAreaInsets.top)
        }
    }
}
