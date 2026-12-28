#!/bin/bash
# Pack a signed revbud.app into a disk image whose window shows where to drag it.
#
#   Release/image.sh <revbud.app> <image.dmg>
#
# Finder arranges the window, so this needs someone logged in, and permission to control Finder.
set -euo pipefail
[[ $# -eq 2 && -d $1/Contents ]] || { echo "Usage: $0 <revbud.app> <image.dmg>" >&2; exit 2; }
background="$(dirname "$0")/installer.tiff"
folder=$(mktemp -d)
volume="$folder/volume"
cleanup() {
    # Never delete through a volume that is still there.
    if mount | grep -qF "$volume "; then hdiutil detach -quiet -force "$volume" || return; fi
    rm -rf "$folder"
}
trap cleanup EXIT

mkdir -p "$folder/image/.background"
ditto "$1" "$folder/image/revbud.app"
ln -s /Applications "$folder/image/Applications"
cp "$background" "$folder/image/.background/installer.tiff"
hdiutil create -quiet -volname revbud -srcfolder "$folder/image" -fs APFS -format UDRW "$folder/open.dmg"
hdiutil attach -quiet -readwrite -noautoopen -mountpoint "$volume" "$folder/open.dmg"

# The places are the eyes in website/scripts/installer.html. The title bar takes 32 points.
osascript - "$volume" <<'APPLESCRIPT'
on run argv
  set volumeFolder to POSIX file (item 1 of argv) as alias
  set backgroundFolder to POSIX file ((item 1 of argv) & "/.background") as alias
  set backgroundFile to POSIX file ((item 1 of argv) & "/.background/installer.tiff") as alias
  tell application "Finder"
    tell folder volumeFolder
      open
      tell container window
        set current view to icon view
        set toolbar visible to false
        set statusbar visible to false
        set bounds to {200, 140, 1000, 672}
      end tell
      set viewOptions to icon view options of container window
      tell viewOptions
        set arrangement to not arranged
        set icon size to 128
        set text size to 14
        set label position to bottom
        set background picture to backgroundFile
      end tell
      -- Out of sight for those whose Finder shows hidden files.
      set position of backgroundFolder to {1100, 100}
      set extension hidden of item "revbud.app" to true
      set position of item "revbud.app" to {220, 150}
      set position of item "Applications" to {580, 150}
      close
      open
      delay 2
      close
    end tell
  end tell
end run
APPLESCRIPT
for _ in {1..10}; do
    [[ -s $volume/.DS_Store ]] && break
    sleep 1
done
[[ -s $volume/.DS_Store ]] || { echo "Finder did not save how the window looks" >&2; exit 1; }
codesign --verify --strict --deep "$volume/revbud.app"
rm -rf "$volume/.fseventsd"
hdiutil detach -quiet "$volume"
hdiutil convert -quiet "$folder/open.dmg" -format ULMO -o "$folder/image.dmg"
mv -f "$folder/image.dmg" "$2"
