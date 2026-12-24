#!/bin/sh
# Buduje wersję przeglądarkową do build/web (np. do wstawienia na stronę artefaktu).
# Wymaga szablonów eksportu Web dla Godota 4.8. Zmienna GODOT wskazuje program Godota.
set -eu
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
out=build/web
rm -rf "$out" && mkdir -p "$out"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release Web "$out/index.html"
sed "s/PCK_SIZE/$(wc -c <"$out/index.pck")/; s/WASM_SIZE/$(wc -c <"$out/index.wasm")/" web/index.html >"$out/index.html"
# Strona artefaktu nie podaje plików .pck, więc paczka gry idzie jako base64 w skrypcie.
printf 'window.PCK_B64="%s";\n' "$(base64 -w0 "$out/index.pck")" >"$out/pck.js"
rm "$out"/index.pck "$out"/index.png "$out"/index.icon.png "$out"/index.apple-touch-icon.png
ls -l "$out"
