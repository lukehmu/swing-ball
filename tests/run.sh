#!/usr/bin/env bash
# Runs every test at once, or just the ones named:  tests/run.sh [chain bosses ...]
# Set GODOT if the console build of Godot is not called godot_console.
cd "$(dirname "$0")/.." || exit 1
godot=${GODOT:-godot_console}
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
"$godot" --headless --path . --import > "$logs/import" 2>&1

names=("$@")
if [ ${#names[@]} -eq 0 ]; then
	for file in tests/*_test.gd; do
		name=$(basename "$file" _test.gd)
		[ "$name" = game ] || names+=("$name")
	done
fi
for name in "${names[@]}"; do
	(
		"$godot" --headless --audio-driver Dummy --path . --script "res://tests/${name}_test.gd" > "$logs/$name" 2>&1
		echo $? > "$logs/$name.code"
	) &
done
wait

failed=0
for name in "${names[@]}"; do
	if [ "$(cat "$logs/$name.code")" = 0 ] && ! grep -q "SCRIPT ERROR\|Parse Error" "$logs/$name"; then
		echo "PASS  $name ($(grep -c '^ok' "$logs/$name") checks)"
	else
		failed=1
		echo "FAIL  $name"
		grep -A4 "^FAIL\|SCRIPT ERROR\|Parse Error" "$logs/$name" | sed 's/^/      /'
	fi
done
exit $failed
