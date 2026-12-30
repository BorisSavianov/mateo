#!/bin/bash
# Cuts the app's screens out of the store pictures for the website. Needs ffmpeg and cwebp.
set -euo pipefail
cd "$(dirname "$0")/.."
from=store/screenshots
to=site/img/screens
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$to"

# name, source, width:height:x:y inside the store picture, width on the page at 2x
cut() {
    ffmpeg -v error -y -i "$from/$2" -vf "crop=$3,scale=$4:-1:flags=lanczos" "$work/$1.png"
    cwebp -quiet -q 84 -sharp_yuv "$work/$1.png" -o "$to/$1.webp"
}

phone=913:1984:146:556
cut mac-play mac/02-play.png 2182:1364:349:348 1600
# The two in the chapters leave out the status bar and the controls, so that they fit beside the board.
cut phone-play iphone-6.3/01-play.png 913:1500:146:700 640
cut phone-play-dark iphone-6.3/06-dark.png 913:1500:146:700 640
cut phone-review iphone-6.3/02-review.png "$phone" 640
cut phone-puzzle iphone-6.3/03-puzzles.png 913:1300:146:706 640
cut review-words mac/01-review.png 750:640:1680:495 750
ls -l "$to"
