import PullRequests

/// Which language a file is written in, going by its name. The names are the ones highlight.js
/// uses. A language it lacks gets a close relative where that reads well.
enum Language {
    static func name(for file: ChangedFile) -> String? {
        let name = file.name.lowercased()

        if let language = byName[name] { return language }
        if name.hasSuffix(".blade.php") { return "xml" }
        if let language = file.fileExtension.flatMap({ byExtension[$0] }) { return language }

        // Code in a comment is often named by its language: "typescript" and not "ts".
        if let language = file.fileExtension, languages.contains(language) { return language }

        // Dockerfile.dev, .env.local
        return name.dropFirst().firstIndex(of: ".").flatMap { byName[String(name[..<$0])] }
    }

    private static let byName = inverted([
        "bash": ".env .profile",
        "cmake": "cmakelists.txt",
        "dockerfile": "dockerfile containerfile",
        "go": "go.mod go.work",
        "groovy": "jenkinsfile",
        "ini": "cargo.lock poetry.lock uv.lock pipfile",
        "json": "package.resolved composer.lock flake.lock pipfile.lock .babelrc .eslintrc .prettierrc .swcrc",
        "makefile": "makefile gnumakefile justfile",
        "nginx": "nginx.conf",
        "python": "tiltfile sconstruct",
        "ruby": "gemfile rakefile podfile fastfile appfile matchfile dangerfile brewfile vagrantfile guardfile",
        "yaml": "podfile.lock .clang-format .clang-tidy",
    ])

    private static let byExtension = inverted([
        "awk": "awk",
        "bash": "sh shell bash zsh fish ksh bats bashrc zshrc zprofile zshenv bash_profile env envrc",
        "c": "c",
        "clojure": "clj cljs cljc edn",
        "cmake": "cmake",
        "cpp": "h cpp cc cxx c++ hpp hh hxx h++ ipp tpp inl ino cu metal",
        "csharp": "cs csx",
        "css": "css pcss postcss",
        "dart": "dart",
        "diff": "diff patch",
        "django": "j2 jinja jinja2 njk",
        "dockerfile": "dockerfile containerfile",
        "dos": "bat cmd",
        "elixir": "ex exs",
        "elm": "elm",
        "erb": "erb eex",
        "erlang": "erl hrl",
        "fsharp": "fs fsi fsx",
        "gherkin": "feature",
        "glsl": "glsl vert frag geom comp tesc tese hlsl",
        "go": "go",
        "gradle": "gradle",
        "graphql": "graphql gql graphqls",
        "groovy": "groovy gvy jenkinsfile",
        "haml": "haml",
        "handlebars": "hbs handlebars mustache",
        "haskell": "hs",
        "ini": "ini toml cfg editorconfig npmrc gitconfig gitmodules tf tfvars hcl",
        "java": "java",
        "javascript": "js jsx mjs cjs es6",
        "json": "json jsonc json5 jsonl geojson webmanifest ipynb avsc xcstrings",
        "julia": "jl",
        "kotlin": "kt kts",
        "latex": "tex sty cls",
        "less": "less",
        "lisp": "lisp lsp cl el",
        "lua": "lua luau",
        "makefile": "mk mak make",
        "markdown": "md mdx markdown rmd",
        "nginx": "nginx",
        "nix": "nix",
        "objectivec": "m mm",
        "ocaml": "ml mli",
        "perl": "pl pm",
        "php": "php",
        "php-template": "phtml",
        "powershell": "ps1 psm1 psd1",
        "properties": "properties",
        "protobuf": "proto",
        "python": "py pyi pyw bzl bazel star",
        "r": "r",
        "ruby": "rb rake gemspec podspec ru",
        "rust": "rs",
        "scala": "scala sc sbt",
        "scheme": "scm ss rkt",
        "scss": "scss sass",
        "sql": "sql psql ddl",
        "stylus": "styl",
        "swift": "swift swiftinterface",
        "thrift": "thrift",
        "twig": "twig liquid",
        "typescript": "ts tsx mts cts",
        "vbnet": "vb",
        "verilog": "v sv svh vh",
        "vhdl": "vhd vhdl",
        "vim": "vim vimrc",
        "wasm": "wat wast",
        "xml": """
            xml html htm xhtml svg plist entitlements storyboard xib xcscheme xsd xsl xslt rss atom csproj fsproj \
            vbproj props targets config resx xaml vue svelte astro heex ejs cshtml razor
            """,
        "yaml": "yml yaml",
    ])

    private static let languages = Set(byExtension.values)

    private static func inverted(_ names: [String: String]) -> [String: String] {
        let pairs = names.flatMap { language, names in
            names.split(separator: " ").map { (String($0), language) }
        }
        return Dictionary(uniqueKeysWithValues: pairs)
    }
}
