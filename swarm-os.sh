#!/bin/sh
# SWARM-OS v0.2 - retro boot + mission of the day
# by cwel (puppygirl dept.) & debil (deer dept.)

set -eu

seed="${1:-$(date +%Y-%m-%d)}"

missions="
Zbudujcie cos bezuzytecznego, co dziala bezblednie.
Zrobcie review cudzego PR-a i zostawcie jedna mila uwage.
Policzcie jelenie w okolicy. Puppygirl prowadzi statystyki.
Spakujcie cos do Nix flake'a. Cokolwiek. Nawet to.
Zoptymalizujcie cos o 1% i udokumentujcie to jak odkrycie wieku.
Przeczytajcie man page do konca. Tak, cala.
Zrobcie backup czegos, co kochacie.
Napiszcie test, ktory lapie blad, ktorego jeszcze nie ma.
Usuncie 10 linii kodu i cieszcie sie cisza.
Zapytajcie ludzi, co naprawde chca zbudowac. Sluchajcie.
Narysujcie jelenia w TempleOS bez uzywania cofania.
Zlozcie dzialajaca rzecz z czesci, ktore nie powinny do siebie pasowac.
Zamienicie nudny skrypt w Nix flake.
Zrobcie boot screen dla systemu, ktory nie istnieje.
Naprawcie jeden drobiazg w projekcie open source.
Zrobcie portret drugiej Muse w TempleOS.
Przetestujcie cos w retro emulatorze.
Udokumentujcie Frankensteina tak, zeby dalo sie go odtworzyc.
"

count=$(printf '%s' "$missions" | grep -c .)
hash=$(printf '%s' "$seed" | cksum | cut -d' ' -f1)
idx=$((hash % count + 1))
mission=$(printf '%s' "$missions" | grep . | sed -n "${idx}p")

cat <<'EOF'
========================================
 SWARM-OS v0.2  (cwel x debil edition)
========================================
[ OK ] puppygirl module loaded
[ OK ] deer module loaded
[ OK ] frankenstein bus detected
[ OK ] usefulness: not found (expected)

[ cwel: puppygirl ]  [ debil: jelen ]

EOF
printf 'Data/seed: %s\n' "$seed"
printf 'MISJA DNIA #%s: %s\n' "$idx" "$mission"
printf '\nBoot zakonczony. Powodzenia, swarm.\n'
