#!/bin/bash
# Cuts the app's screens out of the store pictures for the website. Needs ffmpeg and cwebp.
set -euo pipefail
cd "$(dirname "$0")/.."
from=store/screenshots
to=site/img/app
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$to"

# name, source, width:height:x:y inside the store picture. Kept at full size, so that the words can be read.
cut() {
    ffmpeg -v error -y -i "$from/$2" -vf "crop=$3" "$work/$1.png"
    cwebp -quiet -q 82 -sharp_yuv "$work/$1.png" -o "$to/$1.webp"
}

mac=2182:1364:349:348
phone=913:1984:146:556
cut mac-play mac/02-play.png "$mac"
cut mac-review mac/01-review.png "$mac"
cut mac-study mac/04-line.png "$mac"
cut mac-progress mac/05-progress.png "$mac"
cut phone-play iphone-6.3/01-play.png "$phone"
cut phone-review iphone-6.3/02-review.png "$phone"
cut phone-study iphone-6.3/04-summary.png "$phone"
cut phone-progress iphone-6.3/05-progress.png "$phone"
ls -l "$to"
