# Working on revbud

One Swift package that knows about reviews (`Core/`) and three apps that show them (`Apps/Mac`, `Apps/Phone`, `Apps/Pad`). `website/` is revbud.app and `Release/` publishes the Mac app; each has a README. `docs/architecture.md` has the map and the reasons. It is kept out of the repository, so it is only there on some machines.

## Where code goes

Ask what the code is about before asking what kind of code it is.

1. `Core/Sources/<Domain>/Domain/`: values and rules. Imports Foundation and other domains, nothing else.
2. `Core/Sources/<Domain>/Application/`: what a person can do with them, and the protocols for what that needs from outside.
3. `Core/Sources/Infrastructure/<Adapter>/`: one folder for each thing outside, implementing one of those protocols.
4. `Core/Sources/DesignSystem/`: how a review looks and is worded in every app: colours, brackets, numbers, labels. Never a screen.
5. `Apps/<Platform>/<Activity>/`: screens, by what the person is doing (`Starting`, `Opening`, `Reading`, `Commenting`, `Prompting`, `Browsing`, `Discussing`, `Posting`, `Updating`).

A target may use another only if `Core/Package.swift` says so. Only an app's `RevbudApp.swift` may name `GitHub`, `Storage`, `Highlighting` or `Listening`. `LayeringTests` checks what the compiler can't.

Don't share a screen between apps, even when two look alike. Share the rule under it.

## How it should read

- Use the words people use: pull request, passage, comment, second pass. No managers, helpers or view models.
- State lives in three places: `ReviewDesk` (the open review, saved), `Reader` (panes, tabs, cursor, folds, search) and `Markup` (what is being marked right now). The last two are not saved.
- Whatever a key, a menu or the palette does goes through `ReadingSession.perform`. A new key goes in `KeyBinding.all` and a new menu shortcut in `WindowCommand.swift`, and every list of shortcuts follows.
- Nothing started from the keyboard is animated, but for the pages of the welcome tour, which people see once, and the sidebar, which moves the same 250 ms spring however it is shown or hidden. Pointer feedback takes less than 200 ms, but for the words that come out of `PostButton`, which have 280 ms because they go far. It all respects Reduce Motion.
- `pen` is only for the reviewer's marks and the main action. That action uses `.buttonStyle(.mainAction)`, once per screen. Every other control is neutral.
- Nothing is written to GitHub but by `ReadingSession.post`, and only when the person has just clicked or pressed the key for it (`PostButton`, ⌥⌘P or the button in `PostingPanel`, and on the iPhone `PostReviewButton` or the button in `PostingSheet`) while the setting for it is on. It never tries again by itself. Never post to a real pull request to test it.
- On the iPhone everything about the bar follows from its height (`BarPose`), and one `Glide` moves that height, so a finger can always catch it. Don't animate a part of it on its own.
- Colours come from the palette by role, `.palette(\.raised)`. Never a literal colour in a view.
- Labels in windows are in sentence case. Mac menus are in Title Case.

## Building and testing

- `make test`, `make mac`, `make phone`, `make pad`, or `make -j3 apps`. Each app builds into its own folder under `build/`, so they can run together.
- The website reads the themes, the keys and the sample pull request from the app's source. After changing those, run `bun run test && bun run build` in `website/`.
- New files need no project change: Xcode follows the folders.
- Tests sit in `Core/Tests/<Module>Tests` and use the pull request in `Fixtures`.
- GitHub allows 60 API requests an hour from one network without signing in, opening a pull request takes one, and reading its conversation about six. When the apps say GitHub is limiting requests, wait; it is not a bug.
