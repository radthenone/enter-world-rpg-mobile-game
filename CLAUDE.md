# Enter World

Mobilne fantasy RPG w Godot 4.8 (GDScript). Świat jest izometryczny 2D z grafiką z Blendera, a postacie to żywe modele 3D w stylu anime.
Kod, komentarze, dokumentacja i odpowiedzi są po polsku.

## Zasada dokumentacji (obowiązuje przy każdym zadaniu)

1. **Przed pracą** przeczytaj pliki z `docs/`, które dotyczą zadania (spis niżej).
2. **Po każdej zmianie** zaktualizuj te pliki w tym samym pull requeście. Nowy temat to nowy plik w `docs/`
   i jeden wiersz w tabeli. Decyzje właściciela zapisuj w `docs/decyzje.md`.
3. **Nie rozbudowuj tego pliku.** To tylko „co i jak” z odnośnikami, szczegóły trafiają do `docs/`.
4. Opisuj stan obecny, nie historię zmian (od tego jest git).

## Spis

| Kiedy czytać | Plik |
| --- | --- |
| zawsze przy kodzie: sceny, foldery, zapisy, styki systemów | [docs/architektura.md](docs/architektura.md) |
| kreator, wygląd, ekwipunek, przedmioty | [docs/postac-i-ekwipunek.md](docs/postac-i-ekwipunek.md) |
| walka, role, skille, potwory, HUD i sterowanie | [docs/walka.md](docs/walka.md) |
| mapa, miasta, wnętrza, mieszkańcy, zamki, tawerny, gildie | [docs/swiat.md](docs/swiat.md) |
| towarzysze, misje, głód, obóz, zapis gry | [docs/druzyna-i-oboz.md](docs/druzyna-i-oboz.md) |
| lochy, bossowie, łupy | [docs/lochy.md](docs/lochy.md) |
| zawsze: jak nie marnować tokenów (ciche skrypty, szukanie, obrazy) | [docs/oszczedzanie.md](docs/oszczedzanie.md) |
| postacie i potwory jako modele 3D w świecie 2D | [docs/3d.md](docs/3d.md) |
| generowanie grafiki (Blender) i licencje | [docs/grafika.md](docs/grafika.md) |
| uruchamianie, testy, buildy (web, APK) | [docs/uruchamianie.md](docs/uruchamianie.md) |
| czego chce właściciel i co jeszcze niepotwierdzone | [docs/decyzje.md](docs/decyzje.md) |

[README.md](README.md) to opis gry dla graczy i instrukcja instalacji.

## W skrócie

- Szukaj przez `rg -n -M 200 wzór .` (albo `git grep`), nie `grep -r`: generowane pliki mają linie po 200 KB.
- Start: `godot --path .`.
- Logika (ruch, walka, skille, łupy) jest w 2D. `scripts/figures/` tylko pokazuje postacie.
- Pliki `.import` i `.uid` commituj razem z plikami, których dotyczą.
- Repozytorium jest publiczne: żadnych kluczy, haseł ani zasobów bez wolnej licencji.
