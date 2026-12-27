# revbud

Review a pull request, then hand every comment to your coding agent as one prompt.

Paste a pull request link, read the diff, mark lines and say what should change. revbud numbers your comments and turns them into one prompt to paste into Claude Code, Codex or whatever you use. When new commits arrive, the second pass shows what happened to the code under each comment.

Nothing is posted to GitHub, and public pull requests need no account.

## Three apps

| | How it is used |
|---|---|
| **Mac** | Keyboard and pointer. The whole diff scrolls in one pane. Drag across lines, press C, write. |
| **iPad** | Pencil and touch. One file at a time, with a margin beside it for comments. |
| **iPhone** | One hand. Tap the first and last line, and write in a sheet. |

They share the same rules about pull requests, comments and prompts. They share no screens.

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
```

## Not built yet

- Syntax colours. The palettes and the place to plug in a highlighter exist.
- Private repositories, which need a GitHub sign-in.
- Split view, changes marked word by word, search, and marking a file as viewed.

## Docs

- [Architecture](docs/architecture.md): the map, the rules and why they are the way they are.
- [Code view and highlighting](docs/research/01-code-view-and-highlighting.md), [platform and GitHub](docs/research/02-platform-and-github.md): the research behind the open decisions.
- [AGENTS.md](AGENTS.md): how to work on the code.
