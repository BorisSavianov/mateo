#!/bin/zsh
# usage: build_app.sh <bench> <mac|ios> <tests folder> <grdb> <pieces> [databases...]
B=$1; K=$2; T=$3; G=$4; ART=$5; shift 5; L=$B/build/$K
if [[ $K == mac ]]; then SDKN=macosx; TGT=arm64-apple-macosx27.0; APP=$L/Bench.app; RES=$APP/Contents/Resources; BIN=$APP/Contents/MacOS; INFO=$APP/Contents/Info.plist; elif [[ $K == sim ]]; then SDKN=iphonesimulator; TGT=arm64-apple-ios27.0-simulator; APP=$L/Bench.app; RES=$APP; BIN=$APP; INFO=$APP/Info.plist; else SDKN=iphoneos; TGT=arm64-apple-ios27.0; APP=$L/Bench.app; RES=$APP; BIN=$APP; INFO=$APP/Info.plist; fi
SDK=$(xcrun --sdk $SDKN --show-sdk-path); mkdir -p $RES $BIN
xcrun --sdk $SDKN swiftc -O -wmo -swift-version 5 -parse-as-library -target $TGT -sdk $SDK -module-name Bench -I $B/engine -I $L -I $G/Sources/GRDBSQLite -L $L -lbench -lGRDB -lc++ -framework Accelerate -o $BIN/Bench $B/app/*.swift 2> $L/app-errors.txt; X=$?
echo "$K app: exit $X, $(grep -c 'error:' $L/app-errors.txt) errors"; grep -m12 'error:' $L/app-errors.txt; [[ $X == 0 ]] || exit 1
cp $B/fens.txt $B/games.json $T/ml/vec/{tokens,elos,legal,ref-23m-moves,ref-5m-moves}.bin $RES/; cp -c $T/sf-net/nn-1a298aa575a0.nnue $RES/ 2>/dev/null || cp $T/sf-net/nn-1a298aa575a0.nnue $RES/
for z in 23m 5m; do rm -rf $RES/maia3-$z-fp16.mlmodelc; cp -R $B/build/$K-models/maia3-$z-fp16.mlmodelc $RES/; done
for d in $@; do cp -c $d $RES/ 2>/dev/null || cp $d $RES/; done
for p in wp wn wb wr wq wk bp bn bb br bq bk; do for s in 160 640; do [[ -f $RES/$p-$s.png ]] || sips -Z $s $ART/$p.png --out $RES/$p-$s.png >/dev/null; done; done
if [[ $K == mac ]]; then M='<key>LSMinimumSystemVersion</key><string>27.0</string>'; P=MacOSX; else M='<key>MinimumOSVersion</key><string>27.0</string><key>LSRequiresIPhoneOS</key><true/><key>UIDeviceFamily</key><array><integer>1</integer></array><key>UILaunchScreen</key><dict/><key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/><key>UISceneConfigurations</key><dict/></dict><key>UIRequiredDeviceCapabilities</key><array><string>arm64</string></array><key>UIFileSharingEnabled</key><true/><key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array>'; P=iPhoneOS; fi
cat > $INFO <<PL
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>test.bench.throwaway</string><key>CFBundleName</key><string>Bench</string><key>CFBundleDisplayName</key><string>Bench</string><key>CFBundleExecutable</key><string>Bench</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1</string><key>CFBundleVersion</key><string>1</string><key>CFBundleSupportedPlatforms</key><array><string>$P</string></array>$M<key>NSLocalNetworkUsageDescription</key><string>Measures how fast this Mac and iPhone reach each other.</string><key>NSBonjourServices</key><array><string>_benchtest._tcp</string></array></dict></plist>
PL
plutil -lint $INFO; du -sh $APP | cut -f1
