import DesignSystem
import Foundation
import Testing

struct FileIconTests {
    @Test(arguments: [
        ("src/main.swift", "swift"), ("a/package.json", "node"), ("a/other.json", "brackets-yellow"),
        ("a.ts", "ts"), ("a.d.ts", "ts-types"), ("a.test.ts", "ts-test"), ("Button.stories.tsx", "storybook"),
        ("Makefile", "gear"), ("Dockerfile", "docker"), ("Dockerfile.dev", "docker"), ("docker-compose.prod.yml", "docker-pink"),
        ("vite.config.ts", "vite"), ("app.config.ts", "ts"), (".eslintrc.json", "eslint"), (".prettierignore", "prettier"),
        (".npmignore", "npm"), (".fooignore", "ignore"), (".env.local", "gear"), ("tsconfig.build.json", "tsconfig"),
        ("LICENSE", "license"), ("README.md", "readme"), ("notes.md", "markdown"), ("a.PNG", "image"),
        ("what", "document"), ("a.unknown", "document"), ("", "document"),
    ])
    func picksTheMostTellingIcon(path: String, icon: String) {
        #expect(FileIconName.file(at: path) == "file/" + icon)
    }

    @Test(arguments: [("src", "src"), ("Core/Tests", "tests"), ("src/api", "api"), ("billing", "plain"), ("", "plain")])
    func picksFolderIcons(name: String, icon: String) {
        #expect(FileIconName.folder(named: name) == "folder/" + icon)
    }
}
