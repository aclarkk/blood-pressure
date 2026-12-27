#!/bin/sh
# Regenerates widget/Metadata.appintents, which tells macOS about the action in Press.swift.
# Needs the full Xcode. The result is committed so that build.sh doesn't.
set -eu
cd "$(dirname "$0")"
target=arm64-apple-macos15.0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo '["AppIntent"]' > "$work/protocols.json"
printf '%s\n' "$PWD/Widget.swift" "$PWD/Ink.swift" "$PWD/Press.swift" > "$work/sources"
echo "$work/values.swiftconstvalues" > "$work/values"
xcrun swiftc -O -wmo -target $target -module-name PressureWidget -parse-as-library -application-extension \
    -emit-const-values-path "$work/values.swiftconstvalues" \
    -Xfrontend -const-gather-protocols-file -Xfrontend "$work/protocols.json" \
    -c -o "$work/widget.o" Widget.swift Ink.swift Press.swift
xcrun appintentsmetadataprocessor --output "$work" --module-name PressureWidget \
    --toolchain-dir "$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain" \
    --sdk-root "$(xcrun --show-sdk-path)" --xcode-version "$(xcodebuild -version | awk '/Build/ {print $3}')" \
    --platform-family macOS --deployment-target 15.0 --target-triple $target \
    --source-file-list "$work/sources" --swift-const-vals-list "$work/values" --force
rm -rf Metadata.appintents
cp -R "$work/Metadata.appintents" .
