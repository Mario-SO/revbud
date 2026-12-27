import Foundation
import Reading

extension EditorCommand {
    struct Failed: Error {}

    /// Returns when the command is done, which for a terminal is when its window is there.
    func run(file: String, line: Int, folder: String) async throws {
        let shell = Process()
        shell.executableURL = URL(filePath: "/bin/sh")
        // What comes after the script are its name and its arguments.
        shell.arguments = ["-c", script, "revbud", file, String(line), folder]
        shell.standardInput = FileHandle.nullDevice

        let status = try await withCheckedThrowingContinuation { (done: CheckedContinuation<Int32, any Error>) in
            shell.terminationHandler = { done.resume(returning: $0.terminationStatus) }
            do {
                try shell.run()
            } catch {
                shell.terminationHandler = nil
                done.resume(throwing: error)
            }
        }
        guard status == 0 else { throw Failed() }
    }
}
