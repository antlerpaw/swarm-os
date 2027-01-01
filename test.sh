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

if [ "$failures" -ne 0 ]; then
    printf '%s test(ów) nie powiodło się.\n' "$failures" >&2
    exit 1
fi
printf 'Wszystkie testy zakończone powodzeniem.\n'
