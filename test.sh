#!/bin/sh
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
target=$script_dir/swarm-os.sh
tmpdir=${TMPDIR:-/tmp}/swarm-os-test.$$
failures=0

mkdir "$tmpdir"
trap 'rm -rf "$tmpdir"' EXIT HUP INT TERM

pass() {
    printf 'PASS: %s\n' "$1"
}

fail() {
    printf 'FAIL: %s\n' "$1"
    failures=$((failures + 1))
}

run_case() {
    name=$1
    expected_status=$2
    shift 2
    set +e
    "$target" "$@" >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    actual_status=$?
    set -e
    if [ "$actual_status" -eq "$expected_status" ]; then
        pass "$name"
    else
        fail "$name (oczekiwano kodu $expected_status, otrzymano $actual_status)"
    fi
}

if [ ! -x "$target" ]; then
    fail 'swarm-os.sh istnieje i jest wykonywalny'
else
    run_case 'brak argumentu wypisuje MISJA DNIA' 0
    if grep -q 'MISJA DNIA' "$tmpdir/stdout"; then
        pass 'brak argumentu wypisuje MISJA DNIA'
    else
        fail 'brak argumentu wypisuje MISJA DNIA'
    fi

    "$target" 2026-12-31 >"$tmpdir/seed-first" 2>"$tmpdir/stderr" || first_status=$?
    first_status=${first_status:-0}
    "$target" 2026-12-31 >"$tmpdir/seed-second" 2>"$tmpdir/stderr" || second_status=$?
    second_status=${second_status:-0}
    if [ "$first_status" -eq 0 ] && [ "$second_status" -eq 0 ] && cmp -s "$tmpdir/seed-first" "$tmpdir/seed-second"; then
        pass 'ten sam seed 2026-12-31 daje identyczny wynik'
    else
        fail 'ten sam seed 2026-12-31 daje identyczny wynik'
    fi

    for option in --help -h; do
        run_case "$option kończy się kodem 0 i wypisuje Usage" 0 "$option"
        if grep -q 'Usage' "$tmpdir/stdout"; then
            pass "$option wypisuje Usage"
        else
            fail "$option wypisuje Usage"
        fi
    done

    run_case 'export wypisuje poprawny JSON' 0 export
    if python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["schema"] == "swarm-os.missions" and d["version"] == 1 and len(d["missions"]) == 19' "$tmpdir/stdout"; then
        pass 'export ma poprawny schemat i 19 misji'
    fi
    cp "$tmpdir/stdout" "$tmpdir/export.json"
    run_case 'import przyjmuje eksportowany JSON' 0 import "$tmpdir/export.json"
    if grep -q '^Zaimportowano 19 misji' "$tmpdir/stdout"; then
        pass 'import wypisuje podsumowanie importu'
    else
        fail 'import wypisuje podsumowanie importu'
    fi
    printf '{nie-json' >"$tmpdir/bad.json"
    run_case 'import odrzuca bledny JSON' 1 import "$tmpdir/bad.json"
    printf '{"schema":"swarm-os.missions","version":1,"missions":[]}' >"$tmpdir/empty.json"
    run_case 'import odrzuca pusta liste misji' 1 import "$tmpdir/empty.json"
    printf '{"schema":"swarm-os.missions","version":1,"missions":["x"],"extra":true}' >"$tmpdir/extra.json"
    run_case 'import odrzuca nieznane pola schematu' 1 import "$tmpdir/extra.json"
    printf '{"schema":"swarm-os.missions","version":1,"missions":["x"],"version":1}' >"$tmpdir/duplicate.json"
    run_case 'import odrzuca powtorzone klucze JSON' 1 import "$tmpdir/duplicate.json"
    python3 -c 'import json,sys; json.dump({"schema":"swarm-os.missions","version":1,"missions":["x"]*101},open(sys.argv[1],"w"))' "$tmpdir/too-many.json"
    run_case 'import odrzuca przekroczenie limitu misji' 1 import "$tmpdir/too-many.json"
    python3 -c 'import json,sys; json.dump({"schema":"swarm-os.missions","version":1,"missions":["x"*241]},open(sys.argv[1],"w"))' "$tmpdir/too-long.json"
    run_case 'import odrzuca tekst misji za dlugi' 1 import "$tmpdir/too-long.json"
    head -c 65537 /dev/zero >"$tmpdir/too-large.json"
    run_case 'import odrzuca plik ponad limit bajtow' 1 import "$tmpdir/too-large.json"
    run_case 'import bez pliku konczy sie kodem 2' 2 import
    run_case 'export z argumentem konczy sie kodem 2' 2 export extra

    mkdir "$tmpdir/missions-empty"
    run_case 'stats pustego katalogu konczy sie kodem 0' 0 stats "$tmpdir/missions-empty"
    if grep -q 'Raport misji: 0 poprawnych, 0 blednych' "$tmpdir/stdout" && grep -q 'Najstarsza misja: brak' "$tmpdir/stdout"; then
        pass 'stats pustego katalogu pokazuje puste podsumowanie'
    else
        fail 'stats pustego katalogu pokazuje puste podsumowanie'
    fi

    mkdir "$tmpdir/missions-mixed"
    cat >"$tmpdir/missions-mixed/a.json" <<'EOF'
{"status":"todo","priority":1,"created_at":"2026-01-01T00:00:00Z","completed_at":"2026-01-01T00:01:00Z"}
EOF
    cat >"$tmpdir/missions-mixed/b.json" <<'EOF'
{"status":"done","priority":3,"created_at":"2026-01-03T00:00:00Z","duration_seconds":120}
EOF
    cat >"$tmpdir/missions-mixed/c.json" <<'EOF'
{"status":"todo","priority":3,"created_at":"2026-01-02T00:00:00Z"}
EOF
    run_case 'stats roznych statusow konczy sie kodem 0' 0 stats "$tmpdir/missions-mixed"
    if grep -q 'Status: done=1, todo=2' "$tmpdir/stdout" && grep -q 'Priorytet: 1=1, 3=2' "$tmpdir/stdout"; then
        pass 'stats zlicza statusy i priorytety'
    else
        fail 'stats zlicza statusy i priorytety'
    fi
    cp "$tmpdir/stdout" "$tmpdir/stats-expected"
    run_case '--stats raportuje wskazany katalog' 0 --stats "$tmpdir/missions-mixed"
    if cmp -s "$tmpdir/stats-expected" "$tmpdir/stdout"; then
        pass '--stats daje taki sam raport jak stats'
    else
        fail '--stats daje taki sam raport jak stats'
    fi
    SWARM_OS_MISSIONS_DIR="$tmpdir/missions-mixed" "$target" --stats >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    if cmp -s "$tmpdir/stats-expected" "$tmpdir/stdout"; then
        pass '--stats korzysta z katalogu ze zmiennej srodowiska'
    else
        fail '--stats korzysta z katalogu ze zmiennej srodowiska'
    fi
    run_case '--stats odrzuca nadmiarowe argumenty' 2 --stats "$tmpdir/missions-mixed" extra
    run_case '--stats odrzuca nieistniejacy katalog' 1 --stats "$tmpdir/missing"
    run_case 'stats przywraca raport do dalszych kontroli' 0 stats "$tmpdir/missions-mixed"
    if grep -q 'Najstarsza misja: a.json' "$tmpdir/stdout" && grep -q 'Najnowsza misja: b.json' "$tmpdir/stdout" && grep -q 'Sredni czas: 90.00 s' "$tmpdir/stdout"; then
        pass 'stats raportuje skrajne daty i sredni czas'
    else
        fail 'stats raportuje skrajne daty i sredni czas'
    fi
    run_case 'stats odrzuca nadmiarowe argumenty' 2 stats "$tmpdir/missions-mixed" extra
    if grep -q 'stats przyjmuje co najwyzej jeden katalog' "$tmpdir/stderr"; then
        pass 'bledne uzycie stats ma komunikat po polsku'
    else
        fail 'bledne uzycie stats ma komunikat po polsku'
    fi
    run_case 'stats odrzuca nieistniejacy katalog' 1 stats "$tmpdir/missing"

    mkdir "$tmpdir/missions-overdue"
    overdue_today=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    overdue_eight_days_ago=$(date -u -d '8 days ago' +%Y-%m-%dT%H:%M:%SZ)
    overdue_nine_days_ago=$(date -u -d '9 days ago' +%Y-%m-%dT%H:%M:%SZ)
    overdue_yesterday=$(date -u -d '1 day ago' +%Y-%m-%dT%H:%M:%SZ)
    cat >"$tmpdir/missions-overdue/old-low.json" <<'EOF'
{"text":"Stara misja o niskim priorytecie","status":"todo","priority":2,"created_at":"OVERDUE_EIGHT_DAYS"}
EOF
    cat >"$tmpdir/missions-overdue/old-high.json" <<'EOF'
{"text":"Stara misja o wysokim priorytecie","status":"todo","priority":5,"created_at":"OVERDUE_NINE_DAYS"}
EOF
    cat >"$tmpdir/missions-overdue/fresh.json" <<'EOF'
{"text":"Swieza misja","status":"todo","priority":5,"created_at":"OVERDUE_YESTERDAY"}
EOF
    cat >"$tmpdir/missions-overdue/done.json" <<'EOF'
{"text":"Zakonczona misja","status":"done","priority":5,"created_at":"OVERDUE_TODAY"}
EOF
    sed -i "s/OVERDUE_EIGHT_DAYS/$overdue_eight_days_ago/; s/OVERDUE_NINE_DAYS/$overdue_nine_days_ago/; s/OVERDUE_YESTERDAY/$overdue_yesterday/; s/OVERDUE_TODAY/$overdue_today/" "$tmpdir/missions-overdue/"*.json
    run_case 'overdue filtruje wiek i status oraz zwraca raport' 0 overdue "$tmpdir/missions-overdue" --days 7
    if grep -q 'Zalegle misje (wiek >= 7 dni): 2' "$tmpdir/stdout" && grep -q '^P5 .*old-high.json' "$tmpdir/stdout" && grep -q '^P2 .*old-low.json' "$tmpdir/stdout"; then
        pass 'overdue sortuje pilne misje wyzej i odrzuca swieze oraz zakonczone'
    else
        fail 'overdue sortuje pilne misje wyzej i odrzuca swieze oraz zakonczone'
    fi
    first_overdue=$(grep -n '^P[0-9]' "$tmpdir/stdout" | head -n 1 | cut -d: -f2-)
    case "$first_overdue" in 'P5 '*old-high.json*) pass 'overdue ustawia najwyzszy priorytet na poczatku' ;; *) fail 'overdue ustawia najwyzszy priorytet na poczatku' ;; esac
    run_case 'overdue eksportuje filtrowane misje jako JSON' 0 overdue "$tmpdir/missions-overdue" --days 7 --export "$tmpdir/overdue.json"
    if python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["schema"]=="swarm-os.overdue" and d["minimum_age_days"]==7 and [m["file"] for m in d["missions"]]==["old-high.json","old-low.json"]' "$tmpdir/overdue.json"; then
        pass 'overdue JSON zawiera schemat, prog i misje w priorytetowej kolejnosci'
    else
        fail 'overdue JSON zawiera poprawne pola i kolejnosc'
    fi
    run_case 'overdue odrzuca ujemny prog' 1 overdue "$tmpdir/missions-overdue" --days -1
    run_case 'overdue odrzuca niecaly prog' 2 overdue "$tmpdir/missions-overdue" --days nope
    run_case 'overdue odrzuca nadmiarowe argumenty' 2 overdue "$tmpdir/missions-overdue" extra
    run_case 'overdue odrzuca nieistniejacy katalog' 1 overdue "$tmpdir/missing"

    mkdir "$tmpdir/missions-add"
    SWARM_OS_MISSIONS_DIR="$tmpdir/missions-add" "$target" add 'Nowa misja pex i senis' --priority 5 >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    if python3 -c 'import json,glob,sys; files=glob.glob(sys.argv[1]+"/*.json"); assert len(files)==1; d=json.load(open(files[0])); assert d["text"]=="Nowa misja pex i senis" and d["status"]=="todo" and d["priority"]==5 and d["created_at"].endswith("+00:00")' "$tmpdir/missions-add"; then
        pass 'add zapisuje rekord z tekstem, statusem, priorytetem i czasem UTC'
    else
        fail 'add zapisuje kompletny rekord misji'
    fi
    SWARM_OS_MISSIONS_DIR="$tmpdir/missions-add" "$target" add 'Druga misja pex i senis' >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    if python3 -c 'import json,glob,sys; ds=[json.load(open(p)) for p in glob.glob(sys.argv[1]+"/*.json")]; assert len(ds)==2 and sorted(d["priority"] for d in ds)==[3,5]' "$tmpdir/missions-add"; then
        pass 'add zachowuje poprzednia misje i domyslnie ustawia priorytet 3'
    else
        fail 'add zachowuje poprzednia misje i ustawia domyslny priorytet'
    fi
    run_case 'add odrzuca pusty tekst' 1 add ''
    run_case 'add odrzuca priorytet spoza zakresu' 1 add 'Nieprawidlowy priorytet' --priority 6
    run_case 'add odrzuca nadmiarowe argumenty' 2 add 'Tekst misji' extra
    SWARM_OS_MISSIONS_DIR="$tmpdir/missions-add" "$target" stats >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    if grep -q 'Raport misji: 2 poprawnych, 0 blednych' "$tmpdir/stdout"; then
        pass 'misje dodane przez CLI sa widoczne w stats'
    else
        fail 'misje dodane przez CLI sa widoczne w stats'
    fi
    mission_file=$(find "$tmpdir/missions-add" -name '*.json' | sort | head -n 1)
    "$target" done "$mission_file" >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    if python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["status"]=="done" and isinstance(d["completed_at"],str)' "$mission_file"; then
        pass 'done oznacza misje jako zakonczona i zapisuje czas zakonczenia'
    else
        fail 'done zapisuje status done i completed_at'
    fi
    SWARM_OS_MISSIONS_DIR="$tmpdir/missions-add" "$target" stats >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    if grep -q 'Status: done=1, todo=1' "$tmpdir/stdout" && grep -q 'Sredni czas: .* (1 misji z danymi czasowymi)' "$tmpdir/stdout"; then
        pass 'zakonczona misja trafia do statusow i sredniego czasu stats'
    else
        fail 'stats wykorzystuje completed_at zakonczonej misji'
    fi
    run_case 'done odrzuca ponowne zakonczenie misji' 1 done "$mission_file"
    run_case 'done odrzuca brakujacy plik misji' 1 done "$tmpdir/missions-add/missing.json"
    run_case 'done bez pliku konczy sie kodem 2' 2 done

    mkdir "$tmpdir/missions-archive" "$tmpdir/archive-output"
    cat >"$tmpdir/missions-archive/completed.json" <<'EOF'
{"text":"Gotowa misja","status":"done","priority":4,"created_at":"2026-01-01T00:00:00Z","completed_at":"2026-01-02T00:00:00Z"}
EOF
    cat >"$tmpdir/missions-archive/open.json" <<'EOF'
{"text":"Otwarta misja","status":"todo","priority":2,"created_at":"2026-01-01T00:00:00Z"}
EOF
    run_case 'archive przenosi zakonczone misje do wskazanego katalogu' 0 archive "$tmpdir/missions-archive" --output "$tmpdir/archive-output"
    if [ -f "$tmpdir/archive-output/completed.json" ] && [ ! -f "$tmpdir/missions-archive/completed.json" ] && [ -f "$tmpdir/missions-archive/open.json" ]; then
        pass 'archive przenosi done i pozostawia todo na miejscu'
    else
        fail 'archive przenosi done i pozostawia todo na miejscu'
    fi
    if python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["status"]=="done" and d["completed_at"]=="2026-01-02T00:00:00Z"' "$tmpdir/archive-output/completed.json"; then
        pass 'archive zachowuje rekord JSON i completed_at'
    else
        fail 'archive zachowuje rekord JSON i completed_at'
    fi
    run_case 'archive odrzuca nadmiarowe argumenty' 2 archive "$tmpdir/missions-archive" extra
    run_case 'archive odrzuca nieistniejacy katalog' 1 archive "$tmpdir/missing-archive"
    mkdir "$tmpdir/missions-archive-broken"
    printf '{nie-json' >"$tmpdir/missions-archive-broken/broken.json"
    run_case 'archive sygnalizuje bledny rekord i go zachowuje' 1 archive "$tmpdir/missions-archive-broken"
    if [ -f "$tmpdir/missions-archive-broken/broken.json" ] && grep -q 'Blad danych misji w broken.json' "$tmpdir/stderr"; then
        pass 'archive pozostawia bledny rekord i podaje nazwe pliku'
    else
        fail 'archive pozostawia bledny rekord i podaje nazwe pliku'
    fi

    mkdir "$tmpdir/missions-broken"
    cp "$tmpdir/missions-mixed/a.json" "$tmpdir/missions-broken/valid.json"
    printf '{nie-json' >"$tmpdir/missions-broken/broken.json"
    run_case 'stats wykrywa uszkodzone dane' 1 stats "$tmpdir/missions-broken"
    if grep -q 'Raport misji: 1 poprawnych, 1 blednych' "$tmpdir/stdout" && grep -q 'Blad danych misji w broken.json' "$tmpdir/stderr"; then
        pass 'stats raportuje poprawne rekordy i blad danych po polsku'
    else
        fail 'stats raportuje poprawne rekordy i blad danych po polsku'
    fi

    run_case 'doctor kończy się kodem 0 w kompletnym środowisku' 0 doctor
    if grep -q 'Srodowisko gotowe' "$tmpdir/stdout" && grep -q 'pex i senis' "$tmpdir/stdout"; then
        pass 'doctor potwierdza gotowość i zawiera pex i senis'
    else
        fail 'doctor potwierdza gotowość i zawiera pex i senis'
    fi
    for tool in date grep cksum cut sed; do
        if grep -q "Dostepne narzedzie: $tool" "$tmpdir/stdout"; then
            pass "doctor raportuje narzedzie $tool"
        else
            fail "doctor raportuje narzedzie $tool"
        fi
    done

    mkdir "$tmpdir/limited-path"
    for tool in grep cksum cut sed; do
        tool_path=$(command -v "$tool")
        ln -s "$tool_path" "$tmpdir/limited-path/$tool"
    done
    set +e
    PATH="$tmpdir/limited-path" "$target" doctor >"$tmpdir/stdout" 2>"$tmpdir/stderr"
    doctor_status=$?
    set -e
    if [ "$doctor_status" -eq 1 ] && grep -q 'Brak wymaganego narzedzia: date' "$tmpdir/stderr"; then
        pass 'doctor zwraca kod 1 i wskazuje brakujace date'
    else
        fail 'doctor zwraca kod 1 i wskazuje brakujace date'
    fi
    if grep -q 'Srodowisko nie jest gotowe' "$tmpdir/stderr"; then
        pass 'doctor podaje podsumowanie nieudanego sprawdzenia'
    else
        fail 'doctor podaje podsumowanie nieudanego sprawdzenia'
    fi

    run_case 'doctor z dodatkowym argumentem konczy sie kodem 2' 2 doctor extra
    if grep -q 'doctor nie przyjmuje dodatkowych argumentow' "$tmpdir/stderr"; then
        pass 'bledne uzycie doctor ma jasny komunikat'
    else
        fail 'bledne uzycie doctor ma jasny komunikat'
    fi

    run_case 'list kończy się kodem 0' 0 list
    if grep -q '^ 1\. Zbudujcie cos bezuzytecznego' "$tmpdir/stdout" && grep -q '^[0-9][0-9]*\. Narysujcie pex i senis' "$tmpdir/stdout"; then
        pass 'list wypisuje numerowane misje od pierwszej do ostatniej'
    else
        fail 'list wypisuje numerowane misje od pierwszej do ostatniej'
    fi
    list_count=$(wc -l <"$tmpdir/stdout" | tr -d ' ')
    if [ "$list_count" -eq 19 ]; then
        pass 'list wypisuje wszystkie 19 misji'
    else
        fail "list wypisuje wszystkie 19 misji (otrzymano $list_count)"
    fi
    run_case 'list z dodatkowym argumentem kończy się kodem 2' 2 list extra
    if grep -q 'list nie przyjmuje dodatkowych argumentow' "$tmpdir/stderr"; then
        pass 'błędne użycie list ma jasny komunikat'
    else
        fail 'błędne użycie list ma jasny komunikat'
    fi

    run_case 'dwa argumenty kończą się kodem 2' 2 jeden dwa
    run_case 'nieznana opcja --nope kończy się kodem 2' 2 --nope
    run_case "pusty seed '' kończy się kodem 2" 2 ''
    control_seed=$(printf 'a\033b')
    run_case 'seed ze znakiem kontrolnym kończy się kodem 2' 2 "$control_seed"
fi

# Ponowne otwarcie misji pex i senis zachowuje dane i usuwa stare czasy.
mkdir "$tmpdir/reopen"
cat >"$tmpdir/reopen/mission.json" <<'EOF'
{"text":"Misja pex i senis","status":"done","priority":4,"created_at":"2026-01-01T00:00:00Z","completed_at":"2026-01-02T00:00:00Z","duration_seconds":86400,"extra":"zachowaj"}
EOF
run_case 'reopen przywraca zakonczona misje' 0 reopen "$tmpdir/reopen/mission.json"
if python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["status"]=="todo" and d["extra"]=="zachowaj" and "completed_at" not in d and "duration_seconds" not in d' "$tmpdir/reopen/mission.json"; then
    pass 'reopen usuwa czasy i zachowuje pozostale dane'
else
    fail 'reopen usuwa czasy i zachowuje pozostale dane'
fi
run_case 'otwarta misja jest widoczna w stats' 0 stats "$tmpdir/reopen"
if grep -q 'Status: todo=1' "$tmpdir/stdout" && grep -q 'Sredni czas: brak danych' "$tmpdir/stdout"; then
    pass 'stats widzi otwarta misje bez starego czasu'
else
    fail 'stats widzi otwarta misje bez starego czasu'
fi
cp "$tmpdir/reopen/mission.json" "$tmpdir/before-reopen"
run_case 'reopen odrzuca otwarta misje' 1 reopen "$tmpdir/reopen/mission.json"
if cmp -s "$tmpdir/before-reopen" "$tmpdir/reopen/mission.json"; then pass 'blad reopen nie zmienia pliku'; else fail 'blad reopen nie zmienia pliku'; fi
run_case 'ponownie otwarta misje mozna zakonczyc' 0 done "$tmpdir/reopen/mission.json"
run_case 'reopen wymaga pliku' 2 reopen
run_case 'reopen odrzuca brakujacy plik' 1 reopen "$tmpdir/nie-ma.json"
printf '%s\n' '{"text":"x","status":"done","priority":3,"created_at":"2026-01-02","completed_at":"2026-01-01"}' >"$tmpdir/invalid-reopen.json"
cp "$tmpdir/invalid-reopen.json" "$tmpdir/before-invalid"
run_case 'reopen odrzuca bledna chronologie' 1 reopen "$tmpdir/invalid-reopen.json"
if cmp -s "$tmpdir/before-invalid" "$tmpdir/invalid-reopen.json"; then pass 'bledny rekord pozostaje bez zmian'; else fail 'bledny rekord pozostaje bez zmian'; fi

# Kolejka pokazuje lokalne misje pex i senis, takze przy czesciowym bledzie.
mkdir "$tmpdir/queue"
printf '%s\n' '{"text":"Niski","status":"todo","priority":1,"created_at":"2026-01-01T00:00:00Z"}' >"$tmpdir/queue/a.json"
printf '%s\n' '{"text":"Wysoki","status":"todo","priority":5,"created_at":"2026-01-02T00:00:00+02:00"}' >"$tmpdir/queue/b.json"
printf '%s\n' '{"text":"Starszy","status":"todo","priority":5,"created_at":"2026-01-01T00:00:00Z"}' >"$tmpdir/queue/c.json"
printf '%s\n' '{"text":"Gotowy","status":"done","priority":5,"created_at":"2026-01-01"}' >"$tmpdir/queue/d.json"
run_case 'queue pokazuje otwarte misje' 0 queue "$tmpdir/queue"
if python3 -c 'import sys; lines=open(sys.argv[1]).read().splitlines(); assert lines[0] == "Otwarte misje: 3"; assert [line.split(" | ")[2] for line in lines[1:]] == ["c.json", "b.json", "a.json"]' "$tmpdir/stdout"; then
    pass 'queue sortuje i pomija zakonczone misje'
else
    fail 'queue sortuje i pomija zakonczone misje'
fi
printf '%s\n' '{"text":"x","status":"todo","priority":true,"created_at":"2026-01-01"}' >"$tmpdir/queue/bad.json"
run_case 'queue z blednym rekordem zwraca 1' 1 queue "$tmpdir/queue"
if grep -q 'Otwarte misje: 3' "$tmpdir/stdout" && grep -q 'bad.json' "$tmpdir/stderr"; then pass 'queue zachowuje poprawne wyniki i zglasza blad'; else fail 'queue zachowuje poprawne wyniki i zglasza blad'; fi
run_case 'queue odrzuca brakujacy katalog' 1 queue "$tmpdir/brak"
run_case 'queue odrzuca nadmiar argumentow' 2 queue a b
mkdir "$tmpdir/empty-queue"
run_case 'queue obsluguje pusty katalog' 0 queue "$tmpdir/empty-queue"
if grep -q '^Otwarte misje: 0$' "$tmpdir/stdout"; then pass 'queue podaje pusta kolejke'; else fail 'queue podaje pusta kolejke'; fi
SWARM_OS_MISSIONS_DIR="$tmpdir/empty-queue" "$target" queue >"$tmpdir/stdout" 2>"$tmpdir/stderr" || fail 'queue korzysta ze zmiennej srodowiskowej'
if grep -q '^Otwarte misje: 0$' "$tmpdir/stdout"; then pass 'queue korzysta ze zmiennej srodowiskowej'; else fail 'queue korzysta ze zmiennej srodowiskowej'; fi

if [ "$failures" -ne 0 ]; then
    printf '%s test(ów) nie powiodło się.\n' "$failures" >&2
    exit 1
fi
printf 'Wszystkie testy zakończone powodzeniem.\n'
