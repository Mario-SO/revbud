<div align="center">
  <a href="https://revbud.app"><img src="website/public/icon-256.webp" width="128" height="128" alt="revbud’s icon: a smiling face, half red with a minus for an eye, half green with a plus"></a>

  <h1>revbud</h1>

  <p><strong>Looks good to me. Except line 9.</strong></p>
  <p>Review a pull request, then post your comments to GitHub,<br>or hand them to your coding agent as one prompt.</p>

  <p>
    <a href="https://github.com/Mario-SO/revbud/tags"><img src="https://img.shields.io/github/v/tag/Mario-SO/revbud?sort=semver&amp;style=flat-square&amp;label=version&amp;color=0fa858" alt="Latest version"></a>
    <a href="https://revbud.app"><img src="https://img.shields.io/badge/macOS-27-1f2328?style=flat-square&amp;logo=apple&amp;logoColor=white" alt="macOS 27"></a>
    <a href="Core/Package.swift"><img src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&amp;logo=swift&amp;logoColor=white" alt="Swift 6"></a>
    <a href="LICENSE.md"><img src="https://img.shields.io/badge/license-PolyForm%20Shield-0969da?style=flat-square" alt="License: PolyForm Shield"></a>
  </p>

  <p>
    <a href="https://revbud.app/download/latest"><strong>Download for Mac</strong></a> ·
    <a href="https://revbud.app">Website</a> ·
    <a href="#build">Build it yourself</a>
  </p>
  <p><sub>Needs macOS 27 and Apple silicon.</sub></p>

  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/readme/comments-dark.webp">
    <img src=".github/readme/comments-light.webp" width="880" alt="A pull request open in revbud, with a numbered comment under a marked line and a button to copy the prompt">
  </picture>
</div>

## How it works

1. **Paste** a pull request link and read the diff.
2. **Mark** lines and say what should change. revbud numbers your comments.
3. **Send** them to GitHub, or copy one prompt for Claude Code, Codex or whatever you use.
4. **Look again** when new commits arrive. The second pass shows what happened to the code under each comment.

Public pull requests need no account. For private ones, connect GitHub in the Mac app’s settings. There is no server: the app talks to GitHub directly.

> [!NOTE]
> Nothing is posted to GitHub until you press the button or the key for it. You can turn posting off in Settings, so that revbud only reads.

## On the Mac

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/readme/panes-dark.webp">
    <img src=".github/readme/panes-light.webp" width="880" alt="Files of one pull request arranged side by side in panes">
  </picture>
</div>

### Read

- **Side by side or in one column**, with syntax colours and the changed words marked. Mark files as viewed as you go.
- **See more** than the changes: open the unchanged lines around them, or the whole file. Hide changes that are only whitespace.
- **Catch up** on the description, the checks and what others said, beside the diff and under the lines it is about.
- **Hide** what you don’t review: generated files, tests, docs, or any pattern written as in `.gitignore`. Right-click a file or folder to hide it in that project.

### Comment

- **Write** on lines, on a file or on the whole pull request. Drag across lines, press `c`, write.
- **Post** to GitHub with `⌥⌘P`, each comment under the lines it is about, and read on. Approve or request changes from the menu beside the button. It takes a token that may write to pull requests.

### Get around

- **Pick up** the pull requests waiting for your review, listed where you open one.
- **Find** a file with `⌘P`, any command with `⌘K` and text in the diff with `⌘F`.
- **Open a line in your editor** with `gf`: Zed, Cursor, VS Code, a JetBrains one, Neovim in your terminal, or a command of your own.

### Make it yours

- **Panes:** `⌘D` splits. Drag a file from the sidebar, or a pane by its top bar, and the others make room before you let go. Escape puts it back.
- **Tabs**, if you prefer them to one long scroll: Settings › Reading. Drag one along its row, to another pane, or to a side to split.
- **Sidebar:** hide it with `⌘/` and the code has the whole window. Point at the left edge to see it for a moment.
- **Looks:** 28 themes, your own accent, and the font you code in.

The first time it opens, a short tour lets you pick a theme, practise on a small pull request and connect GitHub. Help › Welcome Tour brings it back.

## Keys

They follow Vim. Press `?` in the app to see every one.

| Key | What it does |
|---|---|
| `j` `k` | Move by line |
| `]c` `[c` | Move by change |
| `]f` `[f` | Move by file |
| `J` `K` | Mark lines |
| `c` | Comment on them |
| `m` | Mark a file as viewed |
| `gf` | Open the line in your editor |
| `⌃w` | Command panes |

## From a terminal

Settings › Editor and terminal installs the `revbud` command.

```sh
revbud                  # the pull request of the branch you are on, found with gh
revbud 123              # pull request 123 of this repository
revbud owner/repo#123   # any other, or its link
```

It also tells revbud where that repository is, so `gf` can open its files.

## Three apps

| | How it is used |
|---|---|
| **Mac** | Keyboard and pointer. Files in as many panes as you like, with keys that follow Vim. |
| **iPad** | Pencil and touch. One file at a time, with a margin beside it for comments. |
| **iPhone** | One hand and your voice. Tap a statement and say what should change. One bar grows from a pill into the outline of the file and the map of them all. |

They share the same rules about pull requests, comments and prompts. They share no screens. The Mac app is the one you can download today.

<details>
<summary><strong>Not built yet</strong></summary>

- Connecting GitHub, the conversation and posting on iPad. The rules are in `Core`; only the screens are missing.
- Search and whole files on iPhone and iPad.
- Answering a thread that is already on GitHub.
- Choosing your own keys.

</details>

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

[AGENTS.md](AGENTS.md) says how to work on the code, [Release/README.md](Release/README.md) how to publish a version of the Mac app, and [website/README.md](website/README.md) is about revbud.app.

## License

The source is available under the [PolyForm Shield License 1.0.0](LICENSE.md). You may use, change and share revbud, also at work, but not to provide a product that competes with it, paid or free.

Highlight.js, the icons and other work by others keep their own licenses.
