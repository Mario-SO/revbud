import PullRequests

/// What a file is for, as far as deciding whether to read it goes.
public enum FileKind: String, Codable, CaseIterable, Sendable {
    /// Written by a tool: lockfiles, build output, generated clients, snapshots.
    case generated
    case test
    case documentation
}

extension FileKind {
    /// How many files there are of each kind. Kinds without files are left out.
    public static func counts(in files: [ChangedFile]) -> [FileKind: Int] {
        files.reduce(into: [:]) { counts, file in
            if let kind = file.kind { counts[kind, default: 0] += 1 }
        }
    }
}

extension ChangedFile {
    /// Nil for the code itself. Being wrong here hides a file someone should have read, so
    /// whatever could be either is taken for code.
    public var kind: FileKind? {
        let path = PathParts(path)

        return if path.isGenerated || saysItIsGenerated {
            .generated
        } else if path.isTest {
            .test
        } else if path.isDocumentation {
            .documentation
        } else {
            nil
        }
    }

    /// Whether a comment at the top says a tool wrote the file. The diff has to show the top:
    /// further down, the same words are more likely to be in the source of such a tool.
    private var saysItIsGenerated: Bool {
        guard let hunk = hunks.first else { return false }

        return hunk.lines.prefix(30).contains { line in
            guard (line.newNumber ?? line.oldNumber ?? .max) <= 30 else { return false }
            let text = line.text.drop(while: \.isWhitespace).prefix(200)
            guard commentMarkers.contains(where: text.hasPrefix) else { return false }
            let words = text.lowercased()
            guard words.contains("generated") else { return false }

            return words.contains("@generated")
                || words.contains("do not edit") || words.contains("do not modify")
                || words.contains("file is auto") || words.contains("file was auto")
        }
    }
}

private let commentMarkers = ["//", "#", "/*", "*", "--", "<!--", ";", "\"\"\"", "%", "(*", "{-"]

// MARK: - What a path gives away

/// A path taken apart once, since every rule looks at the same parts.
private struct PathParts {
    let folders: [Substring]
    let name: String
    /// In lower case, like the rest below.
    let lowercasedName: String
    let lowercasedFolders: [String]
    let fileExtension: Substring
    /// The name up to its last dot, as it was written.
    let stem: Substring

    init(_ path: String) {
        var parts = path.split(separator: "/")
        name = parts.popLast().map(String.init) ?? ""
        folders = parts
        lowercasedName = name.lowercased()
        lowercasedFolders = parts.map { $0.lowercased() }

        let dot = lowercasedName.lastIndex(of: ".") ?? lowercasedName.endIndex
        fileExtension = lowercasedName[dot...].dropFirst()
        stem = name[..<(name.lastIndex(of: ".") ?? name.endIndex)]
    }

    private var isData: Bool { ["json", "yaml", "yml", "toml", "xml", "txt", "md", "mdx"].contains(fileExtension) }

    // MARK: Generated

    var isGenerated: Bool {
        lockfiles.contains(lowercasedName)
            || generatedEndings.contains(where: lowercasedName.hasSuffix)
            || lowercasedName.contains(".generated.")
            || lowercasedName.contains(".gen.")
            || lowercasedName.hasPrefix("zz_generated")
            || lowercasedFolders.contains(where: generatedFolders.contains)
            || isBuildOutput
            || isVendored
            || isSourceMap
    }

    /// People also keep their build scripts in `build/`, so what is inside has to look built.
    private var isBuildOutput: Bool {
        guard let index = lowercasedFolders.lastIndex(of: "build") else { return false }
        let next = lowercasedFolders.dropFirst(index + 1).first ?? lowercasedName
        return buildOutput.contains(next)
    }

    /// A shop's `src/vendor/` is about its suppliers. Copied code is at the top, among the files
    /// a web server hands out, or below the host it came from.
    private var isVendored: Bool {
        guard let index = lowercasedFolders.firstIndex(of: "vendor") else { return false }
        return index == 0
            || ["public", "static", "assets", "javascripts", "stylesheets"].contains(lowercasedFolders[index - 1])
            || lowercasedFolders.dropFirst(index + 1).first?.contains(".") == true
    }

    /// `app.js.map`, and not the `level1.map` of a game.
    private var isSourceMap: Bool {
        fileExtension == "map" && [".js", ".mjs", ".cjs", ".css", ".ts"].contains(where: lowercasedName.dropLast(4).hasSuffix)
    }

    // MARK: Tests

    var isTest: Bool {
        if testMarks.contains(where: lowercasedName.contains) { return true }
        if lowercasedFolders.contains(where: testFolders.contains) { return true }
        if folders.contains(where: { $0.hasSuffix("Tests") || $0 == "androidTest" }) { return true }
        // `spec/` is for tests in Ruby, and for API descriptions everywhere else.
        if !isData, lowercasedFolders.contains(where: ["spec", "specs"].contains) { return true }
        return isNamedLikeATest
    }

    private var isNamedLikeATest: Bool {
        let stem = stem.lowercased()

        return switch fileExtension {
        case "swift", "java", "kt", "cs", "scala", "groovy", "php", "m", "mm", "fs", "hs":
            // With its capital, which `Contest` and `Latest` don't have.
            ["Test", "Tests", "TestCase", "Spec"].contains(where: self.stem.hasSuffix)
        case "py":
            stem.hasPrefix("test_") || stem.hasSuffix("_test") || ["conftest", "tests"].contains(stem)
        case "go", "rs", "dart", "exs", "ex", "rb", "c", "cc", "cpp", "clj", "lua", "jl", "erl":
            ["_test", "_tests", "_spec", "_unittest"].contains(where: stem.hasSuffix)
                || stem.hasPrefix("test_") || stem == "tests"
        default:
            false
        }
    }

    // MARK: Documentation

    var isDocumentation: Bool {
        if ["md", "mdx", "markdown", "rst", "adoc", "asciidoc"].contains(fileExtension) { return true }
        if fileExtension.isEmpty || fileExtension == "txt",
           documents.contains(where: { stem.lowercased() == $0 || stem.lowercased().hasPrefix($0 + "-") }) { return true }
        // Everything in the repository's own `docs/`. Deeper down it may be a page of the app.
        return lowercasedFolders.first.map(["docs", "doc", "documentation"].contains) == true
    }
}

private let lockfiles: Set = [
    "package-lock.json", "npm-shrinkwrap.json", "yarn.lock", "pnpm-lock.yaml", "bun.lock", "bun.lockb", "deno.lock",
    "cargo.lock", "go.sum", "go.work.sum",
    "gemfile.lock", "composer.lock", "symfony.lock",
    "poetry.lock", "pdm.lock", "uv.lock", "pipfile.lock", "pixi.lock", "conda-lock.yml", "pylock.toml",
    "package.resolved", "podfile.lock", "cartfile.resolved", "project.pbxproj",
    "pubspec.lock", "mix.lock", "rebar.lock", "shard.lock", "stack.yaml.lock", "cabal.project.freeze", "renv.lock",
    "gradle.lockfile", "buildscript-gradle.lockfile", "packages.lock.json", "paket.lock", "conan.lock",
    "flake.lock", "chart.lock", ".terraform.lock.hcl", "module.bazel.lock",
]

private let generatedFolders: Set = [
    "dist", "node_modules", "generated", "__generated__", "__snapshots__", "pods", "deriveddata", ".yarn",
]

private let buildOutput: Set = [
    "static", "assets", "dist", "js", "css", "esm", "cjs", "classes", "intermediates", "outputs", "libs", "reports",
    "index.html", "index.js", "index.css", "main.js", "bundle.js", "asset-manifest.json",
]

private let generatedEndings = [
    ".min.js", ".min.mjs", ".min.css", ".snap", ".ambr", ".tsbuildinfo",
    ".g.dart", ".freezed.dart", ".gr.dart", ".mocks.dart",
    ".pb.go", ".pb.gw.go", ".pb.cc", ".pb.h", ".pb.swift", ".grpc.swift",
    "_pb2.py", "_pb2.pyi", "_pb2_grpc.py", "_pb.js", "_pb.ts", "_pb.d.ts",
    "_generated.go", "_generated.rs", "_gen.go", ".designer.cs", ".g.cs", ".g.i.cs",
]

private let testMarks = [".test.", ".tests.", ".spec.", ".e2e.", ".e2e-spec.", ".cy."]

private let testFolders: Set = [
    "test", "tests", "__tests__", "e2e", "cypress", "testdata",
    "fixtures", "__fixtures__", "mocks", "__mocks__",
]

private let documents = [
    "license", "licence", "copying", "notice", "readme", "changelog", "changes", "history",
    "authors", "contributors", "contributing", "code_of_conduct",
]
