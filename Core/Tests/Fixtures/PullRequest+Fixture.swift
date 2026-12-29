import PullRequests
import Reviews

extension PullRequest {
    /// "Retry failed webhook deliveries", small enough to read in a test.
    public static func fixture(
        at link: PullRequestLink = PullRequestLink(owner: "acme", repository: "relay", number: 482),
        revision: String = "7d1f0ac0000000000000000000000000000000aa",
        worker: String = workerPatch,
        retry: String = retryPatch
    ) -> PullRequest {
        PullRequest(
            link: link,
            title: "Retry failed webhook deliveries with backoff",
            author: "ines",
            base: Branch(name: "main", revision: Revision("1111111")),
            head: Branch(name: "retry-deliveries", revision: Revision(revision)),
            files: [
                .fixture("src/worker.rs", patch: worker),
                .fixture("src/retry.rs", patch: retry),
            ]
        )
    }

    /// In the same repository, with files that have no lines.
    public static func fixture(files: [String]) -> PullRequest {
        let relay = fixture()
        return PullRequest(
            link: relay.link, title: relay.title, author: relay.author, base: relay.base, head: relay.head,
            files: files.map { .fixture($0, patch: "") }
        )
    }

    public static let workerPatch = """
        @@ -10,4 +10,6 @@ impl Worker
         let body = job.body();
        -let res = self.send(body).await?;
        +let mut backoff = Backoff::new();
        +loop {
        +    let res = self.send(&body).await?;
         self.store.mark_delivered(job.id);
         Ok(())
        """

    public static let retryPatch = """
        @@ -0,0 +1,3 @@
        +pub fn next(&mut self) -> Duration {
        +    self.base * 2u32.pow(self.attempt)
        +}
        """
}

extension ChangedFile {
    public static func fixture(_ path: String, previousPath: String? = nil, patch: String) -> ChangedFile {
        let hunks = UnifiedPatch.hunks(in: patch)
        let lines = hunks?.flatMap(\.lines) ?? []

        return ChangedFile(
            path: path,
            previousPath: previousPath,
            additions: lines.count { $0.kind == .added },
            deletions: lines.count { $0.kind == .removed },
            content: hunks.map(ChangedFile.Content.hunks) ?? .unavailable
        )
    }
}

extension Review {
    /// Selects lines by position, the way a person would.
    public func passage(_ path: String, _ start: LinePosition, _ end: LinePosition? = nil) -> Passage {
        Passage(in: pullRequest.file(at: path)!, from: start, to: end ?? start)!
    }
}
