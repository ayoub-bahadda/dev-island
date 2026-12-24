#!/bin/sh
# Renders the release film: the app draws every frame and plays every
# instrument; the narration (film/voice.wav) comes from film/voice.py.
# usage: film/make.sh [OUT.mp4 [STILL_DIR SECOND...]]
set -eu
cd "$(dirname "$0")/.."
app=build/dev-island
out=${1:-build/dev-island-film.mp4}
[ $# -gt 0 ] && shift
xcrun swiftc -O film/encode.swift -o build/encode
"$app" --film-score build/film.wav film/voice.wav
"$app" --film | build/encode build/film.wav "$out" "$@"
echo "$out"
