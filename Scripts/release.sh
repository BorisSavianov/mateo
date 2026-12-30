#!/bin/bash
# Builds what is given to others, signed by the account Xcode is signed in to.
#
#   Scripts/release.sh archive ios|mac    a Release archive with iCloud and the link in it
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

case ${1:-} in
  archive)
    grep -Eq '^MATEO_DEVICES *= *YES' Config/Local.xcconfig || { echo "Config/Local.xcconfig lacks MATEO_DEVICES = YES" >&2; exit 1; }
    xcodebuild -project Mateo.xcodeproj -scheme Mateo -configuration Release -destination "$(destination "$2")" \
      -derivedDataPath "$out/dd" -archivePath "$(archive "$2")" -allowProvisioningUpdates archive ;;
  store)
    xcodebuild -exportArchive -archivePath "$(archive "$2")" -exportPath "$out/store-$2" \
      -exportOptionsPlist Scripts/export/app-store.plist -allowProvisioningUpdates ;;
  notarize)
    xcodebuild -exportArchive -archivePath "$(archive mac)" -exportPath "$out/notary" \
      -exportOptionsPlist Scripts/export/developer-id.plist -allowProvisioningUpdates ;;
  dmg)
    xcodebuild -exportNotarizedApp -archivePath "$(archive mac)" -exportPath "$out/notarised"
    spctl --assess --type execute --verbose=2 "$out/notarised/Mateo.app"
    stage=$(mktemp -d)
    trap 'rm -rf "$stage"' EXIT
    cp -R "$out/notarised/Mateo.app" "$stage/"
    ln -s /Applications "$stage/Applications"
    hdiutil create -quiet -ov -volname Mateo -srcfolder "$stage" -format ULFO "$out/Mateo.dmg"
    ls -lh "$out/Mateo.dmg" ;;
  *)
    sed -n '2,9p' "$0"; exit 2 ;;
esac
