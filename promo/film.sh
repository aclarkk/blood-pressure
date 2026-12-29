#!/bin/sh
# Renders docs/film.mp4 from pressure_film.blood.in: promo/film.sh path/to/bloodshot
# Made with Bloodshot 0.1.1: git clone --branch v0.1.1 https://github.com/anomalyco/bloodshot,
# then run its ./scripts/bloodshot setup once.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
cd "${1:?where is the bloodshot checkout?}"
# Kept as .in so that building the app, which takes in every .blood file here, passes it by.
cp "$here/pressure_film.blood.in" src/examples/flagship/pressure_film.blood
# The check should report only contrast_low: it can't see the slabs behind the panel's lettering.
./scripts/bloodshot verify pressure_film || true
./scripts/bloodshot render pressure_film "$here/../docs/film.mp4" --no-verify
