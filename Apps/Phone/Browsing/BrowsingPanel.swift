import DesignSystem
import PullRequests
import Reading
import Reviews
import SwiftUI

/// The outline of the file, and the map of all of them. They are one thing seen from near and from
/// far: pulled up, the outline shrinks into its file's block on the map.
struct BrowsingPanel: View {
    let session: ReadingSession
    let review: Review
    /// Whether any of it can be seen. It is there before, because a finger that pulls the bar up can't
    /// wait for it to be made, but it doesn't follow the reader around until then.
    let isAwake: Bool
    /// From 0, the outline, to 1, the map.
    let openness: CGFloat
    /// Of the map, which is as large as the panel gets.
    let size: CGSize
    let outlineHeight: (CGFloat) -> Void
    let made: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var map: ChangeMap?
    @State private var isMapMade = false
    @State private var lastPlace: ReadingSession.Place?

    static let headerHeight: CGFloat = 62
    private static let inset: CGFloat = 12

    private var mapRoom: CGSize { CGSize(width: size.width - 2 * Self.inset, height: size.height - Self.headerHeight - 18) }

    var body: some View {
        let place = isAwake ? session.place : lastPlace
        let file = place.flatMap { session.reader.pullRequest.file(at: $0.path) }
        let shrunk = reducesMotion ? 0 : ramp(openness, 0, 0.6)
        let block = file.flatMap { map?.block(of: $0.path)?.frame }

        ZStack(alignment: .topLeading) {
            if isMapMade || openness > 0.02, let map {
                MapPanel(session: session, review: review, map: map, room: mapRoom, here: file?.path)
                    .scaleEffect(reducesMotion ? 1 : mix(1.18, 1, openness), anchor: anchor(of: block))
                    .opacity(max(ramp(openness, 0.3, 0.65), isMapMade ? 0.002 : 0))
                    .allowsHitTesting(openness > 0.8)
                    .accessibilityHidden(openness < 0.8)
            }
            if let file {
                OutlinePanel(session: session, review: review, file: file, place: place)
                    .frame(width: size.width)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height, action: outlineHeight)
                    .scaleEffect(block.map { mix(1, $0.width / size.width, shrunk) } ?? 1, anchor: .topLeading)
                    .offset(
                        x: block.map { mix(0, $0.minX + Self.inset, shrunk) } ?? 0,
                        y: block.map { mix(0, $0.minY + Self.headerHeight, shrunk) } ?? 0
                    )
                    .opacity(1 - ramp(openness, 0.25, 0.6))
                    .allowsHitTesting(openness < 0.2)
                    .accessibilityHidden(openness > 0.2)
            }
        }
        .frame(width: size.width, alignment: .topLeading)
        .onChange(of: isAwake, initial: true) { lastPlace = session.place }
        .task {
            // After the code, which people came for.
            guard (try? await Task.sleep(for: .milliseconds(700))) != nil else { return }
            if lastPlace == nil { lastPlace = session.place }
            isMapMade = true
            made()
        }
        .onChange(of: Sizes(files: session.reader.files.map { [$0.additions, $0.deletions] }, room: mapRoom), initial: true) {
            map = ChangeMap(of: session.reader.files, width: mapRoom.width, height: mapRoom.height)
        }
    }

    /// The map comes out of the file someone is in.
    private func anchor(of block: CGRect?) -> UnitPoint {
        block.map { UnitPoint(x: $0.midX / max(mapRoom.width, 1), y: ($0.midY + Self.headerHeight) / max(size.height, 1)) } ?? .center
    }

    private struct Sizes: Equatable {
        let files: [[Int]]
        let room: CGSize
    }
}

/// The functions of a file that changed, with what was said about each.
private struct OutlinePanel: View {
    let session: ReadingSession
    let review: Review
    let file: ChangedFile
    let place: ReadingSession.Place?

    /// As many as a thumb reaches. The code has the rest.
    private static let most = 40

    var body: some View {
        let entries = session.outline(of: file).entries
        let comments = session.ownComments.filter { $0.subject.path == file.path }

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(file.name).font(.headline).truncationMode(.middle)
                    Text(file.folder ?? review.id.repository).font(.caption).foregroundStyle(.palette(\.secondaryText)).truncationMode(.head)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                Button { session.turn(to: .map) } label: {
                    Text("^[\(session.reader.files.count) file](inflect: true)")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(.palette(\.text).opacity(0.1), in: .capsule)
                }
                .buttonStyle(.pressed)
                .accessibilityLabel("Show every file")
            }
            .padding(.leading, 20)
            .padding(.trailing, 14)
            .frame(height: BrowsingPanel.headerHeight)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(comments.filter { $0.passage == nil }) { said($0) }
                    ForEach(entries.prefix(Self.most)) { entry in
                        row(entry, isHere: place?.entry?.id == entry.id, of: entries.count)
                        ForEach(comments.filter { $0.passage.map { entry.contains($0.lastPosition) } == true }) { said($0) }
                    }
                    if entries.isEmpty {
                        Text(file.explanationWithoutLines)
                            .font(.subheadline).foregroundStyle(.palette(\.secondaryText))
                            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.palette(\.text))
    }

    private func row(_ entry: Outline.Entry, isHere: Bool, of count: Int) -> some View {
        Button { session.show(file.path, entry.start) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(entry.title)
                        .font(entry.isNamed ? .subheadline.weight(.medium) : .subheadline)
                        .foregroundStyle(.palette(entry.isNamed ? \.text : \.secondaryText))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    ChangeCount(additions: entry.additions, deletions: entry.deletions)
                }
                // Few functions have room for their shape.
                if count <= 7 {
                    ChangeBars(lines: entry.lines).equatable().frame(height: min(CGFloat(entry.lines.count) * 4, count <= 3 ? 64 : 36))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .background(.palette(\.text).opacity(isHere ? 0.08 : 0), in: .rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
        .accessibilityAddTraits(isHere ? .isSelected : [])
    }

    private func said(_ comment: Comment) -> some View {
        Button { session.show(comment) } label: {
            HStack(spacing: 9) {
                CommentNumber(review.number(of: comment))
                Text(comment.excerpt).font(.subheadline).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .contentShape(.rect)
        }
        .buttonStyle(.pressed)
    }
}
