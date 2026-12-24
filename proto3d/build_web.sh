#!/bin/sh
# Buduje próbkę 3D do build/web (strona artefaktu). GODOT wskazuje program Godota 4.8.
set -eu
cd "$(dirname "$0")"
GODOT="${GODOT:-godot}"
out=build/web
rm -rf "$out" && mkdir -p "$out"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release Web "$out/index.html"
sed "s/PCK_SIZE/$(wc -c <"$out/index.pck")/; s/WASM_SIZE/$(wc -c <"$out/index.wasm")/" web/index.html >"$out/index.html"
# Strona artefaktu nie podaje plików .pck, więc paczka idzie jako base64 w kilku skryptach.
split -b 15000000 -d -a 2 "$out/index.pck" "$out/part."
tags=
for part in "$out"/part.*; do
	name="pck${part##*.}.js"
	printf '(window.PCK_B64 ??= []).push("%s");\n' "$(base64 -w0 "$part")" >"$out/$name"
	tags="$tags<script src=\"$name\"></script>"
	rm "$part"
done
sed -i "s|<!-- PCK_PARTS -->|$tags|" "$out/index.html"
rm -f "$out"/index.pck "$out"/index.png "$out"/index.icon.png "$out"/index.apple-touch-icon.png
ls -l "$out"
