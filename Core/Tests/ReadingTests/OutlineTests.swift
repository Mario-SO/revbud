import PullRequests
import Reading
import Testing

struct OutlineTests {
    @Test func aNewFileIsCutWhereFunctionsStart() {
        let file = file([
            "+const longest = 60_000", "+", "+export function backoff(attempt: number) {", "+  if (attempt > 3) {", "+    return 1", "+  }", "+}",
            "+", "+export const wait = async (ms: number) => {", "+  return ms", "+}",
        ], context: "")
        #expect(Outline(of: file).entries.map(\.title) == ["Lines 1–2", "backoff", "wait"])
    }

    @Test func theContextOfAHunkNamesIt() {
        let file = file([" a", "+b", " c"], context: " export async function deliver(job: Job) {")
        let entry = Outline(of: file).entries.first
        #expect(entry?.title == "deliver")
        #expect(entry?.isNamed == true)
        #expect(entry?.additions == 1)
    }

    @Test func everyLineIsInOneEntry() {
        for file in SamplePullRequest.pullRequest.files {
            let entries = Outline(of: file).entries
            #expect(entries.flatMap(\.lines) == file.hunks.flatMap(\.lines))
        }
        #expect(Outline(of: SamplePullRequest.pullRequest.files[2]).entries.map(\.title) == ["Line 9", "tries again after a failure"]
            || Outline(of: SamplePullRequest.pullRequest.files[2]).entries.last?.title == "tries again after a failure")
    }

    @Test(arguments: [
        ("func (s *Store) Find(id string) error {", "Find"),
        ("pub async fn send<T>(job: T) -> Result<()> {", "send"),
        ("    async markWaiting(id: string) {", "markWaiting"),
        ("def try_again(self):", "try_again"),
        ("public static void main(String[] args) {", "main"),
        ("@MainActor public final class ReviewDesk {", "ReviewDesk"),
        ("extension Reader {", "Reader"),
        ("static int count(int a) {", "count"),
    ])
    func knowsDeclarations(line: String, name: String) {
        #expect(Outline(of: file(["+" + line, "+  x"], context: "")).entries.map(\.title) == [name])
    }

    @Test(arguments: ["if (a) {", "for (const a of b) {", "} else if (x) {", "return send(a, {", "while (true) {", "store.each((a) => {", "// a class of its own"])
    func knowsWhatIsNone(line: String) {
        #expect(Outline(of: file(["+" + line, "+  x"], context: "")).entries.first?.isNamed == false)
    }

    private func file(_ lines: [String], context: String) -> ChangedFile {
        let old = lines.count { !$0.hasPrefix("+") }, new = lines.count { !$0.hasPrefix("-") }
        let patch = "@@ -\(old == 0 ? 0 : 1),\(old) +1,\(new) @@\(context)\n" + lines.joined(separator: "\n")
        return ChangedFile(path: "a.ts", additions: 1, deletions: 0, content: .hunks(UnifiedPatch.hunks(in: patch) ?? []))
    }
}
