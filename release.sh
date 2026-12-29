#!/bin/sh
# Tests, builds, signs, notarizes and zips the app for a GitHub release. It publishes nothing.
#
#   SIGN_ID="Developer ID Application: Name (TEAMID)" ./release.sh 0.1.0
#   ./release.sh 0.1.0-beta.6      # without SIGN_ID, a beta is ad hoc signed and macOS will block it
#
# Notarizing uses the credentials saved once with
#   xcrun notarytool store-credentials blood-pressure
# Set NOTARY_PROFILE to use another name.
set -eu
cd "$(dirname "$0")"

fail() { echo "release.sh: $*" >&2; exit 1; }

release=${1:?which version?}
echo "$release" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-beta\.[0-9]+)?$' || fail "'$release' isn't like 0.1.0 or 0.1.0-beta.1"
# macOS takes only numbers here, so a beta carries the version it leads to.
VERSION=${release%%-*}
grep -q "^    version: \"$VERSION\"$" package.blood || fail "package.blood has a different version from $VERSION"
[ -z "$(git status --porcelain)" ] || fail "commit your changes first"
[ "$(git rev-parse --is-shallow-repository)" = false ] || fail "the build number counts commits, so this needs a full clone"
# Goes up with every commit, so each release replaces the last.
BUILD_NUMBER=$(git rev-list --count HEAD)
export VERSION BUILD_NUMBER

SIGN_ID=${SIGN_ID:--}
export SIGN_ID
profile=${NOTARY_PROFILE:-blood-pressure}
if [ "$SIGN_ID" = - ]; then
    [ "$release" != "$VERSION" ] || fail "only a beta can go out unsigned; set SIGN_ID"
else
    xcrun notarytool history --keychain-profile "$profile" >/dev/null || fail "can't use the notary credentials called '$profile'"
fi

blood=$(command -v blood || echo "$HOME/.blood/bin/blood")
BLOOD_TOOLCHAIN=$(sed -n 's/^    toolchain: "\(.*\)"$/\1/p' package.blood)
export BLOOD_TOOLCHAIN
"$blood" test
./build.sh

cd build
app="Blood Pressure.app"
zip="Blood-Pressure-$release.zip"
rm -f "$zip" "$zip.sha256"
# ditto keeps the code signature intact; plain zip may not.
pack() { ditto -c -k --zlibCompressionLevel 9 --keepParent "$app" "$1"; }

if [ "$SIGN_ID" != - ]; then
    upload=$(mktemp -d)
    trap 'rm -rf "$upload"' EXIT
    pack "$upload/app.zip"
    xcrun notarytool submit "$upload/app.zip" --keychain-profile "$profile" --wait 2>&1 | tee "$upload/log"
    grep -q 'status: Accepted' "$upload/log" ||
        fail "Apple didn't accept it. See why: xcrun notarytool log <id above> --keychain-profile $profile"
    # Attaches Apple's ticket, so the first launch works offline. The zip has to be made after this.
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    spctl --assess --type execute --verbose=2 "$app"
fi

pack "$zip"
shasum -a 256 "$zip" | tee "$zip.sha256"
echo "Built $release, build $BUILD_NUMBER, from $(git rev-parse --short HEAD)"
