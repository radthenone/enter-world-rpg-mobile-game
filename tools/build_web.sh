#!/bin/sh
# Buduje wersję przeglądarkową do build/web (np. do wstawienia na stronę artefaktu).
# Z argumentem 3d buduje wersję 3D do build/web3d (preset „Web 3D”).
# Wymaga szablonów eksportu Web dla Godota 4.8. Zmienna GODOT wskazuje program Godota.
set -eu
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
preset=Web out=build/web title="Enter World"
if [ "${1:-}" = 3d ]; then preset="Web 3D" out=build/web3d title="Enter World 3D"; fi
rm -rf "$out" && mkdir -p "$out"
# Godot wypisuje ponad tysiąc linii postępu, więc na ekran idą tylko błędy i koniec logu nieudanego kroku.
log="$out.log"
"$GODOT" --headless --path . --import >"$log" 2>&1 || { tail -n 20 "$log"; exit 1; }
"$GODOT" --headless --path . --export-release "$preset" "$out/index.html" >>"$log" 2>&1 || { tail -n 20 "$log"; exit 1; }
grep -E 'ERROR|Parse Error' "$log" | sort -u | head -n 20 || true
sed "s/<title>.*</<title>$title</; s/<strong>Enter World</<strong>$title</; s/PCK_SIZE/$(wc -c <"$out/index.pck")/; s/WASM_SIZE/$(wc -c <"$out/index.wasm")/" web/index.html >"$out/index.html"
# Strona artefaktu nie podaje plików .pck i ma limit 32 MB na plik, więc paczka gry idzie
# jako base64 w kilku skryptach. Rozmiar części dzieli się przez 3, żeby dały się dekodować osobno.
split -b 15000000 -d -a 2 "$out/index.pck" "$out/part."
tags=
for part in "$out"/part.*; do
	name="pck${part##*.}.js"
	printf '(window.PCK_B64 ??= []).push("%s");\n' "$(base64 -w0 "$part")" >"$out/$name"
	tags="$tags<script src=\"$name\"></script>"
	rm "$part"
done
sed -i "s|<!-- PCK_PARTS -->|$tags|" "$out/index.html"
rm "$out"/index.pck "$out"/index.png "$out"/index.icon.png "$out"/index.apple-touch-icon.png
ls -l "$out"
