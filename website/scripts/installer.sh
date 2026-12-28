#!/bin/bash
# Draws Release/installer.tiff, what is behind the icons in the Mac app's disk image. One file
# has it in both sizes, and Finder takes the one for the screen.
set -euo pipefail
cd "$(dirname "$0")/.."
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
swift scripts/draw.swift scripts/installer.html "$folder/installer.png" 800 500 &
swift scripts/draw.swift scripts/installer.html "$folder/installer@2x.png" 1600 1000 &
wait %1
wait %2
sips -s dpiWidth 144 -s dpiHeight 144 "$folder/installer@2x.png" >/dev/null
tiffutil -cathidpicheck "$folder/installer.png" "$folder/installer@2x.png" -out "$folder/installer.tiff"
tiffutil -lzw "$folder/installer.tiff" -out ../Release/installer.tiff
