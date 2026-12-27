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

        guard try await shell.finished() == 0 else { throw Failed() }
    }
}
