import Foundation
import Observation

/// The person's account: whether revbud is connected to it, and connecting it.
@MainActor
@Observable
public final class Account {
    public enum Status: Hashable {
        case signedOut
        case starting
        case waiting(for: SignInCode)
        case signedIn(Connection)
    }

    public private(set) var status: Status = .signedOut
    public private(set) var problem: SignInProblem?

    public var offersCode: Bool { signIn.offersCode }

    private let signIn: any SignIn
    private var attempt: Task<Void, Never>?

    public init(signIn: any SignIn) {
        self.signIn = signIn
    }

    /// Finds out who is signed in, which changes when a sign-in runs out.
    public func resume() async {
        guard attempt == nil else { return }
        let connection = await signIn.current()
        guard attempt == nil else { return }
        status = connection.map(Status.signedIn) ?? .signedOut
    }

    public func connect() {
        attempt { [signIn] () async throws(SignInProblem) in
            let code = try await signIn.begin()
            if !Task.isCancelled { self.status = .waiting(for: code) }
            return try await signIn.finish()
        }
    }

    public func connect(withToken token: String) {
        attempt { [signIn] () async throws(SignInProblem) in try await signIn.use(token: token) }
    }

    public func tokenPage(for owner: String?) -> URL { signIn.tokenPage(for: owner) }

    private func attempt(_ connect: @escaping () async throws(SignInProblem) -> Connection) {
        attempt?.cancel()
        problem = nil
        status = .starting

        attempt = Task {
            do throws(SignInProblem) {
                let connection = try await connect()
                guard !Task.isCancelled else { return }
                status = .signedIn(connection)
            } catch {
                guard !Task.isCancelled else { return }
                problem = error
                status = .signedOut
            }
            attempt = nil
        }
    }

    public func cancel() {
        attempt?.cancel()
        attempt = nil
        status = .signedOut
    }

    public func disconnect() async {
        cancel()
        problem = nil
        await signIn.signOut()
    }

    /// Waits until the attempt to connect has ended.
    public func finishConnecting() async {
        await attempt?.value
    }
}
