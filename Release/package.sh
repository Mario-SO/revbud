#!/bin/bash
# Build revbud for Mac as a signed and notarized disk image.
#
#   DEVELOPER_ID   signing identity: the name or hash of a "Developer ID Application" certificate
#   NOTARY_PROFILE profile saved with "xcrun notarytool store-credentials"
#
# With --unnotarized it stops before Apple's notary service. Other Macs refuse that image.
set -euo pipefail
cd "$(dirname "$0")/.."
notarize=1
case ${1:-} in
    '') ;;
    --unnotarized) notarize= ;;
    *) echo "Usage: $0 [--unnotarized]" >&2; exit 2 ;;
esac
: "${DEVELOPER_ID:?Set DEVELOPER_ID to a Developer ID Application identity}"
[[ -z $notarize ]] || : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool profile, or pass --unnotarized}"

out="$PWD/build/release/package"
app="$out/image/revbud.app"
dmg="$out/revbud.dmg"
rm -rf "$out/image" "$dmg" "$out/revbud.zip"
mkdir -p "$out/image"

xcodebuild -quiet -project Revbud.xcodeproj -scheme MacApp -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$out/build" build
ditto "$out/build/Build/Products/Release/revbud.app" "$app"

/usr/libexec/PlistBuddy -c "Merge Release/updates.plist" "$app/Contents/Info.plist"

# The Xcode build is signed to run locally. Replace that with the real signature, Sparkle's
# parts first. Its two services are only for sandboxed apps. The app has two
# entitlements: to ask a terminal which session it shows, and for JavaScriptCore to compile what
# colours the code, which is several times faster.
sparkle="$app/Contents/Frameworks/Sparkle.framework"
rm -rf "$sparkle/XPCServices" "$sparkle/Versions/B/XPCServices"
for part in "$sparkle/Versions/B/Autoupdate" "$sparkle/Versions/B/Updater.app" "$sparkle"; do
    codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$part"
done
codesign --force --options runtime --timestamp --entitlements Config/Mac.entitlements --sign "$DEVELOPER_ID" "$app"
codesign --verify --strict --deep "$app"
info=$(codesign -d --verbose=2 --entitlements - "$app" 2>&1)
grep -q 'flags=.*runtime' <<<"$info" || { echo "The hardened runtime is off" >&2; exit 1; }
grep -q 'Authority=Developer ID Application' <<<"$info" || { echo "Not signed with a Developer ID" >&2; exit 1; }
[[ $(grep -o 'com\.apple\.security[a-z.-]*' <<<"$info" | sort) == $'com.apple.security.automation.apple-events\ncom.apple.security.cs.allow-jit' ]] || { echo "Unexpected entitlements" >&2; exit 1; }
[[ $(lipo -archs "$app/Contents/MacOS/revbud") == arm64 ]] || { echo "Expected an arm64 app" >&2; exit 1; }

notary() {
    # notarytool exits with 0 for a rejected upload too.
    xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait | tee "$out/notary.txt"
    grep -q 'status: Accepted' "$out/notary.txt"
}

# The app gets its own ticket, so it also opens offline once it is out of the image.
if [[ -n $notarize ]]; then
    ditto -c -k --keepParent "$app" "$out/revbud.zip"
    notary "$out/revbud.zip"
    xcrun stapler staple "$app"
fi

ln -s /Applications "$out/image/Applications"
hdiutil create -quiet -volname revbud -srcfolder "$out/image" -fs APFS -format ULMO "$dmg"
codesign --timestamp --sign "$DEVELOPER_ID" "$dmg"
if [[ -n $notarize ]]; then
    notary "$dmg"
    xcrun stapler staple "$dmg"
    spctl --assess --type open --context context:primary-signature "$dmg"
fi

size=$(stat -f %z "$dmg")
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
echo "$dmg"
echo "revbud $version, $size bytes${notarize:+, notarized}"
