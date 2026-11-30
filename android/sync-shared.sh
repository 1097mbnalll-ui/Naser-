#!/usr/bin/env bash
# Copies what the TV app shares with the iPhone app: the catalog, نفحات, the fonts and the portrait.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
res="$here/../NabaAzim/Resources"
main="$here/app/src/main"
mkdir -p "$main/assets" "$main/res/font" "$main/res/drawable-nodpi"
cp "$res/catalog.json" "$res/nafahat.json" "$main/assets/"
cp "$res/Fonts/NotoNaskhArabic-Bold.ttf" "$main/res/font/naskh.ttf"
cp "$res/Fonts/ArefRuqaa-Bold.ttf" "$main/res/font/ruqaa.ttf"
cp "$res/Fonts/KFGQPC-Hafs.otf" "$main/res/font/hafs.otf"
cp "$res/Assets.xcassets/Portrait.imageset/portrait.jpg" "$main/res/drawable-nodpi/portrait.jpg"
