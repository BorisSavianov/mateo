#!/bin/bash
# Builds what is given to others, signed by the account Xcode is signed in to.
#
#   Scripts/release.sh archive ios|mac    a Release archive for the App Store: iCloud, the link and Game Center
#   Scripts/release.sh archive direct     the Mac archive for the disk image, without Game Center
#   Scripts/release.sh store ios|mac      uploads that archive to App Store Connect
#   Scripts/release.sh notarize           sends the Mac archive to Apple's notary
#   Scripts/release.sh dmg                fetches the notarised app and makes build/release/Mateo.dmg
#
# Needs Config/Local.xcconfig with your team, MATEO_ACCOUNT = icloud and MATEO_DEVICES = YES.
set -euo pipefail
cd "$(dirname "$0")/.."
out=build/release

archive() { echo "$out/Mateo-$1.xcarchive"; }
destination() { [[ $1 == ios ]] && echo "generic/platform=iOS" || echo "generic/platform=macOS"; }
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
  *)
    sed -n '2,10p' "$0"; exit 2 ;;
esac
