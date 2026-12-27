import Foundation

/// Wherever an account comes from. It keeps what it needs to stay signed in to itself.
///
/// There are two ways in: a code typed in the browser, or a token the person made themselves,
/// for when their organization doesn't allow the first.
public protocol SignIn: Sendable {
    /// Whether signing in with a code is possible in this build.
    var offersCode: Bool { get }

    /// Where to make a token that can read the repositories of `owner`, and post reviews there if
    /// asked to.
    func tokenPage(for owner: String?, canPost: Bool) -> URL

    /// The connection from last time.
    func current() async -> Connection?
    func begin() async throws(SignInProblem) -> SignInCode
    /// Waits for the person to enter the code.
    func finish() async throws(SignInProblem) -> Connection
    func use(token: String) async throws(SignInProblem) -> Connection
    func signOut() async
}
