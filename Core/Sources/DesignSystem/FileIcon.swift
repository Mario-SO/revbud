import PullRequests

/// Which picture stands for a file or a folder. The pictures are in each app; here is only what
/// they are called, such as `file/swift` and `folder/tests`.
public enum FileIconName {
    /// A whole name says the most (`package.json`), then the tool a settings file is for
    /// (`vite.config.ts`), then the longest ending with an icon (`d.ts` before `ts`).
    public static func file(at path: String) -> String {
        let name = path[(path.lastIndex(of: "/").map(path.index(after:)) ?? path.startIndex)...].lowercased()
        let parts = name.split(separator: ".", omittingEmptySubsequences: false).map(String.init)

        return "file/" + (icons.names[name] ?? icon(ofSettings: parts) ?? icon(ofText: parts) ?? icon(ofEnding: parts) ?? "document")
    }

    /// Folders joined into one row, `src/api`, look like the last of them.
    public static func folder(named name: String) -> String {
        let last = name.split(separator: "/").last.map { $0.lowercased() }
        return last.flatMap { icons.folders[$0] }.map { "folder/" + $0 } ?? "folder/plain"
    }

    /// `vite.config.ts`, `.eslintrc.json`, `Dockerfile.dev`, `tsconfig.build.json`.
    private static func icon(ofSettings parts: [String]) -> String? {
        if parts.count > 2, parts[1] == "config" { return icons.tools[parts[0]] }
        if parts.count > 1, parts[0].isEmpty {
            if parts[1].hasSuffix("rc") { return icons.tools[String(parts[1].dropLast(2))] }
            if parts[1].hasSuffix("ignore") { return icons.tools[String(parts[1].dropLast(6))] ?? "ignore" }
            if parts[1] == "env" { return "gear" }
        }
        return icons.families[parts[0]]
    }

    /// `LICENSE` and `LICENSE-MIT.txt` are licences, `license.rs` is code about them.
    private static func icon(ofText parts: [String]) -> String? {
        let isText = parts.count == 1 || ["txt", "md", "markdown", "rst", "adoc"].contains(parts.last)
        return isText ? icons.texts[parts[0]] : nil
    }

    private static func icon(ofEnding parts: [String]) -> String? {
        parts.indices.dropFirst().lazy
            .compactMap { icons.endings[parts[$0...].joined(separator: ".")] }
            .first
    }

    private static let icons = Icons()
}

/// Every icon beside what it is for, turned round once for looking up.
private struct Icons {
    let names = index([
        "bun": "bun.lock bun.lockb bunfig.toml",
        "claude": "claude.md",
        "cmake": "cmakelists.txt",
        "dart": "pubspec.yaml pubspec.lock",
        "deno": "deno.json deno.jsonc deno.lock",
        "docker-pink": "docker-compose.yml docker-compose.yaml compose.yml compose.yaml",
        "editorconfig": ".editorconfig",
        "elixir": "mix.lock",
        "firebase": "firebase.json firestore.rules",
        "gear": "makefile justfile procfile .tool-versions mise.toml",
        "git": ".gitignore .gitattributes .gitmodules .gitkeep .git-blame-ignore-revs",
        "github": "codeowners dependabot.yml",
        "gitlab": ".gitlab-ci.yml",
        "go": "go.mod go.sum go.work go.work.sum",
        "gradle": "gradlew gradlew.bat gradle.properties gradle.lockfile gradle-wrapper.properties",
        "jenkins": "jenkinsfile",
        "maven": "pom.xml mvnw mvnw.cmd",
        "nest": "nest-cli.json",
        "netlify": "netlify.toml",
        "nix": "flake.lock",
        "node": "package.json package-lock.json npm-shrinkwrap.json .nvmrc .node-version",
        "nx": "nx.json",
        "php": "composer.json composer.lock",
        "pnpm": "pnpm-lock.yaml pnpm-workspace.yaml",
        "python": "requirements.txt pyproject.toml pipfile pipfile.lock poetry.lock setup.cfg .python-version",
        "robot": "agents.md .cursorrules",
        "ruby": "gemfile gemfile.lock rakefile podfile podfile.lock fastfile .ruby-version",
        "rust": "cargo.toml cargo.lock rust-toolchain.toml",
        "swift": "package.resolved .swift-version",
        "terraform": ".terraform.lock.hcl",
        "turborepo": "turbo.json",
        "uv": "uv.lock uv.toml",
        "vercel": "vercel.json",
        "yarn": "yarn.lock .yarnrc.yml",
    ])

    /// What comes before `.config.ts`, or between the dot and `rc`.
    let tools = index([
        "astro": "astro", "babel": "babel", "biome": "biome", "browserslist": "browserslist", "cypress": "cypress",
        "docker": "docker", "drizzle": "drizzle", "eslint": "eslint", "jest": "jest", "next": "next", "npm": "npm",
        "nuxt": "nuxt", "postcss": "postcss", "prettier": "prettier", "prisma": "prisma", "renovate": "renovate",
        "stylelint": "stylelint", "svelte": "svelte", "swc": "swc", "tailwind": "tailwind", "vite": "vite",
        "vitest": "vitest", "webpack": "webpack", "yarn": "yarn",
    ])

    /// The name whatever follows it.
    let families = index([
        "biome": "biome", "docker": "dockerfile containerfile", "docker-pink": "docker-compose",
        "renovate": "renovate", "tsconfig": "tsconfig jsconfig", "webpack": "webpack",
    ])

    let texts = index(["license": "license licence copying notice", "readme": "readme"])

    let endings = index([
        "astro": "astro",
        "audio": "mp3 wav m4a aac flac ogg aiff caf",
        "brackets-orange": "hbs handlebars mustache ejs",
        "brackets-purple": "css",
        "brackets-sky": "less",
        "brackets-yellow": "json jsonc json5 jsonl webmanifest xcstrings",
        "c": "c",
        "clojure": "clj cljs cljc edn",
        "cmake": "cmake",
        "code-orange": "html htm xhtml",
        "compressed": "zip gz tgz tar bz2 xz 7z rar jar dmg",
        "cplus": "cpp cc cxx hpp hh mm",
        "csharp": "cs csx",
        "csv": "csv tsv xls xlsx",
        "dart": "dart",
        "database": "sql sqlite sqlite3 db psql",
        "docker": "dockerfile",
        "elixir": "ex exs heex eex",
        "erlang": "erl hrl",
        "exe": "exe dll wasm so dylib",
        "font": "ttf otf woff woff2 eot",
        "fsharp": "fs fsx fsi",
        "gear": "toml ini cfg conf properties env xcconfig pbxproj entitlements editorconfig mk",
        "gif": "gif",
        "gradle": "gradle gradle.kts",
        "graphql": "graphql gql graphqls",
        "h": "h",
        "haskell": "hs cabal",
        "http": "http rest",
        "i18n": "strings stringsdict po pot arb xlf xliff",
        "image": "png jpg jpeg webp avif heic ico icns tiff bmp",
        "java": "java",
        "js": "js mjs cjs",
        "js-test": "test.js spec.js test.mjs spec.mjs test.cjs spec.cjs",
        "julia": "jl",
        "kotlin": "kt kts",
        "laravel": "blade.php",
        "liquid": "liquid",
        "lock": "lock pem crt key cer",
        "lua": "lua",
        "markdown": "md markdown rst adoc",
        "mdx": "mdx",
        "nix": "nix",
        "notebook": "ipynb",
        "ocaml": "ml mli",
        "patch": "patch diff",
        "pdf": "pdf",
        "perl": "pl pm",
        "php": "php",
        "prisma": "prisma",
        "proto": "proto",
        "pug": "pug",
        "python": "py pyi pyx",
        "r": "r rmd",
        "razor": "cshtml razor",
        "react": "jsx",
        "react-test": "test.tsx spec.tsx test.jsx spec.jsx",
        "react-ts": "tsx",
        "ruby": "rb erb rake gemspec podspec",
        "rust": "rs",
        "sass": "scss sass",
        "scala": "scala sc sbt",
        "shell": "sh bash zsh fish ps1 bat cmd",
        "solidity": "sol",
        "storybook": "stories.tsx stories.ts stories.jsx stories.js stories.mdx",
        "stylus": "styl",
        "svelte": "svelte",
        "svg": "svg",
        "swift": "swift",
        "terraform": "tf tfvars hcl",
        "tex": "tex bib",
        "text": "txt log",
        "ts": "ts mts cts",
        "ts-test": "test.ts spec.ts test.mts spec.mts",
        "ts-types": "d.ts d.mts d.cts",
        "twig": "twig j2 jinja njk",
        "video": "mp4 mov webm avi mkv",
        "visual-studio": "sln slnx csproj fsproj vbproj",
        "vue": "vue",
        "webgpu": "wgsl glsl metal hlsl",
        "xml": "xml plist xsd xsl storyboard xib rss",
        "yaml": "yml yaml",
        "zig": "zig zon",
    ])

    let folders = index([
        "android": "android",
        "api": "api",
        "app": "app apps",
        "assets": "assets resources static res public",
        "claude": ".claude",
        "client": "client web frontend",
        "components": "components",
        "config": "config configs settings",
        "core": "core kernel",
        "database": "db database data migrations",
        "docker": "docker .docker",
        "documents": "docs doc documentation",
        "github": ".github",
        "hooks": "hooks",
        "i18n": "i18n locales locale lang l10n translations",
        "images": "images img icons",
        "ios": "ios macos",
        "layout": "layouts layout ui views screens pages",
        "lock": "auth security",
        "middleware": "middleware middlewares",
        "models": "models model entities domain",
        "modules": "modules packages",
        "node-modules": "node_modules",
        "prisma": "prisma",
        "router": "router routes routing",
        "scripts": "scripts bin",
        "server": "server backend",
        "services": "services service",
        "shared": "shared common",
        "src": "src source sources",
        "styles": "styles css theme themes",
        "tests": "test tests __tests__ spec specs e2e cypress",
        "types": "types @types typings interfaces",
        "utils": "utils util lib libs helpers tools",
        "vscode": ".vscode",
    ])

    private static func index(_ icons: KeyValuePairs<String, String>) -> [String: String] {
        icons.reduce(into: [:]) { index, icon in
            for name in icon.value.split(separator: " ") { index[String(name)] = icon.key }
        }
    }
}
