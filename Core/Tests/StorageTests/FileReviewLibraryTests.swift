import Fixtures
import Foundation
import PullRequests
import Reviews
import Storage
import Testing

struct FileReviewLibraryTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private var library: FileReviewLibrary { FileReviewLibrary(folder: folder) }

    @Test func givesBackExactlyWhatWasSaved() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let review = reviewWithComment("Why?")

        try await library.save(review)

        #expect(await library.review(review.id) == review)
        #expect(await library.reviews() == [RecentReview(review)])
    }

    @MainActor @Test(arguments: [true, false])
    func openingADamagedReviewPreservesItsNotes(notesAreNewer: Bool) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        var review = Review(of: SamplePullRequest.pullRequest)
        review.comment(on: .pullRequest, saying: "Keep this")
        try await library.save(review)
        let notes = try Data(contentsOf: notesFile())
        try Data("damaged".utf8).write(to: wholeFile())
        try age(notesAreNewer ? wholeFile() : notesFile())

        let desk = ReviewDesk(source: SampleSource(), library: library)
        await desk.open(review.id)
        await desk.finishSaving()

        #expect(desk.review == nil)
        #expect(desk.activity == .idle)
        #expect(desk.problem?.link == review.id)
        #expect(try Data(contentsOf: notesFile()) == notes)
        #expect(try Data(contentsOf: wholeFile()) == Data("damaged".utf8))
    }

    @Test func removesAReview() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let review = reviewWithComment("Why?")

        try await library.save(review)
        try await library.remove(review.id)

        #expect(await library.reviews().isEmpty)
        #expect(await library.review(review.id) == nil)
        #expect(try files().isEmpty)
    }

    @Test func startsEmpty() async {
        #expect(await library.reviews().isEmpty)
        #expect(await library.review(PullRequest.fixture().link) == nil)
    }

    @Test func listsTheLastOpenedFirst() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        for number in 1...3 {
            let link = PullRequestLink(owner: "acme", repository: "relay", number: number)
            try await library.save(Review(of: .fixture(at: link), openedAt: Date(timeIntervalSince1970: Double(number % 3))))
        }

        #expect(await library.reviews().map(\.id.number) == [2, 1, 3])
    }

    // MARK: Two files

    /// Whether one library saves it twice, or another one starts from what is there.
    @Test(arguments: [true, false])
    func writesThePullRequestOnlyWhenItChanges(isNewLibrary: Bool) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let first = library
        var review = reviewWithComment("Why?")
        try await first.save(review)
        let whole = try Data(contentsOf: wholeFile())

        let next = isNewLibrary ? library : first
        if isNewLibrary { review = try #require(await next.review(review.id)) }
        review.mark(["src/retry.rs"], asViewed: true)
        review.comment(on: .file("src/retry.rs"), saying: "Split this")
        try await next.save(review)

        #expect(try Data(contentsOf: wholeFile()) == whole)
        #expect(await library.review(review.id) == review)
        #expect(await library.reviews() == [RecentReview(review)])

        let latest = Review(of: .fixture(revision: "c41e9b2", retry: "@@ -0,0 +1 @@\n+pub fn next() {}"))
        try await next.save(latest)

        #expect(try Data(contentsOf: wholeFile()) != whole)
        #expect(await library.review(review.id) == latest)
    }

    @Test func writesAReviewAgainWhoseFileWasDeleted() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = library
        let review = reviewWithComment("Why?")
        try await library.save(review)
        try FileManager.default.removeItem(at: wholeFile())

        try await library.save(review)

        #expect(await self.library.review(review.id) == review)
    }

    /// revbud was ended after the whole review was written, and before its notes were.
    @Test func trustsTheWholeReviewWhenItsNotesAreBehind() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try await library.save(reviewWithComment("Dealt with"))
        let behind = try Data(contentsOf: notesFile())

        var review = Review(of: .fixture(revision: "c41e9b2"))
        review.comment(on: .pullRequest, saying: "New")
        try await library.save(review)
        try behind.write(to: notesFile())
        try age(notesFile())

        #expect(await library.reviews() == [RecentReview(review)])
        #expect(await library.review(review.id) == review)
    }

    /// As when a folder is brought back from a copy that doesn't keep the dates.
    @Test func findsWhatBelongsTogetherWhateverTheDates() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = library
        var review = reviewWithComment("One")
        try await library.save(review)
        review.comment(on: .pullRequest, saying: "Two")
        try await library.save(review)
        try age(notesFile())

        #expect(await self.library.review(review.id) == review)
        #expect(await self.library.reviews() == [RecentReview(review)])
    }

    // MARK: Earlier versions

    @Test func readsWhatAnEarlierVersionSavedAndLeavesItAlone() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        var review = reviewWithComment("Why?")
        let file = try await saveAsBefore(review)
        let whole = try Data(contentsOf: file)

        #expect(await library.reviews() == [RecentReview(review)])
        #expect(await library.reviews() == [RecentReview(review)], "The second time, its notes say so")
        let library = library
        #expect(await library.review(review.id) == review)

        review.comment(on: .pullRequest, saying: "Thanks")
        try await library.save(review)

        #expect(try Data(contentsOf: file) == whole)
        #expect(await self.library.review(review.id) == review)
    }

    @Test func readsAReviewFromBeforeFilesCouldBeViewed() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let review = Review(of: .fixture())
        let file = try await saveAsBefore(review)
        var json = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        json["viewed"] = nil
        json["posted"] = nil
        try JSONSerialization.data(withJSONObject: json).write(to: file)

        #expect(await library.review(review.id) == review)
    }

    @Test func canStillBeReadByAnEarlierVersion() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let review = reviewWithComment("Why?")
        try await library.save(review)

        #expect(try JSONDecoder().decode(Review.self, from: Data(contentsOf: wholeFile())) == review)
        #expect(throws: DecodingError.self, "Or it would show a review without files") {
            try JSONDecoder().decode(Review.self, from: Data(contentsOf: notesFile()))
        }
    }

    /// Someone went back to an earlier version and wrote there, then came back.
    @Test func losesNothingWrittenInEitherVersion() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = library
        var review = reviewWithComment("One")
        try await library.save(review)
        var before = review

        review.comment(on: .file("src/retry.rs"), saying: "Only in the new one")
        review.rewrite(review.comments[0].id, as: "One, in other words")
        review.mark(["src/retry.rs"], asViewed: true)
        review.markAsPosted([review.comments[0]], with: 7)
        try await library.save(review)

        before.comment(on: .pullRequest, saying: "Only in the old one")
        before.mark(["src/worker.rs"], asViewed: true)
        try await saveAsBefore(before)

        #expect(await self.library.reviews().first?.commentCount == 4)
        var both = try #require(await self.library.review(review.id))
        #expect(Set(both.comments.map(\.text)) == ["One", "One, in other words", "Only in the new one", "Only in the old one"])
        #expect(both.viewed == ["src/retry.rs", "src/worker.rs"])
        #expect(both.comments.filter { both.posted.contains($0.id) }.map(\.text) == ["One, in other words"])
        #expect(Set(both.unpostedComments.map(\.text)) == ["One", "Only in the new one", "Only in the old one"])

        let reply = Message(id: "1", author: "ann", text: "Edited on GitHub", date: .distantPast, review: 7)
        let thread = try #require(Discussion(path: "src/worker.rs", position: .new(12), messages: [reply]))
        both.recognize(in: Conversation(discussions: [thread]))
        #expect(both.comment(startingWith: thread)?.text == "One, in other words")
    }

    // MARK: What is on disk

    private func reviewWithComment(_ text: String) -> Review {
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .old(11), .new(12)), saying: text)
        return review
    }

    private func files() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    }

    private func wholeFile() throws -> URL { try #require(files().first { !$0.lastPathComponent.hasSuffix(".notes.json") }) }
    private func notesFile() throws -> URL { try #require(files().first { $0.lastPathComponent.hasSuffix(".notes.json") }) }

    /// One file with all of the review, and nothing else. The library decides on its name.
    @discardableResult
    private func saveAsBefore(_ review: Review) async throws -> URL {
        if (try? files())?.isEmpty != false {
            try await library.save(review)
            try FileManager.default.removeItem(at: notesFile())
        }
        let file = try wholeFile()
        try JSONEncoder().encode(review).write(to: file, options: .atomic)
        return file
    }

    private func age(_ file: URL) throws {
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -60)], ofItemAtPath: file.path(percentEncoded: false))
    }
}
