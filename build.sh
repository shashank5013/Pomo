#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/Pomo.app/Contents/MacOS build/Pomo.app/Contents/Resources build/ModuleCache
xcrun swiftc -swift-version 6 -warnings-as-errors -O -parse-as-library \
  -target arm64-apple-macosx14.0 -module-cache-path build/ModuleCache \
  Sources/*.swift -o build/Pomo.app/Contents/MacOS/Pomo
cp Info.plist build/Pomo.app/Contents/Info.plist
build/Pomo.app/Contents/MacOS/Pomo --verify
build/Pomo.app/Contents/MacOS/Pomo --render-previews Previews
build/Pomo.app/Contents/MacOS/Pomo --smoke-test
mkdir -p build/AppIcon.iconset
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" Previews/AppIcon.png --out "build/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" Previews/AppIcon.png --out "build/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o build/Pomo.app/Contents/Resources/AppIcon.icns
plutil -lint build/Pomo.app/Contents/Info.plist
codesign --force --sign - build/Pomo.app
codesign --verify --deep --strict build/Pomo.app
ditto -c -k --sequesterRsrc --keepParent build/Pomo.app Pomo.zip
zip -q -r Pomo-Source.zip Sources Info.plist README.md build.sh verify.sh package-dmg.sh Distribution docs
echo "Built and verified: build/Pomo.app and Pomo.zip"
