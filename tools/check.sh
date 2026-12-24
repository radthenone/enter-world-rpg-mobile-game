#!/bin/sh
# Szybkie sprawdzenie gry: import zasobów i krótkie uruchomienie. Z argumentem 3d uruchamia wersję 3D.
# Wypisuje tylko błędy i podsumowanie, pełne logi zostają w build/logs.
# Zmienna GODOT wskazuje program Godota; bez niej skrypt pobiera go do ~/.cache/enter-world.
set -eu
cd "$(dirname "$0")/.."
version=4.8-stable
if [ -z "${GODOT:-}" ]; then
	GODOT="$HOME/.cache/enter-world/Godot_v${version}_linux.x86_64"
	if [ ! -x "$GODOT" ]; then
		dir=$(dirname "$GODOT")
		mkdir -p "$dir"
		curl -sSLfo "$dir/godot.zip" "https://github.com/godotengine/godot/releases/download/$version/Godot_v${version}_linux.x86_64.zip"
		unzip -qo "$dir/godot.zip" -d "$dir"
		rm "$dir/godot.zip"
	fi
fi
logs=build/logs
mkdir -p "$logs"
failed=0

# step NAZWA POLECENIE...: wyjście do logu, na ekran najwyżej 20 linii z błędami.
step() {
	name=$1
	shift
	code=0
	"$@" >"$logs/$name.log" 2>&1 || code=$?
	errors=$(grep -E 'ERROR|Parse Error|Failed' "$logs/$name.log" | sort -u | cut -c1-300 || true)
	if [ "$code" -ne 0 ] || [ -n "$errors" ]; then
		failed=1
		echo "$name: BŁĄD (kod $code), log: $logs/$name.log"
		if [ -n "$errors" ]; then echo "$errors" | head -20; else tail -n 5 "$logs/$name.log" | cut -c1-300; fi
	else
		echo "$name: ok"
	fi
}

step import "$GODOT" --headless --path . --import
if [ "${1:-}" = 3d ]; then
	step gra3d xvfb-run -a "$GODOT" --path . --audio-driver Dummy --quit-after 60 -- --3d
else
	step gra xvfb-run -a "$GODOT" --path . --audio-driver Dummy --quit-after 60
fi
echo "GODOT=$GODOT"
exit $failed
