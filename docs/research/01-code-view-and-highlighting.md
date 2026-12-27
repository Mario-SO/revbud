# Code view and highlighting — 27 December 2026

**Use SwiftTreeSitter 0.10.0 over tree-sitter 0.25.10, with 18 pinned C parsers and app-owned queries.** Keep syntax as immutable ranges and token names. Parse one complete blob per side on demand and query just the viewport plus a small margin. Use a view-based NSTableView on Mac and UICollectionView with a diffable data source on both mobile platforms. Draw code with Core Text. Use the native text controls for editing comments. Use Swift's CollectionDifference for bounded intraline edits.

**The architecture needs two independent coordinate systems.** GitHub's patch determines display rows and legal review anchors. The original blob for each side determines syntax and text offsets. Never parse a concatenation of hunks. Preserve raw line endings, index line starts once, and map each visible line to a UTF-16 range in its own blob. SwiftTreeSitter's [String parser](https://github.com/tree-sitter/swift-tree-sitter/blob/0.10.0/Sources/SwiftTreeSitter/Parser.swift) uses UTF-16LE. Its [cursor](https://github.com/tree-sitter/swift-tree-sitter/blob/0.10.0/Sources/SwiftTreeSitter/Query.swift) accepts NSRange. Do not mix those offsets with GitHub line numbers, UTF-8 bytes or Swift Character counts. If a blob is unavailable, show selectable plain patch text immediately.

## Evidence and decision table

Inspected release manifests and GitHub release dates on 27 December. Links point to the source at the release or to its release page. “Strict” means the tagged manifest enables StrictConcurrency, which can still be Swift 5 mode. “5.x” alone means a tools version with no strict opt-in found, not proof of failure. Only the spike dependencies were built in a Swift 6.4 client. Other platform assessments are from manifests and code. Size figures are local measurements or explicitly identified archive sizes. A dash means no comparable linked-size measurement. Static SwiftPM targets have no single installed size independent of client, linker and architecture.

|Option|Version|Licence|Last GitHub release|Verdict|Why, platforms, packaging and size|
|---|---|---|---|---|---|
|[SwiftTreeSitter](https://github.com/tree-sitter/swift-tree-sitter/blob/0.10.0/Package.swift)|0.10.0|BSD-3-Clause|2026-03-18|Pick|Mac + iOS SwiftPM, strict 5.9. Low-level Swift API, optional SwiftTreeSitterLayer for injections. Supply grammars and SCM. See combined sizes below.|
|[Tree-sitter C](https://github.com/tree-sitter/tree-sitter/releases/tag/v0.27.3)|0.27.3 upstream, [0.25.10 pinned](https://github.com/tree-sitter/tree-sitter/blob/v0.25.10/Package.swift)|MIT|2026-12-14, pin 2025-09-22|Use transitively|[0.27.3 tree](https://github.com/tree-sitter/tree-sitter/tree/v0.27.3) lacks root SwiftPM manifest. 0.25.10 supplies TreeSitter on both. C pointers require isolation. No grammars.|
|[Neon](https://github.com/slsrepo/Neon/tree/0.6.0)|0.6.0|BSD-3-Clause|2024-01-13|Skip|Mac + iOS SwiftPM. Strict on Neon, not every target. Text system invalidation and styling over SwiftTreeSitter, still needs languages. Little benefit for immutable rows. —|
|[CodeEditLanguages](https://github.com/CodeEditApp/CodeEditLanguages/releases/tag/0.1.20)|0.1.20 release, [0.1.21 tag](https://github.com/CodeEditApp/CodeEditLanguages/blob/0.1.21/Package.swift) 2025-06-11|No root licence found at release|2024-11-20|Reject|5.7, Mac SwiftPM, [Mac build](https://github.com/CodeEditApp/CodeEditLanguages/blob/0.1.20/build_framework.sh), no verified iOS slice. [34,388,755-byte zip](https://api.github.com/repos/CodeEditApp/CodeEditLanguages/contents?ref=0.1.20) plus query resources. Clarify redistribution first.|
|[HighlightSwift](https://github.com/appstefan/HighlightSwift/tree/v1.2.0)|1.2.0|MIT + bundled notices|2026-11-20|Skip|Both, strict 5.10. Sendable facade, JS actor, [main-actor HTML import](https://github.com/appstefan/HighlightSwift/blob/v1.2.0/Sources/HighlightSwift/Highlight/Highlight.swift). Bundled JS **11.12.0**, 327,381 bytes.|
|[highlight.js](https://github.com/highlightjs/highlight.js/releases/tag/11.13.0) in JavaScriptCore|11.13.0|BSD-3-Clause|2026-12-15|Comparator|Both via [system framework](https://developer.apple.com/documentation/javascriptcore) and local script resource, no SwiftPM wrapper required. Confine JSContext and values. [Common build](https://github.com/highlightjs/cdn-release/blob/11.13.0/build/highlight.min.js) 137,589 bytes, bundled JS language definitions, HTML output.|
|[Splash](https://github.com/JohnSundell/Splash/tree/0.16.0)|0.16.0|MIT|2021-06-14|Skip|5.4 SwiftPM, Mac documented, iOS library support unverified. Swift-oriented hand-written tokenizer, no SCM. —|
|[swift-syntax](https://github.com/swiftlang/swift-syntax/blob/604.0.0/Package.swift)|604.0.0|Apache-2.0 + Swift runtime exception|2026-09-15|Swift-only fallback|Both SwiftPM, declares Swift 5 and 6. SwiftParser + SwiftIDEUtils classification, compiled Swift grammar, no SCM. Adds a second pipeline. —|
|[TreeSitterLanguages](https://github.com/simonbs/TreeSitterLanguages/blob/0.1.10/Package.swift) / [Runestone](https://github.com/simonbs/Runestone/blob/0.5.2/Package.swift)|0.1.10 / 0.5.2|MIT wrappers, check individual assets|2024-02-14 / 2026-03-25|Skip|5.5 iOS SwiftPM, separate grammar, Queries and Runestone products. UIKit editor, no native Mac editor. Runestone pins 0.20.x runtime, incompatible with chosen graph. —|
|[STTextView](https://github.com/krzyzanowskim/STTextView/tree/2.4.1)|2.4.1|[GPLv3 or commercial](https://github.com/krzyzanowskim/STTextView/blob/2.4.1/LICENSE.md)|2026-09-08|Skip|5.9, Mac + iOS SwiftPM TextKit 2 editor. Separate highlighter required. Document model and licensing cost. —|
|[DifferenceKit](https://github.com/ra1028/DifferenceKit/tree/1.3.0)|1.3.0|Apache-2.0|2022-06-24|Skip|Both SwiftPM, Swift 4.2/5, Heckel staged collection updates. Move tracking adds no value to word emphasis. —|

The [current official binding list](https://github.com/tree-sitter/tree-sitter/blob/v0.27.3/docs/src/index.md#official) names tree-sitter/swift-tree-sitter. ChimeHQ/SwiftTreeSitter redirects there. The C product TreeSitter is distinct.

## Production dependency lock

```swift
.package(url: "https://github.com/tree-sitter/swift-tree-sitter", exact: "0.10.0"),
.package(url: "https://github.com/tree-sitter/tree-sitter", exact: "0.25.10")
```

Use `.product(name: "SwiftTreeSitter", package: "swift-tree-sitter")` and a local grammar registry. The explicit C constraint pins the binding's 0.25.x dependency. Keep HighlightSwift out of the app. It is in the spike for compatibility checks. For each URL below vendor the tagged generated sources into isolated SwiftPM C targets with private src headers, scanner.c where present, shared relative includes and one small public header declaring the language function. Keep licences and hashes with sources. Copy reviewed queries as resources of the registry Swift target using Bundle.module. Never fetch executable grammars at runtime.

The table gives the upstream product names for identification. **Do not add all remote manifests directly.** Compare [TypeScript](https://github.com/tree-sitter/tree-sitter-typescript/blob/v0.23.2/Package.swift) with [JavaScript](https://github.com/tree-sitter/tree-sitter-javascript/blob/v0.25.0/Package.swift). Test dependencies use different identities for the binding. The [Swift 0.7.4 tag](https://github.com/alex-pinkus/tree-sitter-swift/tree/0.7.4/src) lacks generated parser.c. Use the linked 0.7.3 release asset, SHA-256 c595b41459b0816f246ec27f60e08392ff453135e12ef47a1852ed37fe6705fe.

|Language and upstream source|Product / tag|iOS arm64 object bytes|Query starting point|
|---|---|---:|---|
|[Swift](https://github.com/alex-pinkus/tree-sitter-swift/releases/download/0.7.3/tree-sitter-swift.tar.gz)|TreeSitterSwift 0.7.3|3,809,208|release highlights|
|[TS / TSX](https://github.com/tree-sitter/tree-sitter-typescript/tree/v0.23.2)|TreeSitterTypeScript 0.23.2 includes TreeSitterTSX|1,426,048 + 1,458,816|JS + TS, add JS highlights-jsx for TSX|
|[JavaScript](https://github.com/tree-sitter/tree-sitter-javascript/tree/v0.25.0)|TreeSitterJavaScript 0.25.0|423,096|highlights plus JSX as needed|
|[Python](https://github.com/tree-sitter/tree-sitter-python/tree/v0.25.0)|TreeSitterPython 0.25.0|466,416|highlights|
|[Go](https://github.com/tree-sitter/tree-sitter-go/tree/v0.25.0)|TreeSitterGo 0.25.0|224,336|curate builtins and selectors|
|[Rust](https://github.com/tree-sitter/tree-sitter-rust/tree/v0.24.2)|TreeSitterRust 0.24.2|1,124,312|highlights|
|[Ruby](https://github.com/tree-sitter/tree-sitter-ruby/tree/v0.23.1)|TreeSitterRuby 0.23.1|2,125,520|highlights|
|[Java](https://github.com/tree-sitter/tree-sitter-java/tree/v0.23.5)|TreeSitterJava 0.23.5|423,712|highlights|
|[Kotlin](https://github.com/tree-sitter-grammars/tree-sitter-kotlin/tree/v1.1.0)|TreeSitterKotlin 1.1.0|3,471,792|write SCM, no queries directory at tag|
|[C](https://github.com/tree-sitter/tree-sitter-c/tree/v0.24.2)|TreeSitterC 0.24.2|645,392|highlights|
|[C++](https://github.com/tree-sitter/tree-sitter-cpp/tree/v0.23.4)|TreeSitterCPP 0.23.4|3,468,576|C + C++|
|[CSS](https://github.com/tree-sitter/tree-sitter-css/tree/v0.25.0)|TreeSitterCSS 0.25.0|140,016|highlights|
|[HTML](https://github.com/tree-sitter/tree-sitter-html/tree/v0.23.2)|TreeSitterHTML 0.23.2|23,592|highlights + script/style injections|
|[JSON](https://github.com/tree-sitter/tree-sitter-json/tree/v0.24.8)|TreeSitterJSON 0.24.8|7,600|highlights|
|[YAML](https://github.com/tree-sitter-grammars/tree-sitter-yaml/tree/v0.7.2)|TreeSitterYAML 0.7.2|200,200|highlights|
|[Markdown](https://github.com/tree-sitter-grammars/tree-sitter-markdown/tree/v0.5.4)|TreeSitterMarkdown 0.5.4 includes TreeSitterMarkdownInline|409,320 + 396,344|block + inline, inject fenced code by allowlisted alias|

All 16 source distributions carry MIT grammar licences. Audit query provenance separately, including Markdown's attributed patterns. Measured **20,244,296 bytes (19.31 MiB)** combined unlinked -Os objects for arm64 iOS 27.0, excluding runtime, queries, code signing and link effects. The [runtime accepts ABI 13–15](https://github.com/tree-sitter/tree-sitter/blob/v0.25.10/lib/include/tree_sitter/api.h). All 18 ABI 14/15 parsers compiled for iOS and separately loaded on Mac. All 18 C queries compiled, including the combinations above and a one-pattern Kotlin smoke test. This verifies symbol and node compatibility, not correct colours, injection handling or all Swift predicate semantics.

## Release spike and limits

Apple M4 Pro, arm64, Xcode 27.3 (27C47), Swift 6.4.4, macOS and iPhoneOS SDKs 27.3, deployment 27.0. Checked local NSTableView.h, CTLine.h and UIKit collection and accessibility headers. Built the [SwiftPM client](../../spikes/highlighting/Package.swift) for macOS and arm64 iOS. Ran on Mac only. The first client build including TS and comparison dependencies produced 2,340,568-byte Mac and 2,370,312-byte iOS executable files, excluding bundles. These are whole spike products, not incremental app sizes.

[Input](https://github.com/microsoft/TypeScript/blob/v5.9.3/src/compiler/parser.ts) was 539,588 bytes with 10,819 LFs, unchanged CRLF. Each [test](../../spikes/highlighting/Sources/Bench/main.swift) ran serially with one excluded warm-up and five samples using monotonic time, explicit TypeScript, query and JS context initialized outside timing. [Raw timings](../../spikes/highlighting/timings.txt).

|Operation|Median ms|Result|
|---|---:|---|
|Full fresh SwiftTreeSitter parse, including encoding|23.40|No syntax error|
|Query cached tree, lines 5001–5080|0.433|331 captures|
|Query whole cached tree|103.08|72,237 captures|
|JavaScriptCore highlight.js 11.13.0 whole file|424.25|1,353,973 HTML bytes|

The two tree stages sum to about 126.5 ms. That is a sum of medians. The query creates range/index pairs and evaluates predicates with NSString substrings. Group membership defaults to false, so local-variable tracking is incomplete. No overlap resolution, palette application or native drawing. JS includes bridging HTML back to Swift but excludes native HTML import. These are different useful intermediate outputs. The comparison measures pipeline costs, not colour fidelity. The wrapper's HTML importer was not timed.

[Layout source](../../spikes/highlighting/Sources/Layout/main.swift) and [raw results](../../spikes/highlighting/layout-results.txt) force a 900 × 100,000 pt viewport offscreen with 5,000 distinct, pre-attributed, 20 pt monospaced rows, two coloured tokens each. New views per pass, alternating order, first pass per implementation excluded. NSTableView + CTLine creation and typographic measurement **66.55 ms** median (63.83–68.98), NSHostingView + ScrollView + LazyVStack + Text **657.51 ms** (614.70–665.10). Every pass observed 5,000 unique cell layout or SwiftUI placement callbacks. Includes framework setup and probe overhead. No drawing, compositing, scrolling, reuse, wrapped code or mixed heights. This is a forced materialization stress test. It cannot predict scrolling FPS or establish the advantage at a normal viewport. Test real 500-file PRs with Instruments, including fast jumps, comments opening above the viewport, memory pressure and the largest accessibility size, on each device class.

Reproduce from [../../spikes/highlighting](../../spikes/highlighting), running benchmarks one at a time. The build script confines caches and clears inherited Command Line Tools include paths that conflicted with Xcode's SDK. The first two commands fetch pinned public dependencies. The optional last command builds and checks all grammar sources. See [object sizes](../../spikes/highlighting/sizes.txt) and [query checks](../../spikes/highlighting/queries.txt).

```sh
bash setup.sh
bash build.sh
.build/release/Bench
.build/release/Layout
bash build.sh --product Bench --triple arm64-apple-ios27.0 --sdk "$(xcrun --sdk iphoneos --show-sdk-path)"
bash all-grammars.sh
```

## Interaction and rendering

**Shared model.** A stable ID identifies a row by comparison, file, hunk, side and original line or by persistent comment/fold ID. Keep content versions separate from IDs. Persist comment anchors with commit pair, path, side and inclusive start/end lines. Never store a row index. Reject ranges spanning files, hidden gaps or incompatible sides, offer to unfold first. Keep text selection independently as two source positions. Map x through [CTLineGetStringIndexForPosition](https://developer.apple.com/documentation/coretext/ctlinegetstringindexforposition(_:_:)) and offsets back through CTLineGetOffsetForStringIndex. Account for tabs, visual wraps, horizontal offset, bidirectional runs and composed characters. Copy from source, excluding gutters and widgets. A single selection controller per surface handles autoscroll, recycled cells and selection overlays. Gutter drag sets a review range, body drag selects text. Offer keyboard extension, a start/end action and a context menu. Avoid one scroll view per line.

**Mac — [NSTableView](https://developer.apple.com/documentation/appkit/nstableview).** Use one reusable full-width column with a pinned gutter and shared horizontal offset. Constant unwrapped code heights by default, individually cached wrap/comment heights keyed by width, font, content and expansion. Use tableView(_:heightOfRow:) for cheap lookups and noteHeightOfRows(withIndexesChanged:) for targeted changes. Preserve the top visible ID and offset during insertions. Use native NSTextView for composer and selectable rich comments. An NSCollectionView is attractive for a grid, but requires more layout work for one vertical stream. TextKit 2 cells help with paragraph editing and local selection, yet cross-cell selection still needs coordination. One [NSTextView](https://developer.apple.com/documentation/appkit/nstextview) or STTextView gives document selection and text navigation but turns independent folds, controls and expandable threads into embedded layout and offset mapping. SwiftUI List and [LazyVStack](https://developer.apple.com/documentation/swiftui/lazyvstack) with Text(AttributedString) suit the file navigator or a prototype. Precise gutter hit testing, coordinated selection and targeted height changes are easier to own in AppKit.

**iPhone — [UICollectionViewDiffableDataSource](https://developer.apple.com/documentation/uikit/uicollectionviewdiffabledatasource) and a single-column collection.** Wrap code by default, use CTTypesetter for visual fragments, preserve one logical review line, and put the line number beside its first fragment. Tap to start a gutter range, extend with a second tap or drag. Use long press and draggable handles for text with a system edit menu. Allow horizontal mode for long code. Use UITextView for editing comments. Keep a live draft keyed by anchor even when cells recycle.

**iPad — same UIKit primitive, separate layout and gestures.** Sidebar plus unified review stream. Default to unwrapped code at roomy widths, reflow in narrow windows. Add pointer hover, drag, Shift extension, keyboard focus and copy. For both, apply structural snapshots only for actual row changes and [reconfigure](https://developer.apple.com/documentation/uikit/nsdiffabledatasourcesnapshot-swift.struct/reconfigureitems(_:)) small affected sets. Avoid per-token snapshots. SwiftUI List/LazyVStack reduce setup but leave the same selection and measurement coordination. A single UITextView offers native selection with the same embedded-control costs as the Mac document approach.

**Accessibility is part of the custom renderer.** Core Text does not provide a selectable accessibility hierarchy by itself. Expose one readable logical line with file context, old/new numbers, change kind, source and comment count. Provide a real accessible gutter button and separate controls for threads, folds and composer. Use [UIAccessibilityElement](https://developer.apple.com/documentation/uikit/uiaccessibilityelement) and custom actions on mobile, [NSAccessibility](https://developer.apple.com/documentation/appkit/nsaccessibility) on Mac, including selected text, ranges and screen bounds. Maintain focus by ID. Add actions for start, extend, comment and copy, visible +/- markers, high contrast and a native selectable plain-text hunk view for system text navigation. Verify VoiceOver, Switch Control and keyboard-only use. Scale mobile monospace through [UIFontMetrics](https://developer.apple.com/documentation/uikit/uifontmetrics), track content size category and Bold Text, invalidate measurements and preserve scroll anchor. Mac uses preferred system text styles for prose and explicit code zoom with keyboard shortcuts. Never clip enlarged code or comments.

## Word emphasis

Use [newTokens.difference(from: oldTokens)](https://developer.apple.com/documentation/swift/bidirectionalcollection/difference(from:)) with no move inference. Pair similar adjacent deleted and added lines within a change block. Tokenize identifiers, digits, punctuation and whitespace while preserving original ranges. Apply removals to old offsets and insertions to new offsets. Optionally refine small replacements by grapheme. Skip unrelated pairs and cap pathological input, initially 512 tokens per side and 32×32 candidate pairs per block. The [standard implementation](https://github.com/swiftlang/swift/blob/main/stdlib/public/core/Diffing.swift) can be expensive on unrelated sequences. DifferenceKit solves list updates. Neither should regenerate GitHub's hunks. Head-to-head comparison needs a distinct line-alignment layer.

## Palette v1

One JSON file per appearance. Require version, name, appearance, background and foreground. Resolve optional fields from built-in light/dark defaults. Hex sRGB #RRGGBB or #RRGGBBAA, alpha last. Require opaque base colours. A usable example follows.

```json
{
  "version": 1, "name": "Night", "appearance": "dark",
  "background": "#151820", "foreground": "#E5E9F0",
  "gutter": "#9BA7BA", "selection": "#568AFF66",
  "added": "#38BE701F", "removed": "#FF546423",
  "addedWord": "#38BE704D", "removedWord": "#FF546456",
  "syntax": {
    "comment": "#9EABC0", "keyword": "#C79BFF", "string": "#A7D996",
    "number": "#FFC987", "function": "#83BFFF", "type": "#6EDBD3"
  }
}
```

Canonical roots are comment, keyword, string, number, boolean, constant, function, constructor, type, namespace, variable, property, attribute, operator, punctuation, tag, label, title and link. Support dotted refinements including comment.doc, string.escape, string.regex, function.method, type.builtin, variable.parameter and punctuation.bracket. Normalize captures once, resolve exact key then parent then foreground. Keep diff fills, word overlays and selection independent of foreground. Composite in that order. Check actual composited contrast and warn on illegible combinations. Do not reparse on palette changes.

**Zed import.** Read the [v0.2.0 schema](https://zed.dev/schema/themes/v0.2.0.json) and [One example](https://github.com/zed-industries/zed/blob/main/assets/themes/one/one.json). Accept a family, enumerate themes by name and appearance, import each selected style. Look up literal dotted keys editor.background, editor.foreground, editor.line_number, created.background and deleted.background. Use the first player's selection if available. Use syntax[key].color, map enum and variant to type, preproc to keyword, link_text and link_uri to link, text.literal to string. Preserve supported refinements. Use diff.plus/minus or created/deleted accents to derive translucent fills when missing. Generate stronger word fills. Ignore nulls and report unsupported background_color, font_style, font_weight or unknown colour formats. Permit JSON comments/trailing commas via a proper JSON5 parser if needed. Never execute theme content. Validate size, version and hex components. Keep original files for lossless reimport.

## Risks to retire first

- Use a bounded pool of worker actors, one parser/tree/cursor owner at a time. The [C API](https://github.com/tree-sitter/tree-sitter/blob/v0.25.10/lib/include/tree_sitter/api.h) requires copies for concurrent tree use. Send only immutable spans. Cancel obsolete requests between stages and discard stale generations. A synchronous parse can outlast cancellation. Bound bytes, long lines, captures and injection depth, then degrade to plain text.
- Cache trees by blob hash, grammar and parser version, spans by query version and range, styled lines by palette, scale and width. Keep only visible and nearby trees under a byte budget. Coalesce identical blobs, evict on pressure and prioritize visible files over background prefetch. Never parse all 500 files on open.
- Add golden fixtures for TSX component vs intrinsic tags, generic arrows, Go shadowed builtins, Markdown injections, nested strings, CRLF, emoji, RTL and missing final newline. Define overlap precedence with explicit overrides and narrower captures winning. Implement local scopes before relying on #is-not? local. The [binding predicate implementation](https://github.com/tree-sitter/swift-tree-sitter/blob/0.10.0/Sources/SwiftTreeSitter/Predicate.swift) accepts generic predicates without enforcing their semantics. Audit each query and lock expected output before shipping.
- Validate a combined iOS archive, real device memory, horizontal/vertical gesture arbitration, VoiceOver selection and performance under mixed-height scrolling. The spike verifies individual parser compilation and a TS client, not those product properties.
