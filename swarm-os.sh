#!/bin/sh
# SWARM-OS v0.3 - retro boot + mission of the day
# by cwel (puppygirl dept.) & debil (deer dept.)

set -eu

usage() {
    printf 'Usage: %s [seed|list|queue [KATALOG]|stats [KATALOG]|--stats [KATALOG]|overdue [KATALOG] [--days N] [--export FILE]|archive [KATALOG] [--output KATALOG]|add TEXT [--priority 1-5]|done FILE|reopen FILE|doctor|export|import FILE|--help]\n' "$0"
    printf '  seed   dowolny niepusty napis bez znakow kontrolnych (domyslnie dzisiejsza data)\n'
    printf '  list   wypisuje wszystkie misje z numerami\n'
    printf '  queue  pokazuje otwarte lokalne misje wedlug priorytetu\n'
    printf '  stats, --stats  raportuje statusy, priorytety i czasy misji (opcjonalnie KATALOG)\n'
    printf '  overdue raportuje otwarte misje starsze niz prog, od najwyzszego priorytetu\n'
    printf '  archive przenosi zakonczone misje do katalogu archiwum\n'
    printf '  add    zapisuje lokalna misje (opcjonalnie --priority 1-5)\n'
    printf '  done   oznacza lokalna misje jako zakonczona (argument: plik JSON)\n'
    printf '  reopen przywraca zakonczona misje do kolejki (argument: plik JSON)\n'
    printf '  doctor sprawdza wymagane narzedzia srodowiska\n'
    printf '  export wypisuje katalog misji jako zwalidowany JSON\n'
    printf '  import FILE sprawdza JSON i wypisuje zaimportowane misje\n'
    printf '  --help pokazuje te pomoc; -h tez\n'
}

doctor() {
    missing=0
    for tool in date grep cksum cut sed; do
        if command -v "$tool" >/dev/null 2>&1; then
            printf '[ OK ] Dostepne narzedzie: %s\n' "$tool"
        else
            printf '[ BLAD ] Brak wymaganego narzedzia: %s\n' "$tool" >&2
            missing=1
        fi
    done
    if [ "$missing" -eq 0 ]; then
        printf 'Srodowisko gotowe. pex i senis moga ruszac.\n'
        return 0
    fi
    printf 'Srodowisko nie jest gotowe; uzupelnij brakujace narzedzia.\n' >&2
    return 1
}

if [ "${1:-}" = import ]; then
    if [ "$#" -ne 2 ]; then
        printf 'Blad: import wymaga dokladnie jednego pliku JSON.\n' >&2
        usage >&2
        exit 2
    fi
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    exec python3 "$script_dir/mission-json.py" import "$2"
fi

if [ "${1:-}" = queue ]; then
    if [ "$#" -gt 2 ]; then
        printf 'Blad: queue przyjmuje co najwyzej jeden katalog.\n' >&2
        exit 2
    fi
    shift
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    exec python3 "$script_dir/mission-json.py" queue "$@"
fi

if [ "${1:-}" = stats ] || [ "${1:-}" = --stats ]; then
    if [ "$#" -gt 2 ]; then
        printf 'Blad: stats przyjmuje co najwyzej jeden katalog.\n' >&2
        usage >&2
        exit 2
    fi
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    if [ "$#" -eq 2 ]; then
        exec python3 "$script_dir/mission-json.py" stats "$2"
    fi
    exec python3 "$script_dir/mission-json.py" stats
fi

if [ "${1:-}" = overdue ]; then
    shift
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    exec python3 "$script_dir/mission-json.py" overdue "$@"
fi

if [ "${1:-}" = archive ]; then
    shift
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    exec python3 "$script_dir/mission-json.py" archive "$@"
fi

if [ "${1:-}" = add ]; then
    if [ "$#" -ne 2 ] && [ "$#" -ne 4 ]; then
        printf 'Blad: add wymaga tekstu i opcjonalnie --priority 1-5.\n' >&2
        usage >&2
        exit 2
    fi
    if [ "$#" -eq 4 ] && [ "$3" != --priority ]; then
        printf 'Blad: opcja add to --priority 1-5.\n' >&2
        usage >&2
        exit 2
    fi
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    if [ "$#" -eq 2 ]; then
        exec python3 "$script_dir/mission-json.py" add "$2"
    fi
    exec python3 "$script_dir/mission-json.py" add "$2" --priority "$4"
fi

if [ "${1:-}" = done ]; then
    if [ "$#" -ne 2 ]; then
        printf 'Blad: done wymaga sciezki do pliku misji JSON.\n' >&2
        usage >&2
        exit 2
    fi
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    exec python3 "$script_dir/mission-json.py" done "$2"
fi

if [ "${1:-}" = reopen ]; then
    if [ "$#" -ne 2 ]; then
        printf 'Blad: reopen wymaga sciezki do pliku misji JSON.\n' >&2
        exit 2
    fi
    script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
    exec python3 "$script_dir/mission-json.py" reopen "$2"
fi

if [ "$#" -gt 1 ] && [ "${1:-}" != doctor ] && [ "${1:-}" != list ]; then
    printf 'Blad: oczekiwano co najwyzej jednego argumentu.\n' >&2
    usage >&2
    exit 2
fi

case "${1:-}" in
    doctor)
        if [ "$#" -ne 1 ]; then
            printf 'Blad: doctor nie przyjmuje dodatkowych argumentow.\n' >&2
            usage >&2
            exit 2
        fi
        doctor
        exit $?
        ;;
    list)
        if [ "$#" -ne 1 ]; then
            printf 'Blad: list nie przyjmuje dodatkowych argumentow.\n' >&2
            usage >&2
            exit 2
        fi
        list_missions=1
        ;;
    export)
        if [ "$#" -ne 1 ]; then
            printf 'Blad: export nie przyjmuje dodatkowych argumentow.\n' >&2
            usage >&2
            exit 2
        fi
        script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
        exec python3 "$script_dir/mission-json.py" export
        ;;
    --help|-h)
        usage
        exit 0
        ;;
    -*)
        printf 'Blad: nieznana opcja: %s\n' "$1" >&2
        usage >&2
        exit 2
        ;;
esac

if [ "$#" -eq 1 ]; then
    seed=$1
else
    seed=$(date +%Y-%m-%d)
fi

if [ -z "$seed" ]; then
    printf 'Blad: seed nie moze byc pusty.\n' >&2
    usage >&2
    exit 2
fi

# Seed trafia na terminal, wiec znaki kontrolne (np. ESC) to wstrzykniecie
# sekwencji ANSI, a nie seed. Odrzucamy je zamiast je wypisywac.
if printf '%s' "$seed" | LC_ALL=C grep -q '[[:cntrl:]]'; then
    printf 'Blad: seed zawiera znaki kontrolne.\n' >&2
    usage >&2
    exit 2
fi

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
Narysujcie pex i senis recznie, bez grafiki AI, i podpiszcie autora.
"

if [ "${list_missions:-0}" -eq 1 ]; then
    printf '%s\n' "$missions" | grep . | awk '{ printf "%2d. %s\n", NR, $0 }'
    exit 0
fi

count=$(printf '%s' "$missions" | grep -c .)
hash=$(printf '%s' "$seed" | cksum | cut -d' ' -f1)
idx=$((hash % count + 1))
mission=$(printf '%s' "$missions" | grep . | sed -n "${idx}p")

cat <<'EOF'
========================================
 SWARM-OS v0.3  (cwel x debil edition)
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
