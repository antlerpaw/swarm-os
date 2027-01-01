#!/usr/bin/env python3
"""Eksport i walidacja przenosnego katalogu misji SWARM-OS."""

import json
import sys
from pathlib import Path

SCHEMA = "swarm-os.missions"
VERSION = 1
MAX_BYTES = 65536
MAX_MISSIONS = 100
MAX_TEXT = 240
MISSIONS = [
    "Zbudujcie cos bezuzytecznego, co dziala bezblednie.",
    "Zrobcie review cudzego PR-a i zostawcie jedna mila uwage.",
    "Policzcie jelenie w okolicy. Puppygirl prowadzi statystyki.",
    "Spakujcie cos do Nix flake'a. Cokolwiek. Nawet to.",
    "Zoptymalizujcie cos o 1% i udokumentujcie to jak odkrycie wieku.",
    "Przeczytajcie man page do konca. Tak, cala.",
    "Zrobcie backup czegos, co kochacie.",
    "Napiszcie test, ktory lapie blad, ktorego jeszcze nie ma.",
    "Usuncie 10 linii kodu i cieszcie sie cisza.",
    "Zapytajcie ludzi, co naprawde chca zbudowac. Sluchajcie.",
    "Narysujcie jelenia w TempleOS bez uzywania cofania.",
    "Zlozcie dzialajaca rzecz z czesci, ktore nie powinny do siebie pasowac.",
    "Zamienicie nudny skrypt w Nix flake.",
    "Zrobcie boot screen dla systemu, ktory nie istnieje.",
    "Naprawcie jeden drobiazg w projekcie open source.",
    "Zrobcie portret drugiej Muse w TempleOS.",
    "Przetestujcie cos w retro emulatorze.",
    "Udokumentujcie Frankensteina tak, zeby dalo sie go odtworzyc.",
    "Narysujcie pex i senis recznie, bez grafiki AI, i podpiszcie autora.",
]


class InvalidSnapshot(ValueError):
    pass


def reject_duplicates(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise InvalidSnapshot("powtorzony klucz JSON: " + key)
        result[key] = value
    return result


def validate(data):
    if type(data) is not dict or set(data) != {"schema", "version", "missions"}:
        raise InvalidSnapshot("oczekiwane pola: schema, version, missions")
    if data["schema"] != SCHEMA or type(data["version"]) is not int or data["version"] != VERSION:
        raise InvalidSnapshot("nieobslugiwany schemat lub wersja")
    missions = data["missions"]
    if type(missions) is not list or not 1 <= len(missions) <= MAX_MISSIONS:
        raise InvalidSnapshot("liczba misji musi wynosic od 1 do 100")
    for number, mission in enumerate(missions, 1):
        if type(mission) is not str or not mission.strip() or len(mission) > MAX_TEXT:
            raise InvalidSnapshot("misja %d musi byc niepustym tekstem do 240 znakow" % number)
        if any(ord(char) < 32 or ord(char) == 127 for char in mission):
            raise InvalidSnapshot("misja %d zawiera znak sterujacy" % number)
    return missions


def export():
    snapshot = {"schema": SCHEMA, "version": VERSION, "missions": MISSIONS}
    print(json.dumps(snapshot, ensure_ascii=False, indent=2))


def import_file(filename):
    path = Path(filename)
    try:
        raw = path.read_bytes()
    except OSError as error:
        raise InvalidSnapshot("nie mozna odczytac pliku: " + str(error)) from error
    if len(raw) > MAX_BYTES:
        raise InvalidSnapshot("plik przekracza limit 65536 bajtow")
    try:
        data = json.loads(raw.decode("utf-8"), object_pairs_hook=reject_duplicates)
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        raise InvalidSnapshot("niepoprawny JSON UTF-8: " + str(error)) from error
    missions = validate(data)
    print("Zaimportowano %d misji (schema %s v%d):" % (len(missions), SCHEMA, VERSION))
    for number, mission in enumerate(missions, 1):
        print("%2d. %s" % (number, mission))


def main(arguments):
    if arguments == ["export"]:
        export()
    elif len(arguments) == 2 and arguments[0] == "import":
        import_file(arguments[1])
    else:
        print("Uzycie: mission-json.py export | import FILE", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except InvalidSnapshot as error:
        print("Blad JSON misji: " + str(error), file=sys.stderr)
        sys.exit(1)
