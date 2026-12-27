import Foundation

extension Process {
    /// Runs it, and returns its status once it is done.
    func finished() async throws -> Int32 {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Int32, any Error>) in
            terminationHandler = { done.resume(returning: $0.terminationStatus) }
            do {
                try run()
            } catch {
                terminationHandler = nil
                done.resume(throwing: error)
            }
        }
    }
}
