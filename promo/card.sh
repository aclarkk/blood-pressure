#!/bin/sh
# Draws docs/card.png, the link preview image, from card.html. Needs Blood and Google Chrome.
set -eu
cd "$(dirname "$0")/.."
root=$PWD
blood=$(command -v blood || echo "$HOME/.blood/bin/blood")
export BLOOD_TOOLCHAIN="${BLOOD_TOOLCHAIN:-$(sed -n 's/^    toolchain: "\(.*\)"$/\1/p' package.blood)}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/app" "$work/docs" "$work/promo/build"
cp -R docs/fonts "$work/docs/"
cp promo/card.html "$work/promo/"
iconutil -c iconset assets/icon.icns -o "$work/icon.iconset"
cp "$work/icon.iconset/icon_512x512@2x.png" "$work/promo/build/icon.png"
# The real panel, drawn by the app's own code at 4x instead of the preview's 2x.
cp -R src widget package.blood package.lock "$work/app/"
cd "$work/app"
sed -i '' 's/600, 724, 8/1200, 1448, 8/; s/shift(c, 0.0, 724.0)/shift(c, 0.0, 1448.0)/; s/scale(c, 2.0, -2.0)/scale(c, 4.0, -4.0)/' src/preview.blood
"$blood" build pressure.preview.main -o preview
./preview "$work/promo/build/panel.png"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless --disable-gpu --hide-scrollbars \
    --allow-file-access-from-files --force-device-scale-factor=2 --virtual-time-budget=1500 \
    --window-size=1200,630 --screenshot="$root/docs/card.png" "file://$work/promo/card.html" 2>/dev/null
echo "Drew docs/card.png"
