import Foundation
import Reading

extension RevbudCommand {
    /// The one that opens this copy of revbud.
    static let own = RevbudCommand(script: Bundle.main.url(forResource: "revbud", withExtension: "sh")?.path(percentEncoded: false) ?? "")

    /// Whether this copy of revbud runs from a disk image, or from where macOS put it for once.
    static var isPassing: Bool {
        let app = Bundle.main.bundleURL
        let isReadOnly = try? app.resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly
        return isPassing(app: app.path(percentEncoded: false), isOnReadOnlyVolume: isReadOnly == true)
    }

    /// Where it stands on the disk right now.
    var standing: Standing { standing(in: Self.folder, of: Self.folders, found: Self.found) }

    func install() async -> Ending {
        await run(Self.install, at: Self.link(in: Self.folder), prompt: String(localized: "revbud wants to install its command for the terminal."))
    }

    func remove(at link: String) async -> Ending {
        await run(Self.remove, at: link, prompt: String(localized: "revbud wants to remove its command for the terminal."))
    }

    private static var folder: String {
        folder(of: folders, isWritable: FileManager.default.isWritableFile) ?? ""
    }

    private static func found(at path: String) -> Found {
        let files = FileManager.default
        if let target = try? files.destinationOfSymbolicLink(atPath: path) { return .link(to: target) }
        return files.fileExists(atPath: path) ? .somethingElse : .nothing
    }

    /// Only a folder that isn't the person's own takes a password, which macOS asks for.
    private func run(_ script: String, at link: String, prompt: String) async -> Ending {
        let process = Process(), complaint = Pipe()
        if FileManager.default.isWritableFile(atPath: (link as NSString).deletingLastPathComponent) {
            process.executableURL = URL(filePath: "/bin/sh")
            process.arguments = ["-c", script, "revbud", link, self.script]
        } else {
            process.executableURL = URL(filePath: "/usr/bin/osascript")
            process.arguments = ["-e", Self.asAdministrator, prompt, script, link, self.script]
        }
        process.standardInput = FileHandle.nullDevice
        process.standardError = complaint
        guard let status = try? await process.finished() else { return .failed }
        // A line or two, so the pipe never fills up while nobody reads it.
        let words = try? complaint.fileHandleForReading.readToEnd()
        return Self.ending(status: status, complaint: String(decoding: words ?? Data(), as: UTF8.self))
    }
}
