# Train to Hell — port na Godot 4.4 (kontrakt modułów)

Zasada: gra działa i wygląda jak wersja przeglądarkowa (`../src`), ale natywnie na PC. Logika, liczby, treści i kolejność ekranów zostają takie same. Nowość: postacie w wagonie mają dużo więcej animacji i nie patrzą wszystkie w jedną stronę.

Godot: `S:\Godot_v4.4-stable_win64_console.exe` (logi w konsoli). Renderer: GL Compatibility. Okno 1600×900, skalowanie `canvas_items` z bazą 1280×720, F11 = pełny ekran.

## Struktura

| Ścieżka | Właściciel | Źródło w JS |
|---|---|---|
| `autoload/bus.gd`, `rng.gd`, `data.gd`, `pal.gd` | główny | namespace.js, rng.js |
| `autoload/game.gd`, `autoload/save.gd`, `tests/sim.gd` | główny | systems.js, state.js, dev/sim.html |
| `data/game_data.json` | eksport 1:1 z `src/js/data/*` | items/stations/people/upgrades/meta/story/events |
| `autoload/sprites.gd`, `scenes/train/*` | SCENA | sprites.js, scene.js |
| `autoload/audio.gd`, `autoload/minigames.gd`, `scenes/games/*` | MINIGRY | audio.js, minigames.js, minigames.css |
| `scenes/main.tscn`, `scenes/main.gd`, `scenes/ui/*` | UI | ui.js, main.js, style.css |
| `tests/<prefiks>_*` | każdy swoje (scene_, mg_, ui_) | dev/*.html |

Kolejność autoloadów: Bus, Pal, Rng, Data, Sprites, Audio, Minigames, Game, Save.

## Reguły dla całego kodu

- GDScript, wcięcia tabami. **Bez `class_name`**: bez edytora cache klas globalnych się nie odświeża. Odwołania tylko przez autoloady albo `preload("res://...")`.
- Drzewa węzłów budujemy w kodzie (`_ready`). Pliki `.tscn` są minimalne: korzeń + skrypt.
- Bez plików graficznych i dźwiękowych. Wszystko proceduralnie (Image, ImageTexture, AudioStreamWAV), z cache.
- `Data.*` pochodzi z JSON, więc **wszystkie liczby są float**. Przy indeksach, `irange` i porównaniach id używaj `int()`. Po wczytaniu zapisu stan też ma float.
- Pułapki typów sprawdzone w 4.4: `[12.0].has(12)` daje **false**, `str(3.0)` daje `"3.0"`, `max(0.0, 5)` zwraca int, `7 / 2` daje 3. Dlatego: `Save.load_game()` normalizuje do int pola `id, seat, uid, level, age, changedAt, station, journey, cycles, journeyCycles, demonVisits, target, base`. Pozostałe liczby mogą być float. Dzielenie zawsze przez `float()`, liczby do wyświetlenia przez `Pal.fmt()` albo `int()`, zbiory id najlepiej jako Dictionary `{int(id): true}`.
- Stan to słowniki z tymi samymi kluczami co w JS (camelCase: `legDur`, `journeyCycles`, `albumCap`). Odczyt `run.legDur` i `run["legDur"]` działa tak samo.
- Teksty UI po polsku, identyczne z wersją webową, chyba że czegoś brakowało.

## Mapowanie API JS → Godot

- `TTH.G.meta / run / death` → `Game.meta`, `Game.run` (null, gdy nie ma pętli), `Game.death`.
- `TTH.Systems.fooBar(args)` → `Game.foo_bar(args)`, ta sama semantyka i zwracane wartości. Np. `demonAct(a, p)` → `Game.demon_act(a, p := {})`, `questProgress(q)` → `Game.quest_progress(q)`, `gearCost(def)` → `Game.gear_cost(def)`.
- `Systems.S()` → `Game.S` (Dictionary, klucze jak w JS: click, crit, capacity, albumCap, vigil, stopDur...).
- `Systems.BASE_TOPICS` → `Game.BASE_TOPICS`. `TTH.makeLook/mutateLook/makePassenger` → `Game.make_look()`, `Game.mutate_look(look, strong)`, `Game.make_passenger(job)`.
- `TTH.reducedMotion` → `Game.reduced_motion`. Ustawienia gracza w `Game.meta.settings` (`muted`, `volume`, `fullscreen`, `reduced`).
- `TTH.stationAt(n)` → `Data.station_at(n)`. `TTH.Items` → `Data.items` (snake_case wszystkich zbiorów: `Data.loot_tables`, `Data.meta_upgrades`...).
- `TTH.fmt` → `Pal.fmt`. `TTH.Save.*` → `Save.save()`, `Save.load_game() -> bool`, `Save.wipe()`.
- `TTH.bus.emit('x')` → sygnały `Bus`: log→`log_msg(text, kind)`, gain→`gain(info)`, hit→`hit`, petted→`petted`, sfx→`sfx(name)`, arrive→`arrived`, depart→`departed`, demon→`demon_changed(d)`, death→`death`, event→`event_started(ev)`, tunnel→`tunnel`, knowledge→`knowledge(topic)`, challengeDone→`challenge_done`, blackSummary→`black_summary`, exposed→`exposed`, escaped→`escaped`, ending→`ending`.
- `Game.view()` zwraca słownik identyczny z `view` z DESIGN.md §4.

## Podział odpowiedzialności za reakcje na zdarzenia

- **StageView (SCENA)** sam pobiera `Game.view()` w `_process` (bez pętli: scena-wabik za ekranem tytułowym) i sam rysuje efekty z `Bus.gain/hit/arrived/escaped/black_summary` (floatery, cząsteczki, flash, shake), tak jak robił main.js.
- **Audio (MINIGRY)** sam podpina się pod `Bus` (gain → click/crit/loot/kill, hit → thunk, petted → pet, sfx → nazwa, arrived → black/door, departed → whistle, demon pojawia się → demon) i sam przełącza `ambient` według `Game.run.phase`.
- **UI** obsługuje kliknięcia (StageView.clicked → `Game.click_*`), panele, nakładki, stół demona, HUD, skróty, ustawienia, autozapis i nagrody offline.

## SCENA: `scenes/train/stage_view.tscn` (Control)

```
signal clicked(hit: Dictionary, logical: Vector2)  # LPM; hit: {type:'vermin'|'loot'|'need', id} | {type:'pet'} | {type:'car'}
signal hovered(passenger_id: int)                    # -1 gdy nic
func floater(logical: Vector2, text: String, kind: String)  # item | crit | meat | bad | good
func burst(logical: Vector2, kind: String)
func shake(mag: float)
func flash(color: Color, sec: float)
func floor_to_logical(u: float, v: float) -> Vector2
const LOGICAL := Vector2i(480, 270)
```

Wewnątrz: SubViewport 480×270 (nearest) w kontenerze ze skalą całkowitą i letterboxem, nad nim warstwa FX z ostrymi Label.

`Sprites` (autoload): `portrait(look, size=64, faded=false)`, `item_icon(id, size=32)` (także `'echa'`), `pet(kind, size=96, frame=0)`, `demon(size=264, mood='calm'|'grin'|'angry')`, `body(body_state, size=260)`. Wszystkie zwracają `Texture2D` z cache.

## MINIGRY

```
Minigames.list: Array          # [{id, name, desc}] — dice, highlow, oczko, koperty, bilety
Minigames.create(id, ctx) -> Control   # węzeł z sygnałem finished(win: bool), emitowanym po kliknięciu "Dalej"
ctx = {perks: {rerolls, peek, edge, showOdds}, stake: {kind, label}, say: Callable(text), sfx: Callable(name)}
Minigames.simulate(id, n, perks) -> float
Audio.sfx(name), Audio.ambient(kind), Audio.set_muted(b), Audio.set_volume(v 0..1), Audio.muted
```

## Testy

- Logika bez okna: `S:\Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/<plik>.tscn --quit-after 600`
- Zrzut ekranu: scena testowa z okienkiem. Czeka kilka klatek, `await RenderingServer.frame_post_draw`, `get_viewport().get_texture().get_image().save_png(ścieżka)` i `get_tree().quit()`. Ścieżkę podaj przez `-- --shot=...` (odczyt z `OS.get_cmdline_user_args()`). Zrzuty zapisuj w scratchpadzie, nie w projekcie.
- `--import` uruchamia tylko główny agent. Nowe pliki `.gd` i `.tscn` go nie wymagają.
