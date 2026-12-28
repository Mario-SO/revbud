# Releasing revbud for Mac

Releases are notarized Apple silicon disk images on `https://downloads.revbud.app`, a custom domain on the Cloudflare R2 bucket `revbud-releases`. Installed copies update through [Sparkle](https://sparkle-project.org). The setup is the one The Browser has.

1. Raise `MARKETING_VERSION` in [Shared.xcconfig](../Config/Shared.xcconfig).
2. Say what is new in [changelog.ts](../website/src/data/changelog.ts), and run `bun run deploy` in `website`.
3. Commit and push. The release records that commit.
4. Run `Release/release.py --publish`.

[release.py](release.py) runs [package.sh](package.sh), which builds, signs, notarizes and staples the disk image. [image.sh](image.sh) packs it and has Finder arrange its window, so a window opens and closes for a moment. It then uploads `revbud-<version>.dmg`, downloads it again and compares it with the original. Only then does it upload the signed `appcast.xml` for installed copies and `latest.json` for the website. It ends by tagging the commit `v<version>` and deleting all but the newest three versions.

Without `--publish` it only prepares the files, in `build/release/versions`. If an upload fails, `--retry` publishes what was already built. `--prune` repeats only the cleanup. A bad release is fixed by a higher version: a published one can’t be replaced, and installed copies never go back.

`https://revbud.app/download/latest` reads `latest.json` and redirects to that file, so the download itself needs no website deploy.

## What this Mac needs

- A Developer ID Application certificate and the `notarytool` keychain profile `apple-notary`.
- Someone logged in, and permission for the terminal to control Finder.
- Bun, and Wrangler signed in to the Cloudflare account with the bucket.
- The private update key, in the login keychain under Sparkle’s item with the account `revbud`. Its public half is in [updates.plist](updates.plist). Keep a copy off this Mac, in a password manager: without the key, installed copies can never be updated. Sparkle’s `generate_keys --account revbud -x <file>` exports it and `-f` imports it.

The daily check doesn’t open a window. The app menu and the page where reviews are opened offer the update instead. Builds from Xcode carry no update address, so they never replace themselves.

The picture behind the icons is `installer.tiff`. `bun run installer` in `website` draws it from [installer.html](../website/scripts/installer.html). The places of the icons are in `image.sh`, so change both together.
