import Foundation
import PullRequests
import Testing
@testable import Reading

struct EditorTests {
    @Test(arguments: [
        ("zed", "zed://file/Users/me/app/main.rs:12"),
        ("idea", "idea://open?file=/Users/me/app/main.rs&line=12"),
        ("txmt", "txmt://open?url=file:///Users/me/app/main.rs&line=12"),
    ])
    func linksToALine(id: String, link: String) throws {
        let editor = try #require(Editor.all.first { $0.id == id })
        #expect(editor.link(to: "/Users/me/app/main.rs", line: 12)?.absoluteString == link)
    }

    @Test func keepsNamesThatMeanSomethingInALink() throws {
        let editor = try #require(Editor.all.first { $0.id == "zed" })
        let link = editor.link(to: "/a b/[id]/what?#&.ts", line: 1)
        #expect(link?.absoluteString == "zed://file/a%20b/%5Bid%5D/what%3F%23%26.ts:1")
    }

    @Test func everyEditorHasAnAddressOfItsOwn() {
        #expect(Set(Editor.all.map(\.id)).count == Editor.all.count)
        #expect(Editor.all.allSatisfy { $0.link(to: "/a", line: 1) != nil && !$0.scheme.absoluteString.isEmpty })
    }

    @Test func aCommandGetsItsFileInQuotes() {
        let command = EditorCommand(" vim +{line} '{file}' \"{folder}\" ")
        #expect(command.isUsable)
        #expect(command.script.contains("\nvim +\"$line\" \"$file\" \"$folder\"\n"))
        #expect(!EditorCommand("vim").isUsable)
    }

    @Test(arguments: Terminal.all)
    func everyTerminalOpensNeovimAtTheLine(terminal: Terminal) {
        let script = terminal.neovim.script
        #expect(terminal.neovim.isUsable)
        #expect(["\"$file\"", "\"$line\"", "\"$folder\""].allSatisfy(script.contains))
        #expect(!script.contains("{") && !script.contains("+\"$line"))
    }

    @Test func aRemovedLineOpensAtTheNextOne() {
        let file = ChangedFile(path: "a.txt", additions: 1, deletions: 2, content: .hunks([
            Hunk(context: nil, lines: [
                .unchanged("a", old: 4, new: 4),
                .removed("b", old: 5),
                .added("c", new: 5),
                .removed("d", old: 6),
            ]),
        ]))
        #expect(file.newLine(at: .old(5)) == 5)
        #expect(file.newLine(at: .old(6)) == 5)
        #expect(file.newLine(at: .new(4)) == 4)
        #expect(file.newLine(at: nil) == 5)
    }
}

struct CheckoutsTests {
    @Test func remembersWhereAProjectIs() {
        var checkouts = Checkouts()
        checkouts["Acme/App"] = "/Users/me/app"
        let again = Checkouts(rawValue: checkouts.rawValue)
        #expect(again?.file("src/a.ts", of: "acme/app") == "/Users/me/app/src/a.ts")
        #expect(again?.file("../a.ts", of: "acme/app") == nil)
        #expect(again?.file("a.ts", of: "acme/other") == nil)
    }

    @Test(arguments: [
        ("git@github.com:Acme/App.git", true),
        ("https://github.com/acme/app", true),
        ("https://github.com/acme/app.git/", true),
        ("ssh://git@github.com/acme/app.git", true),
        ("https://github.com/acme/app-old.git", false),
        ("https://github.com/other/app.git", false),
    ])
    func knowsACheckout(address: String, isOne: Bool) {
        let config = "[core]\n\tbare = false\n[remote \"upstream\"]\n\turl = \(address)\n\tfetch = +refs/heads/*\n"
        #expect(Checkouts.isCheckout(config, of: "acme/app") == isOne)
    }
}
