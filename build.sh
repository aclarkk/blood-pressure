#!/bin/sh
# Builds "build/Blood Pressure.app". Needs Blood and the Xcode Command Line Tools.
# Set SIGN_ID to a Developer ID to sign for distribution; the default signature is ad hoc.
# release.sh also sets VERSION and BUILD_NUMBER; without them the Info.plists are used as they are.
set -eu
cd "$(dirname "$0")"

blood=$(command -v blood || echo "$HOME/.blood/bin/blood")
sign_id=${SIGN_ID:--}
# Build with the version package.blood names. A newer Blood refuses an older pin unless told to.
export BLOOD_TOOLCHAIN="${BLOOD_TOOLCHAIN:-$(sed -n 's/^    toolchain: "\(.*\)"$/\1/p' package.blood)}"
app="build/Blood Pressure.app"
widget="$app/Contents/PlugIns/PressureWidget.appex"
target=arm64-apple-macos15.0

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Frameworks" "$app/Contents/Resources" "$widget/Contents/MacOS" "$widget/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp assets/icon.icns "$app/Contents/Resources/icon.icns"
cp widget/Info.plist "$widget/Contents/Info.plist"
for plist in "$app/Contents/Info.plist" "$widget/Contents/Info.plist"; do
    if [ -n "${VERSION:-}" ]; then plutil -replace CFBundleShortVersionString -string "$VERSION" "$plist"; fi
    if [ -n "${BUILD_NUMBER:-}" ]; then plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$plist"; fi
done
# The one copy of the fonts. The panel reads them from here too; the sandboxed widget can only read its own.
cp widget/fonts/* "$widget/Contents/Resources/"
cp -R widget/Metadata.appintents "$widget/Contents/Resources/"

# Optimized for size: nothing here is slow enough to need more. The parts don't depend on each other.
"$blood" build pressure.main --release --opt z --lto full -o "$app/Contents/MacOS/BloodPressure" &
main=$!
swiftc -Osize -wmo -target $target -module-name PressureReload -emit-library \
    -Xlinker -install_name -Xlinker @executable_path/../Frameworks/libPressureWidget.dylib \
    -o "$app/Contents/Frameworks/libPressureWidget.dylib" widget/Reload.swift &
reload=$!
swiftc -Osize -wmo -target $target -module-name PressureWidget -parse-as-library -application-extension \
    -Xlinker -e -Xlinker _NSExtensionMain \
    -o "$widget/Contents/MacOS/PressureWidget" widget/Widget.swift widget/Ink.swift widget/Press.swift &
extension=$!
wait $main
# After the app, because the two share a build cache.
"$blood" build pressure.command.main --release --opt z --lto full -o "$app/Contents/Helpers/pressure"
wait $reload
wait $extension
# Local symbols only help a debugger.
strip -x "$app/Contents/MacOS/BloodPressure" "$app/Contents/Helpers/pressure" "$app/Contents/Frameworks/libPressureWidget.dylib" "$widget/Contents/MacOS/PressureWidget"

if [ "$sign_id" = - ]; then set --; else set -- --options runtime --timestamp; fi
codesign --force --sign "$sign_id" "$@" "$app/Contents/Frameworks/libPressureWidget.dylib"
codesign --force --sign "$sign_id" "$@" --identifier app.bloodpressure.command "$app/Contents/Helpers/pressure"
codesign --force --sign "$sign_id" "$@" --entitlements widget/Widget.entitlements "$widget"
codesign --force --sign "$sign_id" "$@" "$app"
codesign --verify --strict --deep "$app"
echo "Built $app"
