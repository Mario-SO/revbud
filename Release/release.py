#!/usr/bin/env python3
"""Build a notarized revbud for Mac. --publish puts it on downloads.revbud.app and tags it v<version>.

Set up like The Browser's releases. Release/README.md has the steps.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent.parent
PACKAGE = ROOT / "build/release/package"
RELEASES = ROOT / "build/release/versions"
TOOLS = PACKAGE / "build/SourcePackages/artifacts/sparkle/Sparkle/bin"
ORIGIN = "https://downloads.revbud.app"
BUCKET = "revbud-releases"
CLOUDFLARE_ACCOUNT = "794741aea98465524663f1a2163a44cb"
KEY_ACCOUNT = "revbud"  # Sparkle's keychain account for the private update key
KEEP = 3  # versions left in the bucket, the newest included
WRANGLER = ("bun", "x", "wrangler@4.177.0")
AGENT = {"User-Agent": "revbud-release/1"}
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"


def run(*args, capture=False, env=None):
    result = subprocess.run([str(arg) for arg in args], cwd=ROOT, check=True, text=True,
                            stdout=subprocess.PIPE if capture else None, env=env)
    return result.stdout.strip() if capture else None


def git(*args):
    return run("git", *args, capture=True)


def version_key(version):
    if not isinstance(version, str) or not re.fullmatch(r"(0|[1-9]\d*)(\.(0|[1-9]\d*)){2}", version):
        raise ValueError("Use a three-part version, such as 1.0.1")
    return tuple(map(int, version.split(".")))


def project_version():
    version = re.search(r"^MARKETING_VERSION = (\S+)", (ROOT / "Config/Shared.xcconfig").read_text(), re.M)[1]
    version_key(version)
    return version


def dmg_name(version):
    return f"revbud-{version}.dmg"


def digest(source):
    sha, size = hashlib.sha256(), 0
    while block := source.read(1024 * 1024):
        sha.update(block)
        size += len(block)
    return sha.hexdigest(), size


def fetch(key, method="GET"):
    """The published object, or None when there is none."""
    request = urllib.request.Request(f"{ORIGIN}/{key}", headers={**AGENT, "Cache-Control": "no-cache"}, method=method)
    try:
        return urllib.request.urlopen(request, timeout=60)
    except urllib.error.HTTPError as error:
        error.close()
        if error.code != 404:
            raise
        return None


def released_commit():
    """Anyone must be able to find the source of a release, so it is committed and pushed."""
    if git("status", "--porcelain"):
        raise ValueError("Commit all changes before publishing")
    run("git", "fetch", "--quiet", "origin")
    if not git("branch", "--remotes", "--contains", "HEAD"):
        raise ValueError("Push this commit before publishing")
    return git("rev-parse", "HEAD")


def tags():
    names = [line.split("refs/tags/", 1)[1].removesuffix("^{}")
             for line in git("ls-remote", "--tags", "origin", "refs/tags/v*").splitlines()]
    return {name.removeprefix("v") for name in names if re.fullmatch(r"v\d+\.\d+\.\d+", name)}


def verify(directory, version):
    """The feed must be signed and describe exactly this DMG."""
    dmg, feed = directory / dmg_name(version), directory / "appcast.xml"
    run(TOOLS / "sign_update", "--account", KEY_ACCOUNT, "--verify", feed)
    item = ET.parse(feed).find("./channel/item")
    enclosure = item.find("enclosure")
    if (enclosure.get("url") != f"{ORIGIN}/{dmg.name}" or item.findtext(f"{SPARKLE}version") != version
            or enclosure.get("length") != str(dmg.stat().st_size)):
        raise ValueError("The feed does not match the DMG")
    run(TOOLS / "sign_update", "--account", KEY_ACCOUNT, "--verify", dmg, enclosure.get(f"{SPARKLE}edSignature"))


def prepare(version):
    identity = os.environ.get("DEVELOPER_ID") or next(
        (line.split()[1] for line in run("security", "find-identity", "-v", "-p", "codesigning", capture=True).splitlines()
         if "Developer ID Application" in line), None)
    if not identity:
        raise ValueError("No Developer ID Application certificate in the keychain")
    run("bash", "Release/package.sh", env={**os.environ, "DEVELOPER_ID": identity,
                                       "NOTARY_PROFILE": os.environ.get("NOTARY_PROFILE") or "apple-notary"})
    settings = plistlib.loads((ROOT / "Release/updates.plist").read_bytes())
    if run(TOOLS / "generate_keys", "--account", KEY_ACCOUNT, "-p", capture=True) != settings["SUPublicEDKey"]:
        raise ValueError("The update key in the keychain does not match Release/updates.plist")
    directory = RELEASES / version
    if directory.exists():
        shutil.rmtree(directory)
    directory.mkdir(parents=True)
    dmg = directory / dmg_name(version)
    shutil.copy2(PACKAGE / "revbud.dmg", dmg)
    run(TOOLS / "generate_appcast", "--account", KEY_ACCOUNT, "--download-url-prefix", f"{ORIGIN}/",
        "--maximum-deltas", "0", directory)
    verify(directory, version)
    with dmg.open("rb") as source:
        sha, size = digest(source)
    (directory / "latest.json").write_text(json.dumps({
        "version": version, "file": dmg.name, "size": size, "sha256": sha, "commit": git("rev-parse", "HEAD"),
        "clean": not git("status", "--porcelain")}, indent=2) + "\n")
    print(f"Prepared {directory}", flush=True)
    return directory


def wrangler(*args):
    run(*WRANGLER, *args, env={**os.environ, "CLOUDFLARE_ACCOUNT_ID": CLOUDFLARE_ACCOUNT})


def upload(path, content_type, cache):
    extra = ["--content-disposition", 'attachment; filename="revbud.dmg"'] if path.suffix == ".dmg" else []
    wrangler("r2", "object", "put", f"{BUCKET}/{path.name}", "--remote", "--file", path,
        "--content-type", content_type, "--cache-control", cache, *extra)


def publish(directory, version, revision):
    release = json.loads((directory / "latest.json").read_text())
    if release["version"] != version or release["commit"] != revision or not release["clean"]:
        raise ValueError("The prepared release does not match this commit")
    verify(directory, version)
    if current := fetch("latest.json"):
        with current:
            latest = json.load(current)
        if version_key(version) < version_key(latest["version"]) or (version == latest["version"] and release["sha256"] != latest["sha256"]):
            raise ValueError("Raise MARKETING_VERSION: a published version can't be replaced")
    if found := fetch(release["file"], "HEAD"):
        found.close()
    else:
        upload(directory / release["file"], "application/x-apple-diskimage", "public, max-age=31536000, immutable")
    # Read all of it back before anyone is sent there.
    with fetch(release["file"]) as uploaded:
        if digest(uploaded) != (release["sha256"], release["size"]):
            raise ValueError("The uploaded DMG is different. The latest release has not changed.")
    upload(directory / "appcast.xml", "application/rss+xml", "no-store")
    upload(directory / "latest.json", "application/json", "no-store")
    print(f"Published {ORIGIN}/{release['file']}", flush=True)


def prune():
    """Leaves the newest versions. Wrangler can't list a bucket, so the tags say what was published."""
    for version in sorted(tags(), key=version_key, reverse=True)[KEEP:]:
        if found := fetch(dmg_name(version), "HEAD"):
            found.close()
            wrangler("r2", "object", "delete", f"{BUCKET}/{dmg_name(version)}", "--remote")
            print(f"Deleted {version}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--publish", action="store_true", help="build and publish the pushed commit")
    parser.add_argument("--retry", action="store_true", help="publish what is already built, after an upload failed")
    parser.add_argument("--prune", action="store_true", help=f"only delete all but the newest {KEEP} versions")
    options = parser.parse_args()
    if options.prune:
        return prune()
    version = project_version()
    if not options.publish and not options.retry:
        return prepare(version)
    revision = released_commit()
    if f"version: '{version}'" not in (ROOT / "website/src/data/changelog.ts").read_text():
        raise ValueError(f"Say what is new in {version} in website/src/data/changelog.ts")
    if version in tags():
        raise ValueError(f"{version} is already published. Raise MARKETING_VERSION in Config/Shared.xcconfig.")
    directory = RELEASES / version if options.retry else prepare(version)
    if released_commit() != revision:
        raise ValueError("The source changed during the build")
    publish(directory, version, revision)
    tag = f"v{version}"
    if not git("tag", "--list", tag):
        run("git", "tag", "--annotate", "--message", f"revbud for Mac {version}", tag, revision)
    run("git", "push", "--quiet", "origin", f"refs/tags/{tag}")
    prune()


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"Release failed: {error}")
