# Train to Hell

Klikerowy roguelite o pociągu, który jedzie przez tunel czasoprzestrzenny i nikt go nie prowadzi. Jesteś konduktorem. Co pięć przystanków demon losu rzuca kośćmi i liczy pasażerów. Kasujesz bilety, pilnujesz własnych sił i zdrowia, rozpoznajesz zdrajców, odbudowujesz pociąg i swoje ciało, grasz z demonem kartami z oddanych ludzi i szukasz sposobu, żeby zamknąć tunel.

## Zagraj

- **Windows:** pobierz `TrainToHell-windows.zip` z [najnowszego wydania](https://github.com/Sebix224/train_to_hell/releases/latest), rozpakuj i uruchom `TrainToHell.exe`.
- **W przeglądarce:** [sebix224.github.io/train_to_hell](https://sebix224.github.io/train_to_hell/) (działa, gdy repozytorium jest publiczne i ma włączone GitHub Pages).

Testujesz grę? Przeczytaj [TESTOWANIE.md](TESTOWANIE.md).

Strona na itch.io (z dobrowolnymi wpłatami): materiały i instrukcja publikacji są w folderze [itch/](itch/INSTRUKCJA.md).

## Sterowanie

| Klawisz | Działanie |
|---|---|
| LPM | Klikasz tylko to, co się pojawia: bilety (kasowanie trwa), znaleziska, zwierzęta, dzieci, ptaki, kartki, „!” nad głowami (rozmowa na dole ekranu), „?” gapowiczów |
| LPM na oknie / W | Otwórz albo zamknij okno (ryzykowne) |
| Spacja | Skasuj bilet najbliższego pasażera |
| Q / E | Poprzedni / następny wagon (za pierwszym jest twój pokój, za ostatnim toaleta) |
| K | Pokój (łóżko, dziennik, twój zwierzak), otwarty tylko na dłuższym postoju dla pracowników co 10 przystanków |
| U | Toaleta (lustro, apteczka) |
| T | Turbo ×3 (po odblokowaniu w drzewku) |
| 1–9 | Zakładki panelu |
| D | Odjazd z postoju |
| M | Dźwięk |
| F11 | Pełny ekran |
| Ctrl+S | Zapisz grę |
| Esc | Pauza: kontynuuj, zapisz, wyjdź do lobby, wyjdź do pulpitu |

Klawisze można zmienić w lobby: **Ustawienia**. Gra ma 4 sloty zapisu (**Zapisy**), a **Graj** wczytuje ostatni.

## Dla twórców

Główna wersja gry jest w folderze `godot/` (Godot 4.4, GDScript, bez zewnętrznych plików graficznych i dźwiękowych, wszystko proceduralne).

1. Zainstaluj [Godot 4.4 stable](https://godotengine.org/download/archive/4.4-stable/).
2. W Godocie wybierz **Importuj** i wskaż `godot/project.godot`.
3. Naciśnij **F5**.

Szczegóły: [godot/README.md](godot/README.md), kontrakt modułów [godot/GODOT.md](godot/GODOT.md), rozbudowa [godot/EXPANSION.md](godot/EXPANSION.md), wersja 0.2 [godot/V2.md](godot/V2.md).

**Nowa wersja do testów:** w GitHubie wybierz **Releases → Draft a new release**, nadaj tag (np. `v0.2.0`) i opublikuj. GitHub Actions samo zbuduje wersję na Windows i dołączy zip do wydania. Każdy push na `main` buduje grę (artefakt w zakładce Actions) i odświeża wersję przeglądarkową.

Testy bez okna:

```
Godot_v4.4-stable_win64_console.exe --headless --path godot res://tests/ext_selftest.tscn
Godot_v4.4-stable_win64_console.exe --headless --path godot res://tests/v2_selftest.tscn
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
