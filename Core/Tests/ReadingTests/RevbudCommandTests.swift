import Foundation
import Testing
@testable import Reading

struct RevbudCommandTests {
    private let command = RevbudCommand(script: "/Applications/revbud.app/Contents/Resources/revbud.sh")
    private let folders = ["/brew", "/local"]

    @Test func goesWhereNoPasswordIsNeeded() {
        #expect(RevbudCommand.folder(of: folders) { _ in true } == "/brew")
        #expect(RevbudCommand.folder(of: folders) { $0 == "/local" } == "/local")
        #expect(RevbudCommand.folder(of: folders) { _ in false } == "/local")
    }

    @Test(arguments: [
        ([:], .notInstalled),
        (["/brew/revbud": .link(to: "/Applications/revbud.app/Contents/Resources/revbud.sh")], .installed(at: "/brew/revbud")),
        (["/local/revbud": .link(to: "/Applications/revbud.app/Contents/Resources/revbud.sh")], .installed(at: "/local/revbud")),
        (["/brew/revbud": .link(to: "/Old/revbud.app/Contents/Resources/revbud.sh")], .pointsElsewhere(at: "/brew/revbud")),
        (["/brew/revbud": .link(to: "../Cellar/revbud/1.0/bin/revbud")], .taken(at: "/brew/revbud")),
        (["/brew/revbud": .somethingElse], .taken(at: "/brew/revbud")),
    ] as [([String: RevbudCommand.Found], RevbudCommand.Standing)])
    func knowsWhereItStands(disk: [String: RevbudCommand.Found], standing: RevbudCommand.Standing) {
        #expect(command.standing(in: "/brew", of: folders) { disk[$0] ?? .nothing } == standing)
    }

    @Test func aCopyThatWontStayIsNoPlaceToLinkTo() {
        #expect(RevbudCommand.isPassing(app: "/private/var/folders/x/AppTranslocation/1/d/revbud.app", isOnReadOnlyVolume: false))
        #expect(RevbudCommand.isPassing(app: "/Volumes/revbud/revbud.app", isOnReadOnlyVolume: true))
        #expect(!RevbudCommand.isPassing(app: "/Volumes/Work/revbud.app", isOnReadOnlyVolume: false))
    }

    @Test func saysHowItEnded() {
        #expect(RevbudCommand.ending(status: 0, complaint: "") == .done)
        #expect(RevbudCommand.ending(status: 73, complaint: "") == .taken)
        #expect(RevbudCommand.ending(status: 1, complaint: "0:9: execution error: The command exited with a non-zero status. (73)\n") == .taken)
        #expect(RevbudCommand.ending(status: 1, complaint: "0:9: execution error: User canceled. (-128)\n") == .cancelled)
        #expect(RevbudCommand.ending(status: 1, complaint: "ln: Read-only file system\n") == .failed)
    }

    #if os(macOS)
    /// Both ways of running it, but without the password.
    @Test(arguments: [false, true])
    func installsAndRemovesOnlyItsOwnLink(throughAppleScript: Bool) throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appending(path: "revbud \(UUID()) it's \"$HOME\" \\ `x`").path(percentEncoded: false)
        defer { try? files.removeItem(atPath: root) }
        let link = RevbudCommand.link(in: root + "/bin")
        let old = root + "/old.app/Contents/Resources/revbud.sh"
        let new = root + "/new.app/Contents/Resources/revbud.sh"
        func run(_ script: String, _ target: String) throws -> RevbudCommand.Ending {
            try Self.run(script, link, target, throughAppleScript: throughAppleScript)
        }

        #expect(try run(RevbudCommand.install, old) == .done)
        #expect(try run(RevbudCommand.install, new) == .done)
        #expect(try files.destinationOfSymbolicLink(atPath: link) == new)
        #expect(try run(RevbudCommand.remove, new) == .done)
        #expect(try files.contentsOfDirectory(atPath: root + "/bin").isEmpty)

        try files.createSymbolicLink(atPath: link, withDestinationPath: "/usr/bin/true")
        #expect(try run(RevbudCommand.install, new) == .taken)
        #expect(try run(RevbudCommand.remove, new) == .taken)
        #expect(try files.destinationOfSymbolicLink(atPath: link) == "/usr/bin/true")

        try files.removeItem(atPath: link)
        try "mine".write(toFile: link, atomically: true, encoding: .utf8)
        #expect(try run(RevbudCommand.install, new) == .taken)
        #expect(try run(RevbudCommand.remove, new) == .taken)
        #expect(try String(contentsOfFile: link, encoding: .utf8) == "mine")
    }

    private static func run(_ script: String, _ link: String, _ target: String, throughAppleScript: Bool) throws -> RevbudCommand.Ending {
        let process = Process(), complaint = Pipe()
        if throughAppleScript {
            let source = RevbudCommand.asAdministrator.replacingOccurrences(of: " with administrator privileges", with: "")
            process.executableURL = URL(filePath: "/usr/bin/osascript")
            process.arguments = ["-e", source, "It's \"revbud\"", script, link, target]
        } else {
            process.executableURL = URL(filePath: "/bin/sh")
            process.arguments = ["-c", script, "revbud", link, target]
        }
        process.standardError = complaint
        try process.run()
        let words = try complaint.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        return RevbudCommand.ending(status: process.terminationStatus, complaint: String(decoding: words, as: UTF8.self))
    }
    #endif
}
