# Working on revbud

One Swift package that knows about reviews (`Core/`) and three apps that show them (`Apps/Mac`, `Apps/Phone`, `Apps/Pad`). [docs/architecture.md](docs/architecture.md) has the map and the reasons.

## Where code goes

Ask what the code is about before asking what kind of code it is.

1. `Core/Sources/<Domain>/Domain/`: values and rules. Imports Foundation and other domains, nothing else.
2. `Core/Sources/<Domain>/Application/`: what a person can do with them, and the protocols for what that needs from outside.
3. `Core/Sources/Infrastructure/<Adapter>/`: one folder for each thing outside, implementing one of those protocols.
4. `Core/Sources/DesignSystem/`: how a review looks and is worded in every app: colours, brackets, numbers, labels. Never a screen.
5. `Apps/<Platform>/<Activity>/`: screens, by what the person is doing (`Opening`, `Reading`, `Commenting`, `Prompting`).

A target may use another only if `Core/Package.swift` says so. Only an app's `RevbudApp.swift` may name `GitHub` or `Storage`. `LayeringTests` checks what the compiler can't.

Don't share a screen between apps, even when two look alike. Share the rule under it.

## How it should read

- Use the words people use: pull request, passage, comment, second pass. No managers, helpers or view models.
- State lives in two places: `ReviewDesk` (the open review, saved) and `Markup` (what is being marked right now, not saved).
- `pen` is only for the reviewer's marks and the main action. That action uses `.buttonStyle(.mainAction)`, once per screen. Every other control is neutral.
- Colours come from the palette by role, `.palette(\.raised)`. Never a literal colour in a view.
- Labels in windows are in sentence case. Mac menus are in Title Case.

## Building and testing

- `make test`, `make mac`, `make phone`, `make pad`, or `make -j3 apps`. Each app builds into its own folder under `build/`, so they can run together.
- New files need no project change: Xcode follows the folders.
- Tests sit in `Core/Tests/<Module>Tests` and use the pull request in `Fixtures`.
- GitHub allows 60 API requests an hour from one network without signing in, and opening a pull request takes one. When the apps say GitHub is limiting requests, wait; it is not a bug.
- `spikes/` holds experiments behind the research. Nothing in the apps depends on it.
