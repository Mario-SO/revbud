import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The whole pull request from above: a block for each file, larger the more changed in it. What
/// was viewed is dimmed, and every comment shows where it is.
struct MapPanel: View {
    let session: ReadingSession
    let review: Review
    let map: ChangeMap
    let room: CGSize
    let here: String?

    @State private var isSearching = false
    @State private var query = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if isSearching { field } else { title }
            }
            .padding(.leading, 20)
            .padding(.trailing, 10)
            .frame(height: BrowsingPanel.headerHeight)

            Group {
                if isSearching, !query.allSatisfy(\.isWhitespace) {
                    FoundFiles(session: session, review: review, query: query)
                } else {
                    ScrollView {
                        blocks
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDisabled(map.height <= room.height + 1)
                }
            }
            .frame(width: room.width, height: room.height)
            .clipShape(.rect(cornerRadius: 10, style: .continuous))
        }
        .foregroundStyle(.palette(\.text))
        // Pulled down or done with, it is the map again the next time.
        .onChange(of: session.moment) { if session.moment != .map { stopSearching() } }
    }

    @ViewBuilder
    private var title: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 8) {
                Text("^[\(session.reader.files.count) file](inflect: true)").font(.headline)
                ChangeCount(additions: review.pullRequest.additions, deletions: review.pullRequest.deletions)
            }
            Text(standing).font(.caption).foregroundStyle(.palette(\.secondaryText)).contentTransition(.numericText())
        }
        .lineLimit(1)
        Spacer(minLength: 0)
        button("Find a file", symbol: "magnifyingglass") {
            isSearching = true
            isTyping = true
        }
        FilterMenu(session: session, review: review)
        button("Close", symbol: "chevron.down") { session.turn(to: .reading) }
    }

    @ViewBuilder
    private var field: some View {
        Image(systemName: "magnifyingglass").foregroundStyle(.palette(\.secondaryText)).padding(.trailing, 8).accessibilityHidden(true)
        TextField("Find a file", text: $query)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .focused($isTyping)
            .tint(PaletteStyle.palette(\.pen))
            .onSubmit {
                guard !query.allSatisfy(\.isWhitespace) else { return stopSearching() }
                FoundFiles.files(in: session.reader.files, matching: query).first.map { session.show($0.path) }
            }
            .onAppear { isTyping = true }
        button("Stop searching", symbol: "xmark", action: stopSearching)
    }

    private func button(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.pressed)
    }

    private func stopSearching() {
        (isSearching, isTyping, query) = (false, false, "")
    }

    private var standing: String {
        let shown = session.reader.files
        let hidden = review.pullRequest.files.count - shown.count
        let viewed = "\(shown.count(where: review.hasViewed)) viewed"
        return hidden > 0 ? "\(viewed) · \(hidden) hidden" : viewed
    }

    private var blocks: some View {
        let files = Dictionary(session.reader.files.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        let numbers = Dictionary(grouping: session.ownComments.filter { $0.subject.path != nil }) { $0.subject.path ?? "" }

        return ZStack(alignment: .topLeading) {
            ForEach(map.folders, id: \.path) { folder in
                Text(folder.path.isEmpty ? review.id.repository : folder.path)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.palette(\.secondaryText))
                    .lineLimit(1)
                    .truncationMode(.head)
                    .frame(width: max(folder.label.width, 1), height: folder.label.height, alignment: .leading)
                    .offset(x: folder.label.minX, y: folder.label.minY)
            }
            ForEach(map.blocks, id: \.path) { block in
                if let file = files[block.path] {
                    BlockView(
                        file: file, isViewed: review.hasViewed(file), isHere: file.path == here,
                        numbers: (numbers[file.path] ?? []).map(review.number(of:)), size: block.frame.size
                    ) { session.show(file.path) }
                    .contextMenu { FileMenu(session: session, review: review, file: file) }
                    .offset(x: block.frame.minX, y: block.frame.minY)
                }
            }
        }
        .frame(width: room.width, height: max(map.height, room.height), alignment: .topLeading)
    }
}

private struct BlockView: View {
    let file: ChangedFile
    let isViewed: Bool
    let isHere: Bool
    let numbers: [Int]
    let size: CGSize
    let open: () -> Void

    private let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 4) {
                Text(file.name).font(.system(size: 11, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                if size.height > 34 {
                    if file.hunks.isEmpty {
                        ChangeCount(additions: file.additions, deletions: file.deletions)
                    } else {
                        ChangeBars(lines: file.hunks.flatMap(\.lines)).equatable()
                    }
                }
                Spacer(minLength: 0)
            }
            .opacity(isViewed ? 0.4 : 1)
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(.palette(\.text).opacity(isViewed ? 0.045 : 0.09), in: shape)
            .overlay { if isHere { shape.strokeBorder(.palette(\.text), lineWidth: 1.5) } }
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: 2) { ForEach(numbers.suffix(2), id: \.self) { CommentNumber($0) } }.padding(4)
            }
            .clipShape(shape)
        }
        .buttonStyle(.pressed)
        .contentShape(.contextMenuPreview, shape)
        .accessibilityLabel("\(file.path), \(isViewed ? "viewed" : "not viewed")")
    }
}
