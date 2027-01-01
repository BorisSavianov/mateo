#!/bin/bash
# Builds what is given to others, signed by the account Xcode is signed in to.
#
#   Scripts/release.sh archive ios|mac    a Release archive for the App Store: iCloud, the link and Game Center
#   Scripts/release.sh archive direct     the Mac archive for the disk image, without Game Center
#   Scripts/release.sh store ios|mac      uploads that archive to App Store Connect
#   Scripts/release.sh notarize           sends the Mac archive to Apple's notary
#   Scripts/release.sh dmg                fetches the notarised app and makes build/release/Mateo.dmg
#   Scripts/release.sh github v1.2.3 [notes]
#                                         makes the release on GitHub from a file of notes, or completes the one there.
#                                         Only a release with its own disk image becomes the latest, because the
#                                         website and the README download from the latest one.
#
# Needs Config/Local.xcconfig with your team, MATEO_ACCOUNT = icloud and MATEO_DEVICES = YES.
set -euo pipefail
cd "$(dirname "$0")/.."
out=build/release

archive() { echo "$out/Mateo-$1.xcarchive"; }
destination() { [[ $1 == ios ]] && echo "generic/platform=iOS" || echo "generic/platform=macOS"; }
# Whether the disk image holds the app in this version, and Apple's notary has passed it.
image_fits() {
  [[ -f $out/Mateo.dmg ]] || { echo "There is no $out/Mateo.dmg." >&2; return 1; }
  local mount found fits=0
  mount=$(mktemp -d)
  hdiutil attach -quiet -readonly -nobrowse -mountpoint "$mount" "$out/Mateo.dmg" || { rmdir "$mount"; return 1; }
  found=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$mount/Mateo.app/Contents/Info.plist") || fits=1
  [[ $found == "$1" ]] || { echo "$out/Mateo.dmg holds version ${found:-unknown}, not $1." >&2; fits=1; }
  spctl --assess --type execute "$mount/Mateo.app" || { echo "macOS would not open the app in $out/Mateo.dmg." >&2; fits=1; }
  hdiutil detach -quiet "$mount" && rmdir "$mount"
  return $fits
}
# Apple has no Game Center for Mac apps given out outside the App Store.
game_center() { [[ $1 == direct ]] && echo NO || echo YES; }

case ${1:-} in
  archive)
    grep -Eq '^MATEO_DEVICES *= *YES' Config/Local.xcconfig || { echo "Config/Local.xcconfig lacks MATEO_DEVICES = YES" >&2; exit 1; }
    xcodebuild -project Mateo.xcodeproj -scheme Mateo -configuration Release -destination "$(destination "$2")" \
      -derivedDataPath "$out/dd" -archivePath "$(archive "$2")" -allowProvisioningUpdates MATEO_GAME_CENTER="$(game_center "$2")" archive ;;
  store)
    xcodebuild -exportArchive -archivePath "$(archive "$2")" -exportPath "$out/store-$2" \
      -exportOptionsPlist Scripts/export/app-store.plist -allowProvisioningUpdates ;;
  notarize)
    xcodebuild -exportArchive -archivePath "$(archive direct)" -exportPath "$out/notary" \
      -exportOptionsPlist Scripts/export/developer-id.plist -allowProvisioningUpdates ;;
  dmg)
    xcodebuild -exportNotarizedApp -archivePath "$(archive direct)" -exportPath "$out/notarised"
    spctl --assess --type execute --verbose=2 "$out/notarised/Mateo.app"
    stage=$(mktemp -d)
    trap 'rm -rf "$stage"' EXIT
    cp -R "$out/notarised/Mateo.app" "$stage/"
    ln -s /Applications "$stage/Applications"
    hdiutil create -quiet -ov -volname Mateo -srcfolder "$stage" -format ULFO "$out/Mateo.dmg"
    ls -lh "$out/Mateo.dmg" ;;
  github)
    tag=${2:-} version=${2:-}; version=${version#v}
    [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-build[0-9]+)?$ ]] || { echo "Name the tag, such as v1.2.3" >&2; exit 2; }
    gh release view "$tag" >/dev/null 2>&1 ||
      gh release create "$tag" --verify-tag --latest=false --title "Mateo $version" --notes-file "${3:?Name the file with the notes}"
    if image_fits "${version%-build*}"; then
      gh release upload "$tag" "$out/Mateo.dmg" --clobber
      gh release edit "$tag" --latest
      echo "$tag has its disk image and is the latest release."
    else
      echo "$tag has no disk image, so it isn't the latest. Make one with archive direct, notarize and dmg, then run this again."
    fi ;;
  *)
    sed -n '2,14p' "$0"; exit 2 ;;
esac
