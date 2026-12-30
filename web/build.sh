#!/usr/bin/env bash
# Builds the web version into build/web. With --publish, also puts it on GitHub Pages.
# Set GODOT if the console build of Godot is not called godot_console.
set -e
cd "$(dirname "$0")/.."
godot=${GODOT:-godot_console}
out=build/web
rm -rf "$out" && mkdir -p "$out"
"$godot" --headless --path . --import > /dev/null 2>&1
"$godot" --headless --path . --export-release "Web" "$out/index.html"
cp ui/fonts/lilita_one.ttf "$out/font.ttf"
touch "$out/.nojekyll"
[ -s "$out/index.wasm" ] && [ -s "$out/index.pck" ]

if [ "$1" = "--publish" ]; then
	# One commit without history, or every build would add to the size of the repo.
	index=$(mktemp -u)
	export GIT_INDEX_FILE="$index"
	git --work-tree="$out" add --all --force .
	commit=$(git commit-tree "$(git write-tree)" -m "Publish the web version")
	rm -f "$index"
	git push --force origin "$commit:refs/heads/gh-pages"
fi
