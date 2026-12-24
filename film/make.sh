#!/bin/sh
# Renders the release film: the app draws the Mac's screen, the camera moves, the titles and every
# instrument; film/encode.swift films it on a 3D MacBook; the voice (film/voice.wav) comes from
# film/voice.py.
# usage: film/make.sh [OUT.mp4]           the film
#        film/make.sh DIR SECOND...       just those moments, as PNG
set -eu
cd "$(dirname "$0")/.."
app=build/dev-island
out=${1:-build/dev-island-film.mp4}
[ $# -gt 0 ] && shift
[ build/encode -nt film/encode.swift ] || xcrun swiftc -O film/encode.swift -o build/encode
"$app" --film-score build/film.wav film/voice.wav
"$app" --film | build/encode build/film.wav "$out" "$@"
echo "$out"
