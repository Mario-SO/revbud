# revbud

Review a pull request, then post your comments to GitHub, or hand them to your coding agent as one prompt.

Paste a pull request link, read the diff, mark lines and say what should change. revbud numbers your comments and turns them into one prompt to paste into Claude Code, Codex or whatever you use. When new commits arrive, the second pass shows what happened to the code under each comment.

Public pull requests need no account. For private ones, connect GitHub in the Mac app’s settings. Nothing is posted to GitHub until you press the button or the key for it, and you can turn posting off there so that revbud only reads.

The Mac app is at [revbud.app](https://revbud.app). It needs macOS 27 and Apple silicon.

## Three apps

| | How it is used |
|---|---|
| **Mac** | Keyboard and pointer. Files in as many panes as you like, with keys that follow Vim. Drag across lines, press `c`, write. |
| **iPad** | Pencil and touch. One file at a time, with a margin beside it for comments. |
| **iPhone** | One hand. Tap the first and last line, and write in a sheet. |

On the Mac:

- **Read** side by side or in one column, with syntax colours and the changed words marked. Mark files as viewed as you go.
- **See more** than the changes: open the unchanged lines around them, or the whole file. Hide changes that are only whitespace.
- **Catch up** on the description, the checks and what others said, beside the diff and under the lines it is about.
- **Comment** on lines, on a file or on the whole pull request.
- **Arrange** files in panes. ⌘D splits. Drag a file from the sidebar, or a pane by its top bar, and the others make room before you let go: at a side of a pane, along a whole side of the window, or in the place of another. Escape puts it back.
- **Use tabs** if you prefer them to one long scroll: Settings › Reading. Each file you open gets a tab, each pane has its own, and a tab can be dragged along its row, to another pane, or to a side to split.
- **Hide** what you don't review: generated files, tests, docs, or any pattern written as in `.gitignore`. Right-click a file or folder to hide it in that project.
- **Hide the sidebar** with ⌘/ and the code has the whole window. Point at the left edge to see it for a moment.
- **Find** a file with ⌘P, any command with ⌘K and text in the diff with ⌘F.
- **Pick up** the pull requests waiting for your review, listed where you open one.
- **Open a line in your editor** with `gf`: Zed, Cursor, VS Code, a JetBrains one, Neovim in your terminal, or a command of your own.
- **Post your comments** to GitHub with ⌥⌘P, each under the lines it is about, and read on. Approve or request changes from the menu beside the button. It takes a token that may write to pull requests.
- **Make it yours** with 28 themes, your own accent, and the font you code in.

The first time it opens, a short tour lets you pick a theme, practise on a small pull request and connect GitHub. Help › Welcome Tour brings it back.

Press `?` to see every key. The first ones to know: `j` `k` move by line, `]c` `[c` by change, `]f` `[f` by file, `J` `K` mark lines, `c` comments on them, `m` marks a file as viewed, `⌃w` commands panes.

The three apps share the same rules about pull requests, comments and prompts. They share no screens.

## From a terminal

Settings › Editor and terminal installs the `revbud` command.

```sh
revbud                  # the pull request of the branch you are on, found with gh
revbud 123              # pull request 123 of this repository
revbud owner/repo#123   # any other, or its link
```

It also tells revbud where that repository is, so `gf` can open its files.


## Build

Needs Xcode 27. There is nothing else to install.

```sh
make test          # everything in Core
make mac           # or: make phone, make pad
make -j3 apps      # all three at once
make open          # open the project in Xcode
```

The Mac app ends up in `build/mac/Build/Products/Debug/revbud.app`. To run on your own iPhone or iPad, create `Config/Local.xcconfig` with your team; Git ignores it:

```
DEVELOPMENT_TEAM = ABCDE12345
MAC_SIGN_IDENTITY = Apple Development
```

The second line is for the Mac app. Without it the Keychain asks about your GitHub sign-in after every build.

## Not built yet

- Connecting GitHub on iPhone and iPad. The sign-in is in `Core`; only the screens are missing.
- Panes, search, filters, whole files, the conversation and posting on iPhone and iPad.
- Answering a thread that is already on GitHub.
- Choosing your own keys.

## Docs

- [AGENTS.md](AGENTS.md): how to work on the code.
- [Release/README.md](Release/README.md): how to publish a version of the Mac app.
- [website/README.md](website/README.md): revbud.app.

## License

The source is available under the [PolyForm Shield License 1.0.0](LICENSE.md). You may use, change and share revbud, also at work, but not to provide a product that competes with it, paid or free.

Highlight.js, the icons and other work by others keep their own licenses.
