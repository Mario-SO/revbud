import PullRequests
import Testing

struct CodeNamesTests {
    private let names = CodeNames(in: [
        .added("await store.countAttempt(job.id)", new: 1),
        .added("const max_tries = parseJSONBody(text) // send it", new: 2),
    ])

    @Test func findsEachNameOnce() {
        #expect(names.all == ["await", "store", "countAttempt", "job", "const", "max_tries", "parseJSONBody", "text", "send"])
    }

    @Test(arguments: [
        ("Move count attempt out of the loop", "Move countAttempt out of the loop"),
        ("Is Max tries, five?", "Is max_tries, five?"),
        ("Rename parse JSON body.", "Rename parseJSONBody."),
        ("I count, attempt by attempt", "I count, attempt by attempt"),
        ("Send it to the store", "Send it to the store"),
        ("", ""),
    ])
    func spellsNamesAsInTheCode(heard: String, written: String) {
        #expect(names.spelled(in: heard) == written)
    }
}
