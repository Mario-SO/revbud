import Fixtures
import PullRequests
import Reading
import Testing

struct DiffCourseTests {
    private let files = PullRequest.fixture().files
    private let worker = "src/worker.rs", retry = "src/retry.rs"

    @Test func goesRoundTheClosestPlaces() {
        let course = DiffCourse(through: files)
        let places = [at(worker, .old(11)), at(worker, .new(13)), at(retry, .new(2))]

        #expect(course.next(among: places, from: nil) == places[0])
        #expect(course.next(among: places, from: places[0]) == places[1])
        #expect(course.next(among: places, from: at(worker, .new(14))) == places[2])
        #expect(course.next(among: places, from: places[2]) == places[0])

        #expect(course.next(among: places, from: nil, backwards: true) == places[2])
        #expect(course.next(among: places, from: places[2], backwards: true) == places[1])
        #expect(course.next(among: places, from: at(worker, .new(10)), backwards: true) == places[2])
    }

    @Test func findsPlacesInAnyOrder() {
        let course = DiffCourse(through: files)
        let places = [at(retry, .new(2)), at(worker, .new(13)), at(retry, .new(1)), at(worker, .old(11))]

        #expect(course.next(among: places, from: places[1]) == places[2])
        #expect(course.next(among: places, from: places[2], backwards: true) == places[1])
    }

    @Test func comesBackToTheOnlyPlace() {
        let course = DiffCourse(through: files)
        let place = at(retry, .new(2))
        #expect(course.next(among: [place], from: place) == place)
        #expect(course.next(among: [place], from: place, backwards: true) == place)
    }

    @Test func passesOverPlacesThatDoNotShow() {
        let course = DiffCourse(through: files, folded: [retry])
        let hidden = [at(worker, .new(900)), at(retry, .new(2)), at("gone.rs", .new(1))]

        #expect(course.next(among: hidden, from: nil) == nil)
        #expect(course.next(among: hidden + [at(worker, .new(12))], from: nil) == at(worker, .new(12)))
        #expect(DiffCourse(through: []).next(among: hidden, from: hidden[0], backwards: true) == nil)
    }

    @Test func aPlaceWithoutALineIsTheTopOfItsFile() {
        let places = [at(worker, nil), at(retry, nil)]
        #expect(DiffCourse(through: files).next(among: places, from: at(worker, .new(12))) == places[1])
        #expect(DiffCourse(through: files, folded: [retry]).next(among: places, from: at(worker, .new(12))) == places[1])
    }

    /// A removed line and the added one across from it are one row.
    @Test func takesTheFirstOfTwoPlacesInOneRow() {
        let course = DiffCourse(through: files, isSplit: true)
        let places = [at(worker, .old(11)), at(worker, .new(11))]

        #expect(course.next(among: places, from: at(worker, .new(10))) == places[0])
        #expect(course.next(among: places, from: at(worker, .new(12)), backwards: true) == places[1])
    }

    @Test func findsLinesByNumberInTheirOwnFile() {
        let course = DiffCourse(through: files)
        #expect(course.destination(of: .toLine(2), from: at(retry, .new(1))) == at(retry, .new(2)))
        #expect(course.destination(of: .toLine(14), from: at(worker, .new(10))) == at(worker, .new(14)))
        #expect(course.contains(at(worker, .old(11))))
        #expect(!course.contains(at(retry, .old(11))))
        #expect(course.contains(at(retry, nil)))
    }

    private func at(_ path: String, _ position: LinePosition?) -> DiffCursor { DiffCursor(path: path, position: position) }
}
