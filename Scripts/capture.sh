#!/bin/bash
# Photographs the test version in every state listed below, in Light and Dark.
#
#   Scripts/capture.sh ios <out> [-d "Mateo 16"] [-o "state …"] [-a "light dark"] [-x "extra launch args"]
#   Scripts/capture.sh mac <out> [-o "state …"] [-a "light dark"] [-x "-size 960x640"]
#
# Build first:  xcodebuild -scheme MateoTest … -derivedDataPath build/dd build
# Every launch uses -fresh, so no real data is read or written.
# A device with two screens needs the number of the lit one in MATEO_DISPLAY (`simctl io <udid> screenshot` lists them).
set -u
cd "$(dirname "$0")/.."
platform=$1; out=$2; shift 2
device="Mateo 16"; only=""; looks="light dark"; extra=""
while getopts "d:o:a:x:" flag; do
  case $flag in d) device=$OPTARG ;; o) only=$OPTARG ;; a) looks=$OPTARG ;; x) extra=$OPTARG ;; *) exit 2 ;; esac
done
mkdir -p "$out"

opera="e2e4 e7e5 g1f3 d7d6 d2d4 c8g4 d4e5 g4f3 d1f3 d6e5 f1c4 g8f6 f3b3 d8e7 b1c3 c7c6 c1g5 b7b5 c3b5 c6b5 c4b5 b8d7 e1c1 a8d8 d1d7 d8d7 h1d1 e7e6 b5d7 f6d7 b3b8 d7b8 d1d8"
middle="e2e4 e7e5 g1f3 d7d6 d2d4 c8g4 d4e5 g4f3 d1f3 d6e5 f1c4 g8f6 f3b3 d8e7 b1c3 c7c6 c1g5 b7b5"
promote="e2e4 d7d5 e4d5 c7c6 d5c6 d8b6 c6b7 g8f6"
mate="f2f3 e7e5 g2g4"

# name | platforms | launch arguments, one per field after that
states() {
cat <<STATES
play-first|both|
play|both|-games|b - d2d4;w 600+0 $middle
new|both|-show|new
new-stockfish|both|-show|stockfish
opening|both|-show|new|-sheet|opening
game|both|-games|w 600+0 $middle|-show|game
game-picked|both|-games|w 600+0 $middle|-show|game|-tap|c3
game-check|both|-games|b - e2e4 f7f5 d1h5|-show|game
game-promotion|both|-games|w - $promote|-show|game|-tap|b7 a8
game-hint|both|-games|w 600+0 $middle|-hint|c3b5|-show|hint
game-back|both|-games|w 600+0 $middle|-show|back
game-resign|both|-games|w 600+0 $middle|-show|resigning
game-over|both|-games|w 600+0 $middle|-show|over
game-mate|both|-games|w - $mate|-replies|a7a6 d8h4|-show|game
puzzles|both|-puzzles|test|-show|puzzles
puzzle-start|both|-puzzles|test|-show|start
puzzle|both|-puzzles|test|-show|puzzle
puzzle-solved|both|-puzzles|test|-show|solved
puzzle-missed|both|-puzzles|test|-show|missed
games-empty|both|-screen|games
games|both|-screen|games|-import|sample
game-saved|both|-screen|games|-import|sample|-on|game
game-reviewed|both|-screen|games|-import|sample|-on|reviewed
deleted|both|-screen|games|-import|sample|-trash|YES|-on|deleted
import|both|-screen|games|-on|import
setup|both|-screen|analysis|-on|setup
analysis|both|-screen|analysis
analysis-fen|both|-screen|analysis|-sheet|fen
analysis-add|both|-screen|analysis|-sheet|add
progress-empty|both|-screen|progress
progress|both|-puzzles|test|-practice|sample|-counted|12|-screen|progress
clock|ios|-show|clock
clock-times|ios|-show|clock|-sheet|times
scan-offer|ios|-screen|games|-on|scan|-scan|offer
scan-camera|ios|-screen|games|-on|scan|-scan|empty
scan-refused|ios|-screen|games|-on|scan|-scan|refused
scan-stopped|ios|-screen|games|-on|scan|-scan|stopped
link-looking|both|-table|away|-on|link
link-pair|both|-table|pair|-on|link
link-refused|both|-table|refused|-on|link
link-nearby|both|-table|accept|-on|link
link-invited|both|-table|invite-w-600+0|-on|link
link-game|both|-table|accept e7e5 b8c6|-on|table
link-lost|both|-table|accept drop|-on|table
review-running|both|-review|$opera
review-summary|both|-review|$opera|-show|summary
review-moment|both|-review|$opera|-show|moment|-at|19
review-answer|both|-review|$opera|-show|answer
review-tried|both|-review|$opera|-show|tried
review-moves|both|-review|$opera|-show|moves|-at|19
review-line|both|-review|$opera|-show|line|-at|19
trouble-damaged|both|-trouble|damaged
trouble-newer|both|-trouble|newer
settings|both|-cloud|on|-sheet|settings
about|both|-sheet|about
STATES
}

wanted() { [[ -z $only || " $only " == *" $1 "* ]]; }

if [[ $platform == ios ]]; then
  udid=$(xcrun simctl list devices available | grep -F "$device (" | head -1 | grep -oE '[0-9A-F-]{36}')
  xcrun simctl boot "$udid" 2>/dev/null
  xcrun simctl bootstatus "$udid" >/dev/null 2>&1
  xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiBars 3 --cellularBars 4 --operatorName "" --batteryState discharging --batteryLevel 100 >/dev/null 2>&1
  xcrun simctl install "$udid" build/dd/Build/Products/Debug-iphonesimulator/MateoTest.app
  # The simulator takes paths as its own, under its data folder.
  root=$HOME/Library/Developer/CoreSimulator/Devices/$udid/data
else
  app=${MATEO_APP:-$PWD/build/dd/Build/Products/Debug/MateoTest.app}
fi

for look in $looks; do
  [[ $platform == ios ]] && xcrun simctl ui "$udid" appearance "$look"
  while IFS='|' read -r -a field; do
    name=${field[0]}; on=${field[1]}; args=("${field[@]:2}")
    wanted "$name" || continue
    [[ $on == both || $on == "$platform" ]] || continue
    log=$(mktemp)
    [[ " ${args[*]-} " == *" -show "* ]] && waits=ready || waits=no
    if [[ $platform == ios ]]; then
      rm -f "$log"; log=$root/tmp/capture.log; rm -f "$log"
      xcrun simctl launch --terminate-running-process --stdout=/tmp/capture.log "$udid" app.mateo.chess.test -fresh ${args[@]+"${args[@]}"} $extra >/dev/null
      if [[ $waits == ready ]]; then
        for _ in $(seq 1 1800); do grep -qs "K|ready" "$log" && break; sleep 0.2; done
        grep -qs "K|ready" "$log" || echo "never ready: $name $look"
        sleep 1
      elif [[ $name == game-reviewed ]]; then sleep 45
      elif [[ $name == review-running ]]; then sleep 2
      elif [[ $name == progress ]]; then sleep 8
      else sleep 3.5
      fi
      xcrun simctl io "$udid" screenshot ${MATEO_DISPLAY:+--display=$MATEO_DISPLAY} "$out/$name-$look.png" >/dev/null 2>&1
    else
      pause=0; [[ $name == game-reviewed ]] && pause=45
      [[ $waits == no && $name != review-running ]] && pause=$((pause + 2))
      # Launched from a script, the app opens no window until it is asked for one a second time.
      open -n --stdout "$log" "$app" --args -fresh ${args[@]+"${args[@]}"} -snapshot "-$look" -wait "$pause" $extra
      sleep 2.5
      pgrep -f "$app/Contents/MacOS" >/dev/null && open "$app"
      for _ in $(seq 1 1500); do pgrep -f "$app/Contents/MacOS" >/dev/null || break; sleep 0.2; done
      pkill -f "$app/Contents/MacOS"
      grep '^S|' "$log" | head -1 | cut -c3- | base64 -d >"$out/$name-$look.png"
      [[ -s $out/$name-$look.png ]] || { rm -f "$out/$name-$look.png"; echo "no picture: $name $look"; }
    fi
    rm -f "$log"
    echo "$name $look"
  done < <(states)
done
