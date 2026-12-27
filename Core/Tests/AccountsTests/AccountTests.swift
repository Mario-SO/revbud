import Accounts
import Foundation
import Testing

@MainActor
struct AccountTests {
    private let code = SignInCode("WDJB-MJHT", page: URL(string: "https://github.com/login/device")!)

    @Test func showsTheCodeThenWhoSignedIn() async {
        let signIn = StubbedSignIn(code: .success(code))
        let account = Account(signIn: signIn)

        account.connect()
        #expect(account.status == .starting)
        while account.status == .starting { await Task.yield() }
        #expect(account.status == .waiting(for: code))

        await signIn.answer(.success(ines))
        await account.finishConnecting()
        #expect(account.status == .signedIn(ines))
    }

    @Test func explainsARefusal() async {
        let signIn = StubbedSignIn(code: .success(code))
        let account = Account(signIn: signIn)

        await signIn.answer(.failure(.refused))
        account.connect()
        await account.finishConnecting()

        #expect(account.status == .signedOut)
        #expect(account.problem == .refused)
    }

    @Test func staysSignedOutAfterCancelling() async {
        let signIn = StubbedSignIn(code: .success(code))
        let account = Account(signIn: signIn)

        account.connect()
        while account.status == .starting { await Task.yield() }
        account.cancel()
        await signIn.answer(.success(ines))
        for _ in 1...20 { await Task.yield() }

        #expect(account.status == .signedOut)
        #expect(account.problem == nil)
    }

    @Test func connectsWithATokenInstead() async {
        let account = Account(signIn: StubbedSignIn(code: .failure(.refused)))

        account.connect(withToken: "bad")
        await account.finishConnecting()
        #expect(account.problem == .tokenRefused)

        account.connect(withToken: "good")
        await account.finishConnecting()
        #expect(account.status == .signedIn(ines))
        #expect(account.problem == nil)
    }

    @Test func aBadTokenLeavesTheOldOneInPlace() async {
        let account = Account(signIn: StubbedSignIn(code: .failure(.refused), connection: ines))

        account.connect(withToken: "bad")
        await account.finishConnecting()
        #expect(account.problem == .tokenRefused)
        #expect(account.status == .signedIn(ines))
    }

    @Test func remembersAndForgetsWhoSignedIn() async {
        let account = Account(signIn: StubbedSignIn(code: .success(code), connection: ines))

        await account.resume()
        #expect(account.status == .signedIn(ines))

        await account.disconnect()
        await account.resume()
        #expect(account.status == .signedOut)
    }
}

private let ines = Connection(name: "ines", accessPage: URL(string: "https://github.com/apps/revbud")!)

private actor StubbedSignIn: SignIn {
    nonisolated let offersCode = true
    private let code: Result<SignInCode, SignInProblem>
    private var connection: Connection?
    private var outcome: Result<Connection, SignInProblem>?

    init(code: Result<SignInCode, SignInProblem>, connection: Connection? = nil) {
        self.code = code
        self.connection = connection
    }

    nonisolated func tokenPage(for owner: String?, canPost: Bool) -> URL { URL(string: "https://github.com/settings")! }
    func answer(_ outcome: Result<Connection, SignInProblem>) { self.outcome = outcome }
    func current() -> Connection? { connection }
    func begin() throws(SignInProblem) -> SignInCode { try code.get() }
    func signOut() { connection = nil }

    func use(token: String) throws(SignInProblem) -> Connection {
        guard token == "good" else { throw .tokenRefused }
        return ines
    }

    func finish() async throws(SignInProblem) -> Connection {
        while outcome == nil { await Task.yield() }
        return try outcome!.get()
    }
}
