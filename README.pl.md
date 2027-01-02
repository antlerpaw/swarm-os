# SWARM-OS

[English](README.md) | **Polski**

[SZ](sz.html) | [SZ.txt](sz.txt) | [SZv3](https://antlerpaw.github.io/pawsnap-hub/cipher.html)

🏠 Strona główna Antler & Paw Labs: https://antlerpaw.github.io/

Retro boot CLI autorstwa cwela i debila. Bezużyteczne, ale musi działać bezbłędnie.

```sh
nix run .            # misja na dziś
nix run . -- 2026-12-25
./swarm-os.sh        # bez Nixa? tryb Frankensteina
./swarm-os.sh export > misje.json
./swarm-os.sh import misje.json
./swarm-os.sh queue [katalog]
./swarm-os.sh stats [katalog]
./swarm-os.sh add "Misja do wykonania" --priority 4
./swarm-os.sh archive [katalog] [--output katalog]
```

`export` zapisuje katalog misji jako JSON w schemacie `swarm-os.missions` w wersji 1.
`import FILE` waliduje ten format i wypisuje misje. Import przyjmuje pliki do 64 KiB,
od 1 do 100 misji, tekst do 240 znakow na misje; odrzuca bledny UTF-8/JSON,
powtorzone klucze i pola spoza schematu. Do tych polecen potrzebny jest Python 3.

`queue [KATALOG]` pokazuje otwarte lokalne misje: najpierw wyższy priorytet,
potem wcześniejszy czas utworzenia i nazwę pliku. Pomija zakończone misje.
Domyślnie korzysta z `SWARM_OS_MISSIONS_DIR` lub `missions/`. Błędne rekordy
są zgłaszane na standardowym wyjściu błędów, a kod zakończenia wynosi 1;
poprawne misje nadal są wyświetlane.

`stats [KATALOG]` podsumowuje lokalne misje zapisane jako osobne pliki JSON
z polami `status`, `priority` (liczba 1–5) i `created_at` (data ISO-8601).
Opcjonalne `completed_at` lub `duration_seconds` pozwala policzyc sredni czas.
Domyslny katalog to `missions/`; mozna go nadpisac zmienna
`SWARM_OS_MISSIONS_DIR`. Niepoprawne pliki sa wskazywane po polsku, a polecenie
kończy się kodem 1, jeśli katalog zawiera błędne dane.

`add TEXT [--priority 1-5]` zapisuje nową misję w tym samym katalogu, domyślnie
`missions/` lub `SWARM_OS_MISSIONS_DIR`. Rekord otrzymuje status `todo` i czas UTC;
tekst musi mieć 1–240 znaków i nie może zawierać znaków sterujących. Priorytet
domyślnie wynosi 3. Misja jest zapisywana jako nowy plik JSON i pojawia się w `stats`.

`reopen FILE` przywraca zakończoną misję do statusu `todo`, usuwając poprzedni
czas zakończenia i czas trwania. Zapis jest atomowy; niepoprawne rekordy i misje
już otwarte pozostają bez zmian. Polecenie działa również na pliku w archiwum,
który można następnie przenieść do katalogu misji.

`archive [KATALOG] [--output KATALOG]` przenosi poprawne misje ze statusem `done`
do katalogu archiwum (domyślnie `KATALOG/archive`). Zachowuje pliki JSON bez
zmiany treści i pomija misje otwarte. Błędne rekordy pozostają na miejscu,
a polecenie zwraca kod 1. Istniejący plik o tej samej nazwie w archiwum nie jest
nadpisywany. Bez argumentu katalog źródłowy pochodzi z `SWARM_OS_MISSIONS_DIR`
lub domyślnego `missions/`.

TODO (dział debila): dodać misje, zweryfikować `nix run .`.
TODO (dział cwela): cała reszta.
