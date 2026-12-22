#!/bin/bash
# Builds build/InstinctNow.ipa, unsigned: your installer signs it with your Apple ID.
# Needs Xcode 26 or later, `brew install xcodegen`, and Feed.xcconfig.
set -euo pipefail
cd "$(dirname "$0")/.."
grep -qE '^FEED_TOPIC = .{16,}' Feed.xcconfig || { echo "Feed.xcconfig has no topic" >&2; exit 1; }
xcodegen generate --quiet
rm -rf build/app build/Payload build/InstinctNow.ipa
xcodebuild -quiet -project InstinctNow.xcodeproj -scheme InstinctNow -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/app CODE_SIGNING_ALLOWED=NO build
mkdir -p build/Payload
cp -R build/app/Build/Products/Release-iphoneos/InstinctNow.app build/Payload/
(cd build && zip -qry InstinctNow.ipa Payload && rm -rf Payload)
ls -l build/InstinctNow.ipa
