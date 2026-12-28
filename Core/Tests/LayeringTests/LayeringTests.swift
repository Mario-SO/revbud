import Foundation
import Testing

/// The compiler stops a module from importing one it does not depend on. These rules cover what
/// it cannot see: folders inside a module, system frameworks, and the apps.
struct LayeringTests {
    private static let root = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// CoreGraphics is there for `CGRect`, which panes are measured with.
    @Test func domainKnowsNoFrameworkBeyondFoundation() throws {
        let allowed: Set = ["Foundation", "CoreGraphics", "PullRequests", "Reviews"]

        for file in try swiftFiles(in: "Core/Sources") where file.path.contains("/Domain/") {
            #expect(file.imports.subtracting(allowed).isEmpty, "\(file.path)")
        }
    }

    @Test func applicationAddsOnlyObservation() throws {
        let allowed: Set = ["Foundation", "Observation", "PullRequests"]

        for file in try swiftFiles(in: "Core/Sources") where file.path.contains("/Application/") {
            #expect(file.imports.subtracting(allowed).isEmpty, "\(file.path)")
        }
    }

    /// Only the file that puts an app together may name an adapter.
    @Test func screensDoNotKnowTheAdapters() throws {
        let adapters: Set = ["GitHub", "Storage", "Highlighting", "Listening"]

        for file in try swiftFiles(in: "Apps") where !file.path.hasSuffix("App.swift") {
            #expect(file.imports.isDisjoint(with: adapters), "\(file.path)")
        }
    }

    private func swiftFiles(in folder: String) throws -> [(path: String, imports: Set<String>)] {
        let files = FileManager.default.enumerator(at: Self.root.appending(path: folder), includingPropertiesForKeys: nil)
        let swift = (files?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
        try #require(!swift.isEmpty, "No Swift files in \(folder)")

        return try swift.map { file in
            let source = try String(contentsOf: file, encoding: .utf8)
            let imports = source.matches(of: /(?m)^\s*(?:@\w+\s+)*import\s+(\w+)/).map { String($0.1) }
            return (file.path(), Set(imports))
        }
    }
}
