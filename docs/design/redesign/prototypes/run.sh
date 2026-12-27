#!/bin/bash
# Throwaway prototypes of three directions. Not part of the app, and nothing here touches its data.
#   run.sh flag|lamp|bang mac [macgame|review] [light|dark] [picture.png]
#   run.sh flag|lamp|bang ios [game|play|moment] [light|dark] [picture.png]
# The iPhone runs need a simulator; name another with SIM="iPhone 17e" before the command.
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
dir=${1:?direction: flag, lamp or bang}; where=${2:?mac or ios}
screen=$3; look=${4:-light}; shot=$5
out="$root/build/proto"
mkdir -p "$out"
newer() { [ ! -e "$1" ] || [ -n "$(find "$here" -name '*.swift' -newer "$1")" ]; }

if [ "$where" = mac ]; then
    screen=${screen:-macgame}
    app="$out/mac/Prototype.app"
    if newer "$app/Contents/MacOS/Prototype"; then
        mkdir -p "$app/Contents/MacOS"
        cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.mateo.prototype</string>
<key>CFBundleExecutable</key><string>Prototype</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
        xcrun swiftc -parse-as-library -O -o "$app/Contents/MacOS/Prototype" "$here"/*.swift
    fi
    args=(-dir "$dir" -screen "$screen" -look "$look")
    if [ -n "$shot" ]; then "$app/Contents/MacOS/Prototype" "${args[@]}" -shot "$shot"; else
        open -n "$app" --args "${args[@]}"
        sleep 1.5; open "$app"
    fi
else
    screen=${screen:-game}
    sim=${SIM:-Mateo 16}
    app="$out/ios/Prototype.app"
    if newer "$app/Prototype"; then
        mkdir -p "$app"
        cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.mateo.prototype</string>
<key>CFBundleExecutable</key><string>Prototype</string>
<key>CFBundleName</key><string>Prototype</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>MinimumOSVersion</key><string>27.0</string>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>UILaunchScreen</key><dict/>
</dict></plist>
PLIST
        xcrun -sdk iphonesimulator swiftc -target arm64-apple-ios27.0-simulator -parse-as-library -O -o "$app/Prototype" "$here"/*.swift
    fi
    xcrun simctl boot "$sim" 2>/dev/null || true
    xcrun simctl bootstatus "$sim" >/dev/null
    xcrun simctl ui "$sim" appearance "$look"
    xcrun simctl install "$sim" "$app"
    xcrun simctl terminate "$sim" app.mateo.prototype 2>/dev/null || true
    xcrun simctl launch "$sim" app.mateo.prototype -dir "$dir" -screen "$screen" -look "$look" >/dev/null
    if [ -n "$shot" ]; then sleep 2; xcrun simctl io "$sim" screenshot "$shot" >/dev/null 2>&1; else open "$(xcode-select -p)/../Applications/DeviceHub.app" 2>/dev/null || open -a Simulator; fi
fi
