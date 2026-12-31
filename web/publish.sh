#!/bin/sh
# Puts the browser version on the website: https://clippt.github.io/TinyHeist/
# Run web/build.sh first. The gh-pages branch only holds the newest build.
set -e
cd "$(dirname "$0")/.."
test -f build/web/index.html
site=$(mktemp -d)
cp -R build/web/. "$site"
touch "$site/.nojekyll"
from=$(git rev-parse --short HEAD)
name=$(git config user.name) mail=$(git config user.email) url=$(git remote get-url origin)
git -C "$site" init -q -b gh-pages
git -C "$site" add -A
git -C "$site" -c user.name="$name" -c user.email="$mail" commit -q -m "Website built from $from"
git -C "$site" push -q --force "$url" gh-pages
rm -rf "$site"
