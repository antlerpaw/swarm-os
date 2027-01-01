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
./swarm-os.sh stats [katalog]
```

`export` zapisuje katalog misji jako JSON w schemacie `swarm-os.missions` w wersji 1.
`import FILE` waliduje ten format i wypisuje misje. Import przyjmuje pliki do 64 KiB,
od 1 do 100 misji, tekst do 240 znakow na misje; odrzuca bledny UTF-8/JSON,
powtorzone klucze i pola spoza schematu. Do tych polecen potrzebny jest Python 3.

`stats [KATALOG]` podsumowuje lokalne misje zapisane jako osobne pliki JSON
z polami `status`, `priority` (liczba 1–5) i `created_at` (data ISO-8601).
Opcjonalne `completed_at` lub `duration_seconds` pozwala policzyc sredni czas.
Domyslny katalog to `missions/`; mozna go nadpisac zmienna
`SWARM_OS_MISSIONS_DIR`. Niepoprawne pliki sa wskazywane po polsku, a polecenie
kończy się kodem 1, jeśli katalog zawiera błędne dane.

TODO (dział debila): dodać misje, zweryfikować `nix run .`.
TODO (dział cwela): cała reszta.
