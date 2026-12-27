.PHONY: test mac phone pad apps open

# Each app builds into its own folder, so `make -j3 apps` can build all three at once.
XCODEBUILD = xcodebuild -project Revbud.xcodeproj -derivedDataPath build/$@ -quiet
SIMULATOR = -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

test: ; cd Core && swift test

mac: ; $(XCODEBUILD) -scheme MacApp -destination 'platform=macOS,arch=arm64' build
phone: ; $(XCODEBUILD) -scheme PhoneApp $(SIMULATOR) build
pad: ; $(XCODEBUILD) -scheme PadApp $(SIMULATOR) build
apps: mac phone pad

open: ; open Revbud.xcodeproj
