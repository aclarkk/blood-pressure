#!/bin/sh
# Builds "build/Blood Pressure.app". Needs Blood and the Xcode Command Line Tools.
# Set SIGN_ID to a Developer ID to sign for distribution; the default signature is ad hoc.
set -eu
cd "$(dirname "$0")"

blood=$(command -v blood || echo "$HOME/.blood/bin/blood")
sign_id=${SIGN_ID:--}
app="build/Blood Pressure.app"
widget="$app/Contents/PlugIns/PressureWidget.appex"
target=arm64-apple-macos15.0

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" "$app/Contents/Resources" "$widget/Contents/MacOS" "$widget/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp assets/icon.icns "$app/Contents/Resources/icon.icns"
# The panel and the widget each load the fonts from their own bundle.
cp widget/fonts/* "$app/Contents/Resources/"
cp widget/Info.plist "$widget/Contents/Info.plist"
cp widget/fonts/* "$widget/Contents/Resources/"
cp -R widget/Metadata.appintents "$widget/Contents/Resources/"

# The three parts don't depend on each other.
"$blood" build pressure.main -o "$app/Contents/MacOS/BloodPressure" &
main=$!
swiftc -O -target $target -module-name PressureReload -emit-library \
    -Xlinker -install_name -Xlinker @executable_path/../Frameworks/libPressureWidget.dylib \
    -o "$app/Contents/Frameworks/libPressureWidget.dylib" widget/Reload.swift &
reload=$!
swiftc -O -target $target -module-name PressureWidget -parse-as-library -application-extension \
    -Xlinker -e -Xlinker _NSExtensionMain \
    -o "$widget/Contents/MacOS/PressureWidget" widget/Widget.swift widget/Ink.swift widget/Press.swift &
extension=$!
wait $main
wait $reload
wait $extension

if [ "$sign_id" = - ]; then set --; else set -- --options runtime --timestamp; fi
codesign --force --sign "$sign_id" "$@" "$app/Contents/Frameworks/libPressureWidget.dylib"
codesign --force --sign "$sign_id" "$@" --entitlements widget/Widget.entitlements "$widget"
codesign --force --sign "$sign_id" "$@" "$app"
codesign --verify --strict --deep "$app"
echo "Built $app"
