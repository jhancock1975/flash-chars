#!/bin/bash
# Copy rendered pictures into the app as 640px JPEGs.
#   scripts/radical-pictures/install.sh PNG_DIR
set -euo pipefail
cd "$(dirname "$0")/../.."
SRC=${1:?PNG dir from generate.py}
DST=FlashChars/Resources/RadicalPictures
mkdir -p "$DST"
for f in "$SRC"/radical-*.png; do
    sips -s format jpeg -s formatOptions 78 -Z 640 "$f" --out "$DST/$(basename "${f%.png}").jpg" >/dev/null
done
ls "$DST" | wc -l | xargs echo "pictures:"
du -sh "$DST"
