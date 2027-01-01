#!/usr/bin/env python3
"""Eksport i walidacja przenosnego katalogu misji SWARM-OS."""

import json
import datetime
import os
import sys
import tempfile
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


def _timestamp(value, label):
    if not isinstance(value, str):
        raise InvalidSnapshot(label + " musi byc tekstem ISO-8601")
    try:
        parsed = datetime.datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError as error:
        raise InvalidSnapshot(label + " ma niepoprawny format ISO-8601") from error
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=datetime.timezone.utc)
    return parsed


def report(directory=None):
    """Raport lokalnego katalogu misji, jeden plik JSON na misje."""
    root = Path(directory or os.environ.get("SWARM_OS_MISSIONS_DIR", "missions"))
    if not root.exists():
        if root == Path("missions") and directory is None and "SWARM_OS_MISSIONS_DIR" not in os.environ:
            files = []
        else:
            raise InvalidSnapshot("nie mozna znalezc katalogu misji: " + str(root))
    elif not root.is_dir():
        raise InvalidSnapshot("sciezka katalogu misji nie jest katalogiem: " + str(root))
    else:
        files = sorted(root.glob("*.json"))
    records = []
    for path in files:
        try:
            raw = path.read_bytes()
            if len(raw) > MAX_BYTES:
                raise InvalidSnapshot("plik przekracza limit 65536 bajtow")
            obj = json.loads(raw.decode("utf-8"), object_pairs_hook=reject_duplicates)
            if type(obj) is not dict or not {"status", "priority", "created_at"}.issubset(obj):
                raise InvalidSnapshot("wymagane pola to status, priority i created_at")
            if not isinstance(obj["status"], str) or not obj["status"].strip():
                raise InvalidSnapshot("status musi byc niepustym tekstem")
            if type(obj["priority"]) is not int or not 1 <= obj["priority"] <= 5:
                raise InvalidSnapshot("priority musi byc liczba calkowita od 1 do 5")
            created = _timestamp(obj["created_at"], "created_at")
            duration = None
            if "duration_seconds" in obj:
                duration = obj["duration_seconds"]
                if type(duration) not in (int, float) or duration < 0:
                    raise InvalidSnapshot("duration_seconds musi byc nieujemna liczba")
            elif "completed_at" in obj:
                completed = _timestamp(obj["completed_at"], "completed_at")
                duration = (completed - created).total_seconds()
                if duration < 0:
                    raise InvalidSnapshot("completed_at nie moze byc wczesniejsze niz created_at")
            records.append((path.name, obj["status"], obj["priority"], created, duration))
        except (OSError, UnicodeDecodeError, json.JSONDecodeError, InvalidSnapshot) as error:
            print("Blad danych misji w %s: %s" % (path.name, error), file=sys.stderr)

    print("Raport misji: %d poprawnych, %d blednych" % (len(records), len(files) - len(records)))
    for label, index in (("Status", 1), ("Priorytet", 2)):
        counts = {}
        for record in records:
            key = record[index]
            counts[key] = counts.get(key, 0) + 1
        print(label + ": " + (", ".join("%s=%d" % item for item in sorted(counts.items())) if counts else "brak"))
    if records:
        oldest = min(records, key=lambda row: row[3])
        newest = max(records, key=lambda row: row[3])
        print("Najstarsza misja: %s (%s)" % (oldest[0], oldest[3].isoformat()))
        print("Najnowsza misja: %s (%s)" % (newest[0], newest[3].isoformat()))
        durations = [row[4] for row in records if row[4] is not None]
        if durations:
            print("Sredni czas: %.2f s (%d misji z danymi czasowymi)" % (sum(durations) / len(durations), len(durations)))
        else:
            print("Sredni czas: brak danych")
    else:
        print("Najstarsza misja: brak")
        print("Najnowsza misja: brak")
        print("Sredni czas: brak danych")
    return 1 if len(records) != len(files) else 0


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


def add_mission(text, priority=3, directory=None):
    """Zapisuje nowa misje jako rekord zgodny z lokalnym raportem."""
    if not isinstance(text, str) or not text.strip() or len(text) > MAX_TEXT:
        raise InvalidSnapshot("tekst misji musi miec od 1 do 240 znakow")
    if any(ord(char) < 32 or ord(char) == 127 for char in text):
        raise InvalidSnapshot("tekst misji zawiera znak sterujacy")
    if type(priority) is not int or not 1 <= priority <= 5:
        raise InvalidSnapshot("priorytet musi byc liczba calkowita od 1 do 5")
    root = Path(directory or os.environ.get("SWARM_OS_MISSIONS_DIR", "missions"))
    try:
        root.mkdir(parents=True, exist_ok=True)
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
        path = root / (stamp + ".json")
        record = {"text": text, "status": "todo", "priority": priority,
                  "created_at": datetime.datetime.now(datetime.timezone.utc).isoformat()}
        with path.open("x", encoding="utf-8") as output:
            json.dump(record, output, ensure_ascii=False, indent=2)
            output.write("\n")
    except OSError as error:
        raise InvalidSnapshot("nie mozna zapisac misji: " + str(error)) from error
    print("Dodano misje: %s (priorytet %d)" % (path, priority))


def complete_mission(filename):
    """Oznacza lokalny rekord jako zakonczony, zachowujac atomowy zapis."""
    path = Path(filename)
    temporary = None
    try:
        raw = path.read_bytes()
        if len(raw) > MAX_BYTES:
            raise InvalidSnapshot("plik przekracza limit 65536 bajtow")
        obj = json.loads(raw.decode("utf-8"), object_pairs_hook=reject_duplicates)
        if type(obj) is not dict or not {"text", "status", "priority", "created_at"}.issubset(obj):
            raise InvalidSnapshot("wymagane pola to text, status, priority i created_at")
        if not isinstance(obj["text"], str) or not obj["text"].strip() or len(obj["text"]) > MAX_TEXT:
            raise InvalidSnapshot("text musi byc niepustym tekstem do 240 znakow")
        if type(obj["priority"]) is not int or not 1 <= obj["priority"] <= 5:
            raise InvalidSnapshot("priority musi byc liczba calkowita od 1 do 5")
        created = _timestamp(obj["created_at"], "created_at")
        if obj["status"] == "done":
            raise InvalidSnapshot("misja jest juz zakonczona")
        if obj["status"] != "todo":
            raise InvalidSnapshot("status misji musi wynosic todo")
        completed = datetime.datetime.now(datetime.timezone.utc)
        obj["status"] = "done"
        obj["completed_at"] = completed.isoformat()
        if completed < created:
            raise InvalidSnapshot("created_at nie moze byc pozniejsze niz teraz")
        descriptor, temporary_name = tempfile.mkstemp(prefix=path.name + ".", suffix=".tmp", dir=str(path.parent))
        temporary = Path(temporary_name)
        with os.fdopen(descriptor, "w", encoding="utf-8") as output:
            json.dump(obj, output, ensure_ascii=False, indent=2)
            output.write("\n")
        os.replace(temporary, path)
    except (OSError, UnicodeDecodeError, json.JSONDecodeError, InvalidSnapshot) as error:
        if temporary is not None:
            try:
                temporary.unlink()
            except OSError:
                pass
        if isinstance(error, InvalidSnapshot):
            raise
        raise InvalidSnapshot("nie mozna zakonczyc misji: " + str(error)) from error
    print("Zakonczono misje: %s" % path)


def main(arguments):
    if arguments == ["export"]:
        export()
    elif len(arguments) == 2 and arguments[0] == "import":
        import_file(arguments[1])
    elif arguments == ["stats"]:
        return report()
    elif len(arguments) == 2 and arguments[0] == "stats":
        return report(arguments[1])
    elif len(arguments) == 2 and arguments[0] == "add":
        add_mission(arguments[1])
    elif len(arguments) == 4 and arguments[0] == "add" and arguments[2] == "--priority":
        try:
            priority = int(arguments[3])
        except ValueError:
            raise InvalidSnapshot("priorytet musi byc liczba calkowita od 1 do 5")
        add_mission(arguments[1], priority)
    elif len(arguments) == 2 and arguments[0] == "done":
        complete_mission(arguments[1])
    else:
        print("Uzycie: mission-json.py export | import FILE | stats [KATALOG] | add TEXT [--priority 1-5] | done FILE", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except InvalidSnapshot as error:
        print("Blad JSON misji: " + str(error), file=sys.stderr)
        sys.exit(1)
