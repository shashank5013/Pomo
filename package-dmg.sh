#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

pomo_app="$PWD/build/Pomo.app"
[[ -d "$pomo_app" ]] || { echo "Build Pomo first with bash build.sh" >&2; exit 1; }
codesign --verify --deep --strict "$pomo_app"
pomo_architecture="$(lipo -archs "$pomo_app/Contents/MacOS/Pomo")"
[[ "$pomo_architecture" == "arm64" ]] || { echo "Expected the Apple silicon build" >&2; exit 1; }
pomo_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$pomo_app/Contents/Info.plist")"
pomo_dmg="$PWD/Pomo-${pomo_version}-AppleSilicon.dmg"
pomo_stage="$(mktemp -d "$PWD/build/dmg-stage.XXXXXX")"
pomo_mount="$(mktemp -d "$PWD/build/dmg-mount.XXXXXX")"
pomo_mounted=0

cleanup() {
  if [[ "$pomo_mounted" == 1 ]]; then
    hdiutil detach "$pomo_mount" >/dev/null || return
  fi
  rm -rf -- "$pomo_stage"
  rmdir "$pomo_mount"
}
trap cleanup EXIT

ditto "$pomo_app" "$pomo_stage/Pomo.app"
ln -s /Applications "$pomo_stage/Applications"
cp 'Distribution/Read Me.txt' "$pomo_stage/Read Me.txt"

hdiutil create -volname Pomo -fs HFS+ -format UDZO -imagekey zlib-level=9 \
  -srcfolder "$pomo_stage" -ov "$pomo_dmg"
hdiutil verify "$pomo_dmg"
hdiutil attach "$pomo_dmg" -readonly -nobrowse -noautoopen -mountpoint "$pomo_mount" \
  -plist > "$pomo_stage/attachment.plist"
pomo_mounted=1
codesign --verify --deep --strict "$pomo_mount/Pomo.app"
cmp "$pomo_app/Contents/MacOS/Pomo" "$pomo_mount/Pomo.app/Contents/MacOS/Pomo"
[[ "$(readlink "$pomo_mount/Applications")" == /Applications ]]
cmp 'Distribution/Read Me.txt' "$pomo_mount/Read Me.txt"
"$pomo_mount/Pomo.app/Contents/MacOS/Pomo" --verify
hdiutil detach "$pomo_mount"
pomo_mounted=0
shasum -a 256 "$(basename "$pomo_dmg")" > "${pomo_dmg}.sha256"
echo "Created and verified: $pomo_dmg"
