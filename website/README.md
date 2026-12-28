# revbud.app

The website: a landing page, the changelog, and the Mac download. [Astro](https://astro.build) builds it to static files, and a small Cloudflare Worker serves them.

```sh
bun install
bun run dev       # http://localhost:4391, without the Worker
bun run preview   # the built site behind the Worker
bun run check && bun run test
bun run deploy    # checks, tests, builds, then puts it on revbud.app
```

## Where things are

| | |
|---|---|
| `src/pages` | One file for each address. |
| `src/components/home` | The sections of the landing page, in the order they appear in `index.astro`. |
| `src/components/demo` | The review people can try. |
| `src/components/site`, `ui` | What every page has, and the small parts they share. |
| `src/lib/review` | The rules of the demo: marking, comments and the prompt. No page in it, so the tests run it as it is. |
| `src/scripts` | What makes the built page move: the demo, the keyboard, the tour, the changelog’s timeline, the download counter, the questions that open, and the face that looks at the pointer. |
| `src/data` | The words and facts: versions, clips, the changelog. |
| `worker` | The `www` redirect, the download, and byte ranges for the clips. |

The themes, the keys and the demo’s pull request are read from the app’s own source in `Core` and `Apps/Mac` when the site is built, so they can’t fall behind it. If one of those files moves, the build stops and says so.

## Download

`/download/latest` reads `latest.json` from `downloads.revbud.app` and redirects to that disk image. It adds one to the day’s count in the D1 database `revbud-downloads`, and keeps nothing about who asked:

```sh
bunx wrangler d1 execute revbud-downloads --remote --command "select * from daily_downloads order by day desc"
```

`/download/count` adds the days up for the counter on the landing and download pages, and may be five minutes old. It counts downloads that were started from the site: a file that was never finished counts too, and an update of an installed copy doesn’t.

[Release/README.md](../Release/README.md) says how to publish a version.

## Clips

The recordings in `public/clips` are the real Mac app showing an invented pull request, each in GitHub Light and in Graphite. The page shows the one that fits it, whatever its theme. `src/data/clips/*.json` has the keys written under each and the second they are pressed, for both, so a new take has to keep to the same times. `bun run og` draws `public/og.png`, the picture shown with a link. `bun run installer` draws what is behind the icons in the Mac app’s disk image.

## Email

Cloudflare Email Routing forwards `hello@revbud.app`. Mail to any other address is dropped.
