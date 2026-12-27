import Foundation
import Reading
import Testing

struct HiddenPathsTests {
    private var hidden = HiddenPaths()

    @Test mutating func hidesOnlyInItsRepository() {
        hidden.hide("src/api/", in: "acme/relay")

        #expect(hidden.reason(for: "src/api/a.ts", in: "Acme/Relay") == "src/api/")
        #expect(hidden.reason(for: "src/api/a.ts", in: "acme/other") == nil)
    }

    @Test mutating func tellsAFolderFromAFile() {
        hidden.hide("src/api/", in: "acme/relay")
        hidden.hide("src/a.ts", in: "acme/relay")

        #expect(hidden.reason(for: "src/api/deep/a.ts", in: "acme/relay") == "src/api/")
        #expect(hidden.reason(for: "src/api/", in: "acme/relay") == "src/api/")
        #expect(hidden.reason(for: "src/api", in: "acme/relay") == nil)
        #expect(hidden.reason(for: "src/api.ts", in: "acme/relay") == nil)
        #expect(hidden.reason(for: "src/a.ts", in: "acme/relay") == "src/a.ts")
        #expect(hidden.reason(for: "lib/src/a.ts", in: "acme/relay") == nil)
    }

    @Test mutating func bringsPathsBack() {
        hidden.hide("b/", in: "acme/relay")
        hidden.hide("a.ts", in: "acme/relay")
        #expect(hidden["acme/relay"] == ["a.ts", "b/"])

        hidden.stopHiding("b/", in: "acme/relay")
        hidden.stopHiding("a.ts", in: "acme/relay")
        #expect(hidden.repositories.isEmpty)
    }

    @Test mutating func opensFiltersSavedBeforeThereWereHiddenPaths() throws {
        let saved = Data(#"{"hiddenKinds":["generated"],"hiddenPatterns":["*.snap"]}"#.utf8)
        let filter = try JSONDecoder().decode(FileFilter.self, from: saved)
        #expect(filter == FileFilter(hiddenKinds: [.generated], hiddenPatterns: ["*.snap"]))
    }
}
