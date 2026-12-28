import PullRequests
import Reviews

/// A small pull request that comes with the app, for the tour. It has one real mistake.
nonisolated enum SamplePullRequest {
    static let link = PullRequestLink(owner: "acme", repository: "relay", number: 482)

    /// The loop that never gives up, which is the mistake.
    static let loopPath = "src/deliver.ts"
    static let loop = 9...13
    static let comment = "This never gives up. Stop after five tries, and wait longer each time."

    static let pullRequest = PullRequest(
        link: link,
        title: "Try failed deliveries again",
        author: "ines",
        base: Branch(name: "main", revision: Revision("4339681")),
        head: Branch(name: "retry-deliveries", revision: Revision("ae316e2")),
        files: UnifiedDiff.files(in: diff) ?? [],
        state: .open
    )

    /// Every line of each file, so there is nothing more to fetch.
    private static let diff = """
        diff --git a/src/deliver.ts b/src/deliver.ts
        --- a/src/deliver.ts
        +++ b/src/deliver.ts
        @@ -1,11 +1,15 @@
         import { send } from "./http"
         import { store } from "./store"
        +import { wait } from "./wait"
        \u{20}
         export type Job = { id: string; url: string; payload: unknown }
        \u{20}
         export async function deliver(job: Job) {
           const body = JSON.stringify(job.payload)
        -  const response = await send(job.url, body)
        -  if (!response.ok) throw new Error("Not delivered")
        +  while (true) {
        +    const response = await send(job.url, body)
        +    if (response.ok) break
        +    await wait(1000)
        +  }
           await store.markDelivered(job.id)
         }
        diff --git a/src/wait.ts b/src/wait.ts
        new file mode 100644
        --- /dev/null
        +++ b/src/wait.ts
        @@ -0,0 +1,4 @@
        +/** Resolves after some milliseconds. */
        +export function wait(ms: number) {
        +  return new Promise((done) => setTimeout(done, ms))
        +}
        diff --git a/test/deliver.test.ts b/test/deliver.test.ts
        --- a/test/deliver.test.ts
        +++ b/test/deliver.test.ts
        @@ -1,8 +1,14 @@
         import { deliver } from "../src/deliver"
         import { answers, job, sent } from "./helpers"
        \u{20}
         test("sends the payload", async () => {
           answers(200)
           await deliver(job)
           expect(sent()).toEqual([job.payload])
         })
        +
        +test("tries again after a failure", async () => {
        +  answers(503, 200)
        +  await deliver(job)
        +  expect(sent()).toHaveLength(2)
        +})
        """
}

/// Answers with the sample, and with nothing else.
struct SampleSource: PullRequestSource {
    func pullRequest(at link: PullRequestLink) async throws(PullRequestProblem) -> PullRequest { SamplePullRequest.pullRequest }

    func text(of path: String, in pullRequest: PullRequest) async throws(PullRequestProblem) -> String? { nil }

    func conversation(on pullRequest: PullRequest) async throws(PullRequestProblem) -> Conversation { throw .notFound }
}

/// Keeps nothing, so the tour leaves no trace among the person's own reviews.
struct ForgetfulLibrary: ReviewLibrary {
    func reviews() async -> [RecentReview] { [] }
    func review(_ id: Review.ID) async -> Review? { nil }
    func save(_ review: Review) async throws {}
    func remove(_ id: Review.ID) async throws {}
}
