#!/bin/zsh
# usage: sign_ios.sh <app>. Signs with the existing general test profile. Changes nothing in the developer account and prints no identifiers.
A=$1; W=$(mktemp -d); for p in ~/Library/Developer/Xcode/UserData/Provisioning\ Profiles/*.mobileprovision; do security cms -D -i "$p" > $W/p.plist 2>/dev/null; id=$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' $W/p.plist 2>/dev/null); [[ $id == *.\* ]] && { cp "$p" $A/embedded.mobileprovision; TEAM=${id%.*}; break; }; done
[[ -n $TEAM ]] || { echo "no general profile found"; exit 1; }
cat > $W/e.plist <<PL
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>application-identifier</key><string>$TEAM.test.bench.throwaway</string><key>com.apple.developer.team-identifier</key><string>$TEAM</string><key>get-task-allow</key><true/></dict></plist>
PL
I=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}'); codesign -f -s $I --entitlements $W/e.plist --generate-entitlement-der $A 2>&1 | sed 's/.*Bench.app/Bench.app/'; codesign -v $A && echo "signature is valid"; rm -rf $W
