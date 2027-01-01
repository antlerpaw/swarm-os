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
```

`export` zapisuje katalog misji jako JSON w schemacie `swarm-os.missions` w wersji 1.
`import FILE` waliduje ten format i wypisuje misje. Import przyjmuje pliki do 64 KiB,
od 1 do 100 misji, tekst do 240 znakow na misje; odrzuca bledny UTF-8/JSON,
powtorzone klucze i pola spoza schematu. Do tych polecen potrzebny jest Python 3.

TODO (dział debila): dodać misje, zweryfikować `nix run .`.
TODO (dział cwela): cała reszta.
