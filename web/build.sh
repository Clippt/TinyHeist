#!/bin/sh
# Builds the browser version into build/web. Needs Godot 4.8 with its web export template.
set -e
cd "$(dirname "$0")/.."
rm -rf build/web
mkdir -p build/web
touch build/.gdignore
"${GODOT:-godot}" --headless --path . --export-release Web build/web/game.html
"${GODOT:-godot}" --headless --path . -s tools/build_extra_pack.gd -- build/web/extra.pck
sizes=$(sed -n 's/.*"fileSizes":\({[^}]*}\).*/\1/p' build/web/game.html)
sed "s|/\*FILE_SIZES\*/{}|$sizes|" web/index.html > build/web/index.html
cp web/room.jpg web/logo.png build/web/
# Our own page replaces Godot's, so its page and icons are not needed.
rm -f build/web/game.html build/web/game.png build/web/game.icon.png build/web/game.apple-touch-icon.png
