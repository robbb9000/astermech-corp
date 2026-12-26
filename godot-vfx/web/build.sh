#!/bin/bash
# Build the browser version into a folder: web/build.sh <godot binary> <output folder>
# The engine file is cut in two because the page host takes at most 32 MB a file; index.html joins it again.
set -e
here=$(cd "$(dirname "$0")" && pwd); out=$2; tmp=$(mktemp -d)
"$1" --headless --path "$here/.." --export-release Web "$tmp/engine.html"
mkdir -p "$out"
cp "$tmp"/engine.js "$tmp"/engine.audio*.js "$out"/
cp "$tmp/engine.pck" "$out/game.pck"
head -c 20000000 "$tmp/engine.wasm" > "$out/engine-1.wasm"
tail -c +20000001 "$tmp/engine.wasm" > "$out/engine-2.wasm"
sed -e "s/ENGINE_BYTES/$(stat -c %s "$tmp/engine.wasm")/" -e "s/GAME_BYTES/$(stat -c %s "$out/game.pck")/" "$here/index.html" > "$out/index.html"
rm -r "$tmp"
