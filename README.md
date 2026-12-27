# revbud

Review a pull request, then hand every comment to your coding agent as one prompt.

Paste a pull request link, read the diff, mark lines and say what should change. revbud numbers your comments and turns them into one prompt to paste into Claude Code, Codex or whatever you use. When new commits arrive, the second pass shows what happened to the code under each comment.

Nothing is posted to GitHub, and public pull requests need no account. For private ones, connect GitHub in the Mac app’s settings.

## Three apps

| | How it is used |
|---|---|
| **Mac** | Keyboard and pointer. Files in as many panes as you like, with keys that follow Vim. Drag across lines, press `c`, write. |
| **iPad** | Pencil and touch. One file at a time, with a margin beside it for comments. |
| **iPhone** | One hand. Tap the first and last line, and write in a sheet. |

On the Mac:

- **Read** side by side or in one column, with syntax colours and the changed words marked. Mark files as viewed as you go.
- **Arrange** files in panes. ⌘D splits. Drag a file from the sidebar, or a pane by its top bar, and the others make room before you let go: at a side of a pane, along a whole side of the window, or in the place of another. Escape puts it back.
- **Hide** what you don't review: generated files, tests, docs, or any pattern written as in `.gitignore`. Right-click a file or folder to hide it in that project.
- **Find** a file with ⌘P, any command with ⌘K and text in the diff with ⌘F.
- **Make it yours** with 20 themes, your own accent, and the font you code in.

Press `?` to see every key. The first ones to know: `j` `k` move by line, `]c` `[c` by change, `J` `K` by file, `V` marks lines, `c` comments, `m` marks a file as viewed, `⌃w` commands panes.

The three apps share the same rules about pull requests, comments and prompts. They share no screens.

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
- Panes, search and filters on iPhone and iPad.
- A list of the pull requests waiting for you.
- The unchanged lines between hunks.
- Choosing your own keys.

## Docs

- [AGENTS.md](AGENTS.md): how to work on the code.
