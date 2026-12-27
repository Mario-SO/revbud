import Fixtures
import Foundation
import PullRequests
import Reviews
import Storage
import Testing

struct FileReviewLibraryTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)

    @Test func givesBackExactlyWhatWasSaved() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        var review = Review(of: .fixture())
        review.comment(on: review.passage("src/worker.rs", .old(11), .new(12)), saying: "Why?")

        try await FileReviewLibrary(folder: folder).save(review)

        #expect(await FileReviewLibrary(folder: folder).reviews() == [review])
    }

    @Test func removesAReview() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = FileReviewLibrary(folder: folder)
        let review = Review(of: .fixture())

        try await library.save(review)
        try await library.remove(review.id)

        #expect(await library.reviews().isEmpty)
    }

    @Test func startsEmpty() async {
        #expect(await FileReviewLibrary(folder: folder).reviews().isEmpty)
    }
}
