# Train to Hell — instrukcje dla Claude Code

Polski, mroczny kliker-roguelite w Godocie 4.4 (GDScript). Gra jest w `godot/`, pierwotna wersja przeglądarkowa w `src/` (nie rozwijana). Pełne przekazanie projektu: `PRZEKAZANIE.md`. Kontrakt wersji 0.2 i API: `godot/V2.md`. Zasady GDScript: `godot/GODOT.md`.

## Jak pracujemy

- **OSZCZĘDZAJ TOKENY** (autorka, 13 grudnia: limit Claude szybko się kończy). Zawsze wybieraj tańszy sposób, jeśli daje ten sam wynik:
  - czytaj tylko potrzebne linie (`grep`, `sed -n`), nie całe duże pliki (`cond.gd`, `story_v2.json`, `PRZEKAZANIE.md`), i nie czytaj ich drugi raz;
  - w trakcie pracy uruchamiaj tylko test, którego dotyczy zmiana; pełne testy raz na koniec; wycieczki ze zrzutami tylko te, których dotyczy zmiana, i oglądaj tylko kilka zrzutów; symulację całej gry tylko przy zmianach tempa albo fabuły;
  - bez subagentów, chyba że autorka o nie poprosi;
  - jeden commit na zadanie; raport krótki, bez powtarzania długich list.
- Autor przysyła specyfikację w częściach „PROMPT N” (zrobione 1–32, 18 odpowiedzi po Promptach 30–31 i długa odpowiedź po Prompcie 32: trasa 17 przystanków, sojusznicy, zakończenie). Gra kończy się „Ciąg dalszy nastąpi”; nie pytaj, co dalej, i nigdy nie nazywaj gry „częścią I”. Każdy prompt: porównaj punkt po punkcie z grą, wypisz różnice, wdroż, przetestuj, commit i push na `main`.
- Prompt 23: po każdym nowym lub zmienionym prompcie sprawdź całość (spójność progów, kolejności i numerów przystanków, etapy gry, tempo, ilość informacji naraz, sens i cel gry, demon dokładnie jak w Prompcie 9). Nic nie dodawaj od siebie i nie zmieniaj zdań autorki (ale ZAWSZE poprawiaj w nich literówki, ortografię, gramatykę, interpunkcję i stylistykę, nie zmieniając słów ani sensu zdania; autorka, wielkimi literami); luki zgłaszaj, nie wypełniaj (wyjątek: minimalna łata, żeby gra się nie zepsuła, i wtedy powiedz, co i dlaczego). Odpowiedź krótka: jedno zdanie, gdy wszystko gra, inaczej „Sprzeczności”, „Luki”, „Zmiany zrobione bez twojej zgody” (tylko jeśli były).
- Prompt 31: odpowiednia ilość informacji naraz, spójność z wcześniejszymi pomysłami; nic, co należy do etapu gry, nie pojawia się przed tym etapem (ani w interfejsie, ani w tekstach).
- Sprzeczności (odpowiedź autorki): prompty to jej zdania spisane przez Claude, a gra rozwija się z każdym podejściem, fabułą i notatkami. Gdy coś zgrzyta, wybierz opcję najlepszą dla gry przechodzonej wiele razy i w raporcie wypisz w punktach, dokładnie jak to się dzieje w grze, żeby autorka mogła poprawić.
- Teksty bardzo krótkie, większość opisów ma nie być (gracz się domyśla); rozmowy do gry (np. wspomnienie z baru) najpierw do przeczytania autorce, dopiero potem do gry. Nigdy opisów, kto co robi i jak (np. „wyciera szklanki”, „śmieje się”, „nie spodziewał się”): mina i ruch będą w animacji, którą autorka zrobi po zbudowaniu całej gry. W świecie jest tylko jeden konduktor; tajemnica tunelu dopiero na samym końcu.
- Trasa (Prompt 32 i odpowiedź po nim): stałe przystanki 2–17 (`v2_rules.route`), pociąg jeździ od 2. do 17. i z powrotem w kółko; pierwsza gra startuje na 4.; od 2. przebudzenia pociąg rusza z przystanku, na którym konduktor zginął (`run.stopOff`, autorka 17 grudnia); demon na 5. i 10. Liczba przystanków w promptach to liczba przejechanych przystanków, nie różnych. Nazwy przystanków są autorki, w grze po angielsku (zatwierdzone 17 grudnia, `SWIATY.md`); nie twórz nowych przystanków ani nazw; światy wokół przystanków są losowe przy każdej wizycie.
- To kliker; grafika i dźwięki później (dźwięki wyłączone, `Audio.SOUND_OFF`).
- **NIE MA PRACOWNIKÓW POCIĄGU POZA KONDUKTOREM** (autorka powtarzała to kilka razy, zapamiętaj). Nie dodawaj, nie opisuj i nie pytaj o żadnych pracowników pociągu. Kucharz, lekarz itd. to pasażerowie jadący do swojej pracy w swoim świecie. „Dłuższy postój” co 10 przystanków (pokój otwarty) to postój, na którym pasażerowie wysiadają do pracy, nie postój „dla pracowników”. Gdy autorka pyta, odpowiadaj tak albo nie.
- Pytania do autorki o grę: na końcu raportu zawsze 3 pytania TYLKO z `PRZEKAZANIE.md`, „Kolejka pytań o grę”, po 3 od góry, i nie o tym, o czym raport mówi wyżej (autorka, 17 grudnia). Wątpliwości, prośby o więcej szczegółów i to, co trzeba potwierdzić przy jej odpowiedziach, pisz w treści raportu przy danej sprawie (jak dawniej), nie jako osobną listę; pracuj dalej, żeby nie stać w miejscu. Opisy światów i nazwy przystanków autorki: `SWIATY.md`. Termin: gra skończona ok. 15 stycznia (bez wydania); przypominaj o datach tylko, gdy są blisko. Dawniej: kolejka w `PRZEKAZANIE.md`, „Kolejka pytań”, od najważniejszych. Zadawaj po 3 naraz, z krótkim opisem, jak jest teraz w grze. Pytając o jakąś rzecz, opisz ją w 1 zdaniu: co robi i po co jest (autorka: „abym mogła widzieć, o co ci chodzi”). Nie domyślaj się i nie wdrażaj niczego, czego autorka nie powiedziała; pytaj. Mechaniki z wersji 0.1, których nie ma w jej promptach (np. Album), zgłaszaj jako pytanie, nie rozwijaj.
- Trzy rodzaje informacji od autorki (17 grudnia): dla Claude'a, żeby rozumiał (nie do gry; `PRZEKAZANIE.md`, „Wiedza tylko dla Claude'a”), do fabuły gry, tylko między nami. Fabuła jest jedna, od A do Z, i się nie cofa; kto umarł, nie wraca (poza graczem), chyba że autorka zmieni tę zasadę.
- Ulepszenia kasowania biletów (autorka): tylko szybkość kasowania i liczba pasażerów kasowanych naraz. Drugiego biletu („Bilet w zapasie”, dodatkowe życie) nie ma.
- Autorka (18 grudnia): zielony lek wynajduje naukowiec-sojusznik (nie ma go od początku); ciekawostki (o tym, co było kiedyś) i wydruki (sama okładka) tylko z jej tekstów; chłodnia od 2. życia (`v2_rules.cold`).
- Paska „Siły” nie ma (autorka); wytrzymałość i omdlenia (Prompt 6) działają bez liczby na ekranie.
- Energia (sekundy życia z biletów) to pasek do 100 s: przy 100 s na pasku fioletowe światło (mini animacja) i pasek liczy znowu od 0, bo demon zabiera te 100 s (autorka: nic więcej w tej sprawie nie dodawać).
- Zdjęcie (autorka): nigdy nie zabiera pasażera. Gracz klika „Zrób zdjęcie” przy wybranej osobie, zdjęcie (jak wygląda i skąd jest) wkleja się do wpisu w dzienniku; bez zdjęcia wpis ma postać z pytajnikiem. Albumu nie ma. Kto uczy robić rzeczy (laboratorium w walizce, maszyny, budowa, przepisy z fachem), musi być sojusznikiem; sojusznik dalej jest pasażerem i tylko pomaga, nie pracuje dla konduktora (`Cond.ally_job`, `Game.has_job`). Czego konduktor nauczył się od sojusznika, zostaje też po śmierci (`meta.v2.learned`). Zdjęcie kosztuje 1 kliszę. Dużo znaków szczególnych: z wyglądu i nowe, dorysowane (blizny, kolczyki, tatuaże, piegi, pieprzyk, wąsy; `look.marks`, `Sprites.MARKS`).
- Schematy do wypełnienia przez autorkę (światy, notatki o przystankach, rozmowy w tle, monitor, wydruki): `SCHEMATY.md`. Gra łączy jej zdania losowo (`Cond.mix_text`); nie dopisuj treści od siebie.
- Główny język świata to angielski, ale na razie wszystko po polsku; zmiana języka później, nie teraz.
- Logika w autoloadach (`godot/autoload/`), teksty w `godot/data/story_v2.json`, liczby w `godot/data/v2_rules.json` i `tree.json`. Sceny tylko rysują i przekazują kliknięcia.
- (Tylko gdy autorka poprosi o subagentów.) Większe zmiany można dzielić na subagentów z rozłącznymi plikami: logika (autoload, data/tree.json, v2_rules.json), fabuła (story_v2.json i teksty w JSON), grafika (sprites.gd, pal.gd, scenes/train/*), interfejs (scenes/main.gd, scenes/ui/*, tests/ui_*).
- Zakończenie (autorka, 17 grudnia, zapamiętaj): rozmowa przy stole demona w części 11 („Czemu mnie nie zatrzymujesz?”, „Zawsze są jakieś konsekwencje…”) i myśl „Czyżby on tego chciał?” przy portalu to dwie osobne chwile. Przez portal przechodzi tylko demon; wybuch wyrzuca konduktora razem ze zwierzakiem do innego świata (łąka niebieska, nie fioletowa).
- Na później: scena 7 do przerobienia (demon budowany powoli); kartki o nauce, tunelu i wybuchu przepisuje autorka na samym końcu, wtedy przypomnieć jej, dobrze opisując problem (budowa maszyny to duże zbieranie i budowanie, fabuła z poczuciem odkrywania, zgodna z fizyką naszego świata; pilnować spójności jej teorii; `PRZEKAZANIE.md`, „Otwarte sprawy”).
- Maszynka do kasowania pokazuje TYLKO bilet: zielona = jedzie do pracy, żółta = wraca do domu, czerwona = gapowicz (autorka, 18 grudnia: żółta zostaje). „Wywal” tylko przy wyrzucaniu z pociągu; zmiana sojusznika to „Pożegnaj się”.
- Tempo (autorka, 17 grudnia): życie 0 to samouczek z duchem, 1. życie to początki, ok. 30 min; kolejne ok. 1,5 h. Skracać tylko tak, żeby nie ujmować zbierania informacji, rzeczy, ciekawostek i kolekcji (`v2_rules.pace`).
- Światy (listy autorki w `SWIATY.md`): przy każdej wizycie losowane kolory, niebo, słońce i księżyc, to, co lata, drzwi na peronie; ludzie wchodzą i wychodzą drzwiami; czarny przystanek ma fioletowe oczy na niebie.
- Nowe wydanie (tag `v0.2.x`) tylko za zgodą autora. Na itch.io nic nie publikujemy bez jego zgody.

## Zasady kodu

- Bez `class_name`, wcięcia tabulatorami, klucze stanu w camelCase.
- Liczby z JSON to float: `int()`/`float()` przy porównaniach; `[12.0].has(12)` to false; `max()` zwraca int (używaj `maxf`/`mini`). Nowe pola z id w zapisie dopisz do `Save.INT_KEYS`.
- Stan: `Game.meta` (trwały), `Game.run` (pętla); rozbudowa w `run.x`/`meta.x` (`Ext`), wersja 0.2 w `run.v2`/`meta.v2` (`Cond`). Zdarzenia: `Bus.v2_event(kind, info)`.
- Paleta: szarości, biel, czerń, fiolet (stałe `Pal`); bez żółtego, zielonego i czerwonego poza złotem w drzewku, drobnymi czerwonymi detalami, diodą kasownika (Prompt 7) i małymi kośćmi wieku, czerwoną i niebieską (Prompt 14). Wyjątki z Promptów 30–31: światy w osobnych abstrakcyjnych kolorach (`world_art.RAMPS`), opaski czarnych walizek (zielony, niebieski, żółty, czerwony, brązowy, biały, różowy, pomarańczowy; kolor = dziedzina zawodów), żółty i szary papier kartek, kolory mówiących i gracza (`Pal.MOWI_TLO`, `MOWI_ROZMOWA`, `INFO_ROZMOWA`, `GRACZ` tylko dla słów gracza), zielony i żółty lek w strzykawce, czerwona krawędź przy krwawieniu. Z odpowiedzi po Promptach 30–31: ubrania pasażerów w kolorach mody frakcji (`Sprites.FASHION`, `story_v2.factionFashion`) i łąka w zakończeniu; ściany, dywan i pokój w pociągu nigdy zielone, żółte ani czerwone.
- Teksty dla gracza po polsku, naturalnie, bez dat; nie tłumaczyć pętli ani światów; o wybuchu gracz dowiaduje się dopiero przy 75% drzewka (scena z naukowcem, karteczka, skrawek dla sojusznika naukowca; `v2_rules.ending`).

## Testy (z folderu `godot`, Godot 4.4 w wersji konsolowej)

```
Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/v2_selftest.tscn      # WYNIK: OK
Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/ext_selftest.tscn     # WYNIK: OK
Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/compile_check.tscn    # WYNIK: OK (kompilacja wszystkich skryptów, też interfejsu)
Godot_v4.4-stable_win64_console.exe --path . res://tests/ui_tour.tscn -- --shot=<folder> --tour   # 0 linii TOUR_ERR
Godot_v4.4-stable_win64_console.exe --path . res://tests/ui_v2_tour.tscn -- --shot=<folder>       # V2TOUR_DONE errors=0
Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/sim.tscn -- --loops=8 --seed=7 --cps=4   # balans
Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/sim.tscn -- --loops=3 --seed=7 --rich=0.76 --enddbg   # szybki test końca gry (start z drzewkiem 76%)
```

Bot w `tests/sim.gd` gra całą grę jak gracz, także koniec: skrawek, naukowiec-sojusznik, kroki s1–s8 (wytwarza, buduje maszyny, kupuje ołów od pasażerów po rozmowie z mężczyzną w niedźwiedzim polarze), Ładunek przy stole demona. Gdy życie trwa ponad ok. 665 min, naciska „Zakończ”.

W sesji Claude Code w chmurze (Linux) to samo robi `bash dev/godot.sh test` (logika i kompilacja), `bash dev/godot.sh tour <folder>` (zrzuty w wirtualnym ekranie) i `bash dev/godot.sh sim`; skrypt sam pobiera Godota 4.4, a `.claude/settings.json` pozwala go uruchamiać bez pytania.

Zrzuty z testów oglądaj, zanim uznasz zmianę za gotową. CI (`.github/workflows/build.yml`) uruchamia testy logiki, eksportuje Windows i web i odświeża GitHub Pages przy pushu na `main`.
