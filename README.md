# Train to Hell

Klikerowy roguelite o pociągu, który nie ma ani pierwszej, ani ostatniej stacji. Co pięć przystanków demon losu rzuca kośćmi i liczy pasażerów. Kasujesz bilety, rozpoznajesz zdrajców, budujesz pociąg i swoje ciało od nowa, grasz z demonem kartami z oddanych ludzi i powoli poznajesz jego historię.

## Zagraj

- **Windows:** pobierz `TrainToHell-windows.zip` z [najnowszego wydania](https://github.com/Sebix224/train_to_hell/releases/latest), rozpakuj i uruchom `TrainToHell.exe`.
- **W przeglądarce:** [sebix224.github.io/train_to_hell](https://sebix224.github.io/train_to_hell/) (działa, gdy repozytorium jest publiczne i ma włączone GitHub Pages).

Testujesz grę? Przeczytaj [TESTOWANIE.md](TESTOWANIE.md).

Strona na itch.io (z dobrowolnymi wpłatami): materiały i instrukcja publikacji są w folderze [itch/](itch/INSTRUKCJA.md).

## Sterowanie

| Klawisz | Działanie |
|---|---|
| LPM / Spacja | Szukaj przedmiotów w wagonie |
| LPM na biletach, „?”, dzieciach, ptakach, zwierzętach | Skasuj, wysłuchaj, uspokój, złap, zabij |
| 1–9 | Zakładki panelu (9 = Ekwipunek) |
| W | Okno: otwórz lub zamknij |
| D | Odjazd z postoju |
| M | Dźwięk |
| F11 | Pełny ekran |
| Esc | Menu i ustawienia |

## Dla twórców

Główna wersja gry jest w folderze `godot/` (Godot 4.4, GDScript, bez zewnętrznych plików graficznych i dźwiękowych, wszystko proceduralne).

1. Zainstaluj [Godot 4.4 stable](https://godotengine.org/download/archive/4.4-stable/).
2. W Godocie wybierz **Importuj** i wskaż `godot/project.godot`.
3. Naciśnij **F5**.

Szczegóły: [godot/README.md](godot/README.md), kontrakt modułów [godot/GODOT.md](godot/GODOT.md), rozbudowa [godot/EXPANSION.md](godot/EXPANSION.md).

**Nowa wersja do testów:** w GitHubie wybierz **Releases → Draft a new release**, nadaj tag (np. `v0.2.0`) i opublikuj. GitHub Actions samo zbuduje wersję na Windows i dołączy zip do wydania. Każdy push na `main` buduje grę (artefakt w zakładce Actions) i odświeża wersję przeglądarkową.

Testy bez okna:

```
Godot_v4.4-stable_win64_console.exe --headless --path godot res://tests/ext_selftest.tscn
Godot_v4.4-stable_win64_console.exe --headless --path godot res://tests/sim.tscn -- --loops=40 --seed=1
```

## Struktura

| Folder | Zawartość |
|---|---|
| `godot/` | Gra w Godocie: logika (`autoload/`), interfejs (`scenes/ui/`), scena wagonu (`scenes/train/`), minigry (`scenes/games/`), dane i treści (`data/`), testy (`tests/`) |
| `src/`, `build.py`, `train-to-hell.html` | Pierwsza, przeglądarkowa wersja gry (prototyp, bez rozbudowy) |
| `DESIGN.md` | Pierwotny projekt gry |
| `.github/` | Automatyczne buildy i szablon zgłaszania błędów |
| `itch/` | Strona na itch.io: opis, okładka, baner, zrzuty, podgląd i instrukcja |
