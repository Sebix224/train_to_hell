# Napisy końcowe (plan; autorka, 24 grudnia)

Przypomnienie dla Claude'a: w KAŻDYM czacie o grze powiedz autorce jednym zdaniem o Godocie (patrz „Obowiązkowe”). Tekst podziękowania autorka przemyśli; przypomnij jej o nim na samym końcu pracy nad grą.

## Kolejność końca gry (tak jest w grze)
1. Ostatnia animacja: konduktor ze zwierzakiem wskakuje do pociągu (łąka, `scenes/ui/ending_meadow.gd`); kliknięcie przewija do zaciemnienia.
2. Czarny ekran.
3. Napisy końcowe przewijane w górę na czarnym tle (`scenes/ui/end_credits.gd`): najpierw sekcje autorki, potem część obowiązkowa. Kliknięcie przyspiesza przewijanie, Esc przeskakuje od razu do „Ciąg dalszy nastąpi”. Przy „Ogranicz ruch” w ustawieniach napisy zmieniają się stronami (kliknięcie: następna strona), bez rozjaśniania.
4. Mini zwiastun drugiej gry (autorka, 1 stycznia: to ostatnia animacja, konduktor patrzy na buty; napisy na pewno przed nią; `story_v2.json`, `ending.trailer`; `DRUGA_GRA.md`, wersja czeka na decyzję autorki). Puste miejsce: gra pomija ten krok. Dopóki autorka nie zrobi animacji, wpisane linie pokazują się po kolei na czarnym tle.
5. „Ciąg dalszy nastąpi” (`ending.next`) z przyciskiem „Koniec” (`ending.end`).
6. Menu. Ukończony zapis: „Graj” pokazuje znowu całe zakończenie od łąki (łąkę przewija kliknięcie, Esc na łące otwiera pauzę; napisy przewija Esc).

## Tekst autorki (szkic, do przemyślenia; poprawione tylko znaki i gramatyka)
> Dziękuję za zagranie.
> AI pomogło mi zacząć tworzyć moje pomysły, a ja będę tworzyć dalej.
> Mam nadzieję, że gra się podobała i że zechcecie więcej moich nowych pomysłów.

## Obowiązkowe (wymogi licencji)
Po angielsku, dosłownie, bez tłumaczenia. Teksty: `godot/data/licenses.json` (trafia do eksportu z `data/*.json`; pliki `godot/fonts/OFL-*.txt` do eksportu nie trafiają). Składa je `Data.credits_rows()` (napisy) i `Data.license_text()` (pełny tekst licencji). W napisach stoją po sekcjach autorki, w tej kolejności:
- a) Godot Engine (licencja MIT): „This game uses Godot Engine, available under the following license:” i pełny tekst licencji Godota (`Engine.get_license_text()`).
- b) FreeType: „Portions of this software are copyright © 2023 The FreeType Project (www.freetype.org). All rights reserved.”
- c) Fonty (SIL Open Font License, Version 1.1): 8 not praw autorskich dla 9 plików fontów (Caveat, Courier Prime Regular i Bold ze wspólną notą, Grenze Gotisch, Jersey 10, Kalam, Marck Script z dwiema liniami „with Reserved Font Name…”, Patrick Hand, Reenie Beanie) i zdanie z plików licencji: „This Font Software is licensed under the SIL Open Font License, Version 1.1.” Pełny tekst OFL 1.1 jest w `licenses.json` (w napisach tylko noty).
- d) Części silnika z `Engine.get_copyright_info()` (w Godocie 4.4: 88 części): nazwa, „© …” i „License: …”, w dwóch kolumnach, zapis jak w oknie „O Godocie” w edytorze. Pełne teksty tych licencji (`Engine.get_license_info()`, 15 licencji) są za długie na napisy: są tylko w `Data.license_text()`.
- e) „Godot Engine source code: https://github.com/godotengine/godot (4.4-stable)” (wymóg MPL 2.0 dla wbudowanych certyfikatów; wersję gra bierze z silnika).
- Logo Godota nie jest pokazywane.
- Czeka na decyzję autorki: pełne teksty licencji gra umie złożyć, ale nie ma ich gdzie pokazać (pytanie o ekran „Licencje” w Ustawieniach; napisy zobaczy tylko ktoś, kto skończy grę).

## Zalecane (miejsca do wypełnienia przez autorkę)
W grze: `godot/data/story_v2.json`, `ending.credits` (sekcje `head` i `lines`; puste gra pomija). Każda sekcja ma notkę `_`, do czego jest:
- twój podpis: (do wypełnienia)
- grafika: (do wypełnienia)
- dźwięki: (do wypełnienia)
- testerzy: (do wypełnienia)
- pomoc AI przy kodzie: twoja decyzja, czy o niej wspomnieć (na itch.io ujawnienie AI jest już ustawione, `itch/OPIS.md`)
- podziękowanie: (do przemyślenia; szkic wyżej)
- gdzie śledzić twoje kolejne gry: (do wypełnienia)
