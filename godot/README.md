# Train to Hell (Godot 4.4)

Natywna wersja gry na PC. Logika, treści i balans są takie same jak w wersji przeglądarkowej. Postacie w wagonie mają nowe animacje i siedzą w przedziałach twarzami do siebie.

## Uruchomienie

1. Otwórz Godot 4.4 (`S:\Godot_v4.4-stable_win64.exe`), wybierz **Importuj** i wskaż `project.godot` z tego folderu.
2. Naciśnij **F5**.

Zapis gry: `%APPDATA%\Godot\app_userdata\Train to Hell\save.json`.

## Sterowanie

| Klawisz | Działanie |
|---|---|
| LPM na wagonie / Spacja | Szukaj przedmiotów |
| LPM na zwierzęciu, znalezisku, dymku „!” | Zabij, podnieś, spełnij prośbę |
| 1–8 | Zakładki panelu |
| D | Odjazd z postoju |
| M | Dźwięk |
| F11 | Pełny ekran |
| Esc | Menu i ustawienia |
| 9 | Ekwipunek (po odblokowaniu) |
| W | Otwórz lub zamknij okno w trakcie jazdy |

## Rozbudowa: podróż między stacjami

- **Bilety:** kasujesz je, klikając bilety nad głowami pasażerów. **Gapowicze** („?”) opowiadają swoją historię, a ty decydujesz: Przepuść albo Wyrzuć. Kłamcy mają w historii niespójność ze światem gry.
- **Życie w wagonie:** pijący, kłótnie i biegające dzieci. Kliknięcie uspokaja, a zlekceważone incydenty eskalują.
- **Szacunek** pasażerów rośnie za dobre decyzje. Podnosi wpływy z biletów, sprawia, że pasażerowie szepczą o zdrajcach, i ściąga nowych pasażerów.
- **Okno** wpuszcza ptaki (mięso) i liście, ale za szybą czasem coś nadciąga. Pasek zagrożenia pokazuje, kiedy je zamknąć.
- **Ekwipunek** otwiera się na stacji 3 i pozwala łączyć przedmioty: 6 kartek daje notes, 8 notesów książkę, z liści robi się herbatę, a z butelek szkło na fiolki i sznur.
- **Rozmowy** z pasażerami odkrywają ich miasta i wsie (Atlas, 7 żywiołów), plotki i tropy zdrajców. Rozmowy z pracownikami budują relację, a naukowcy (biolog, lekarz, inżynier) budują wtedy zamienniki.
- **Brak ludzi przy daninie:** demon bierze część pociągu albo ciała, czasem serce. Do następnej stacji trzeba to zatrzymać fiolką stazy albo zbudować naukowy zamiennik.
- **Zdrajcy:** złapanego można związać (dla demona liczy się za pół pasażera), wsadzić do więzienia (przesłuchania odsłaniają, kim są zdrajcy) albo puścić.
- **Karty:** każdy oddany demonowi pasażer staje się kartą w talii. Przy daninie możesz zagrać kartami: k6 × punkty trasy, k9 decyduje o losie, a dwie małe kości zmieniają wiek karty.
- **Pamięć:** nowe ulepszenia, czyli Zbieractwo, Większy bagaż, Dłuższy postój, Zwiedzanie, Kręte tory, Dźwignia tempa (suwak tempa jazdy) i Więzienie.

Szczegóły i decyzje projektowe: `EXPANSION.md`. Test logiki rozbudowy:
`S:\Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/ext_selftest.tscn`

## Eksport

Buildy na Windows i do przeglądarki robi GitHub Actions (`.github/workflows/build.yml`) przy każdym wydaniu. Lokalnie: **Projekt → Eksportuj** (presety Windows Desktop i Web są gotowe i dołączają `data/*.json`). Za pierwszym razem Godot poprosi o szablony eksportu (Editor → Manage Export Templates).

## Fonty

W `fonts/` są Grenze Gotisch (nagłówki, grubość 800), Courier Prime (tekst), Jersey 10 (liczby) oraz odręczne pisma na kartkach: Marck Script, Kalam, Caveat, Reenie Beanie i Patrick Hand, wszystkie na licencji SIL Open Font License (pliki `OFL-*.txt`). Bez nich gra użyłaby fontów systemowych.

## Struktura

- `autoload/` — Bus (zdarzenia), Pal (paleta, fonty), Rng, Data (dane z `data/game_data.json`), Game (cała logika), Save, Sprites (grafika proceduralna), Audio (dźwięk proceduralny), Minigames.
- `scenes/main.*`, `scenes/ui/` — interfejs, panele, stół demona.
- `scenes/train/` — scena wagonu (SubViewport 480×270, skala całkowita).
- `scenes/games/` — pięć gier z demonem.
- `data/game_data.json` — przedmioty, fabuła, wydarzenia, ludzie (wyeksportowane 1:1 z wersji webowej).
- `tests/` — symulacja balansu i sceny testowe, np.:
  `S:\Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/sim.tscn -- --loops=40 --seed=1`
- `GODOT.md` — kontrakt modułów.
