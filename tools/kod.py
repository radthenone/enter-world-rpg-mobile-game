#!/usr/bin/env python3
"""Czytanie kodu po kawałku (.gd i .py).

tools/kod.py PLIK            spis: klasy, sygnały, stałe i funkcje z numerami linii
tools/kod.py PLIK NAZWA...   tylko wybrane funkcje, klasy lub stałe
"""
import re
import signal
import sys

POCZATEK = re.compile(r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(?:async\s+)?"
                      r"(class_name|class|extends|signal|enum|const|func|def|var)\s+(\w+)")


def wciecie(linia):
    return len(linia) - len(linia.lstrip())


def bloki(linie):
    """(nazwa, numer pierwszej i ostatniej linii, czy w spisie)."""
    for i, linia in enumerate(linie):
        trafienie = POCZATEK.match(linia)
        if not trafienie:
            continue
        rodzaj, nazwa = trafienie.groups()
        # Zmienne i stałe wewnątrz funkcji nie należą do spisu.
        if rodzaj in ("var", "const") and wciecie(linia):
            continue
        koniec = i + 1
        while koniec < len(linie):
            dalej = linie[koniec]
            if dalej.strip() and wciecie(dalej) <= wciecie(linia) and dalej.lstrip()[0] not in ")]}":
                break
            koniec += 1
        while koniec > i + 1 and not linie[koniec - 1].strip():
            koniec -= 1
        yield nazwa, i + 1, koniec, rodzaj != "var"


def main():
    if hasattr(signal, "SIGPIPE"):
        signal.signal(signal.SIGPIPE, signal.SIG_DFL)  # bez błędu przy `| head`
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    with open(sys.argv[1], encoding="utf-8") as plik:
        linie = plik.read().splitlines()
    szukane = sys.argv[2:]
    if not szukane:
        print(f"{sys.argv[1]}: {len(linie)} linii")
        for _, od, do, w_spisie in bloki(linie):
            if w_spisie:
                zakres = f"{od}-{do}" if do > od else str(od)
                print(f"{zakres:>9}  {linie[od - 1].rstrip()[:110]}")
        return
    znalezione = set()
    for nazwa, od, do, _ in bloki(linie):
        if nazwa in szukane:
            znalezione.add(nazwa)
            # Komentarz ## nad definicją należy do niej.
            while od > 1 and linie[od - 2].lstrip().startswith("#"):
                od -= 1
            for nr in range(od, do + 1):
                print(f"{nr}\t{linie[nr - 1][:200]}")
    brak = [n for n in szukane if n not in znalezione]
    if brak:
        sys.exit("Nie znaleziono: " + ", ".join(brak))


if __name__ == "__main__":
    main()
