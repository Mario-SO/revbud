# Architecture

revbud is one domain with three interfaces. `Core` knows what a review is. Each app decides what reviewing feels like on its device.

```
          Apps/Mac      Apps/Phone      Apps/Pad
              └──────────────┼──────────────┘
                        DesignSystem
                             │
       Prompts ────────── Reviews          Appearance
              └──────────────┼──────────────┘
                        PullRequests
                             │ implemented by
                     GitHub  ·  Storage
```

Dependencies point at `PullRequests`, which depends on nothing. `GitHub` and `Storage` point there too: they implement protocols the domain owns, so the domain never hears of them.

## The domains

- **PullRequests** is what the author made: a pull request, its files, hunks and lines. `UnifiedDiff` reads a whole diff, `UnifiedPatch` reads the patch of one file, and `PullRequestLink` reads what people paste. `PullRequestSource` is the protocol for fetching one.
- **Reviews** is what the reviewer makes of it. A `Passage` is a run of lines, a `Comment` is words about a passage, and a `Review` keeps the comments in reading order, which is also how they are numbered. `SecondPass` compares a review with a newer revision. `ReviewDesk` is the review being worked on, and `Markup` is the selection or comment in progress. `ReviewLibrary` is the protocol for keeping reviews.
- **Prompts** turns a review into the text an agent gets. It is a pure function, so what you preview is what you copy.
- **Appearance** is palettes and the roles code can have. `SyntaxHighlighter` is the protocol for finding those roles.

`DesignSystem` is not a domain. It is what must be the same in every app: the bracket beside marked lines, the comment number, the main action's button, the wording.

## The rule, and what enforces it

| Rule | Enforced by |
|---|---|
| A module uses only the modules it declares | The compiler, from `Core/Package.swift` |
| `Domain/` imports only Foundation and other domains | `LayeringTests` |
| `Application/` adds only Observation | `LayeringTests` |
| Only `RevbudApp.swift` names an adapter | `LayeringTests` |

## Source tree

```
Core/
  Sources/
    PullRequests/    Domain, Application
    Reviews/         Domain, Application
    Prompts/         Domain
    Appearance/      Domain, Application, Resources/Palettes (one JSON file each)
    Infrastructure/  GitHub, Storage
    DesignSystem/
  Tests/             one folder per module, plus Fixtures and LayeringTests
Apps/
  Mac/               Opening, Reading, Commenting, Prompting, Settings, Window, Controls
  Phone/             Opening, Reading, Commenting, Prompting
  Pad/               Opening, Reading, Commenting, Prompting
  AppIcon.icon       the one icon all three use, made in Icon Composer
Config/              build settings; the Xcode project itself holds almost none
docs/research/       the reports behind the open decisions
spikes/              the experiments behind the reports
```

## Decisions

**The three apps share no screens.** The same act is different on each device. Marking lines is a drag with a pointer, a stroke with a Pencil and two taps with a thumb. A comment is written under its lines on the Mac, in a margin on the iPad and in a sheet on the iPhone. A shared screen would be full of conditions, and every change for one device would risk the other two. What they share is below the screens, where the rules really are the same.

**Three app targets, for now.** It keeps each app simple while the interfaces are taking shape. In the App Store it would mean separate listings for iPhone and iPad, and Apple doesn't merge listings later. The research recommends one iOS app that holds both interfaces, plus the Mac app under the same listing. This has to be settled before the first upload, and not sooner.

**The Mac window is one surface.** There is no title bar. The sidebar lies on the window itself, and the diff is a pane floating on it with the same 8-point margin all around. The window's own buttons sit in the sidebar's top row and appear when the pointer is near. `Apps/Mac/Window` owns all of this. `surface` is the colour under everything, `background` is behind code and `raised` is what is lifted off either.

**`pen` means "yours".** It is non-photo blue, the pencil editors mark proofs with. It appears on the reviewer's marks and on the one action that moves the review forward. Used anywhere else, it would stop pointing at anything.

**The second pass reports and doesn't judge.** Code that changed may still be wrong, so revbud says "Code changed", "Not changed" or "Check by hand" and never "Fixed".

**Nothing goes to GitHub.** revbud only reads. The prompt leaves through the clipboard or the share sheet, when the person says so.

**Files come from the diff, not from the API.** Without signing in, GitHub allows 60 API requests an hour from one network. So the API is asked once, for the title and the two commits, and the files are read from `github.com/…/compare/<base>...<head>.diff`, which doesn't count. That address names both commits, so a push can't land between the two requests. GitHub doesn't promise it, so the diff is used only when its files and lines add up to what the API said. Otherwise revbud asks the API for the file list.

**Reviews are JSON files, for now.** They are easy to inspect while the model still moves. The research recommends GRDB before the first release, for migrations and for history across revisions. Only the `Storage` adapter would change.

**The diff is a SwiftUI lazy stack, for now.** The research recommends `NSTableView` on the Mac and `UICollectionView` on iPhone and iPad for very large diffs. The list is confined to one view in each app (`DiffView`, `FileScreen`, `FileView`), so it can be replaced there.

**Highlighting has a port and no adapter.** The research picks SwiftTreeSitter 0.10.0 with grammars kept in this repository. Until then every line is drawn in the palette's `text`.
