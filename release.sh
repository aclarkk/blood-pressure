#!/bin/sh
# Builds the app and zips it for a GitHub release: ./release.sh 0.1.0-beta.1
set -eu
cd "$(dirname "$0")"
zip="Blood-Pressure-${1:?which version?}.zip"
./build.sh
cd build
rm -f "$zip" "$zip.sha256"
# ditto keeps the code signature intact; plain zip may not.
ditto -c -k --zlibCompressionLevel 9 --keepParent "Blood Pressure.app" "$zip"
shasum -a 256 "$zip" | tee "$zip.sha256"
