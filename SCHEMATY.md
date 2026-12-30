# Schematy do wypełnienia (dla autorki)

Każdy schemat to lista pól. Wystarczy wpisać kilka wariantów w każdym polu; gra sama losuje i łączy je w nowe wersje, więc nie trzeba wymyślać każdej rzeczy od zera. Przykłady w nawiasach są z tego, co już jest w grze.

## 1. Światy (tło przystanku i widok za oknem)

Nowy, prostszy schemat (17 grudnia, 20 światów, opisy autorki słowo w słowo): `SWIATY.md`.

Przystanki są stałe, światy wokół nich losowe przy każdej wizycie. Jeden świat to zestaw pól; z kilku wpisów w każdym polu gra składa kolejne światy.

| Pole | Co wpisać | Teraz w grze |
| --- | --- | --- |
| Kolory | 3–5 kolorów od najciemniejszego do najjaśniejszego | Mosiądz: brąz, miedź, złoto; Szkło: granat, turkus, biel |
| Niebo | co jest nad przystankiem | to samo niebo we wszystkich światach, inny kolor |
| Podłoże | po czym się chodzi | peron |
| Budynki | kształt i wielkość | ten sam rysunek miasta, inny kolor |
| Okna budynków | świecą, są ciemne, nie ma ich | świecą |
| Ruch w powietrzu | co lata albo spada | pył |
| Ludzie z daleka | sylwetki: dużo, mało, nikogo | sylwetki idące do miasta i od miasta |
| Za oknem w czasie jazdy | rzeczy, które mija pociąg (może być wszystko) | ptaki, liście, kartki, słońce i księżyc |
| Znak czarnego przystanku | po czym widać, że to czarny przystanek | czarny peron |
| Nastrój | jedno słowo | brak |

Jak tego użyję: każdy świat dostaje losowo kolory, niebo, budynki i ruch z twoich list, więc z 5 wpisów w każdym polu wychodzi kilkaset różnych światów. Grafika na razie zmienia tylko kolory; resztę pól narysuję, gdy przyjdzie czas na grafikę.

## 2. Notatki z opisem przystanku (dziennik „Przystanki”)

Jedna notatka = 1–3 krótkie zdania. Pola:

| Pole | Co wpisać |
| --- | --- |
| Przystanek | numer (2–17) albo „każdy” |
| Etap | wcześnie, środek, późno (później = więcej prawdy o drzwiach) |
| Kto pisze | poprzedni konduktor, pasażer, sam konduktor |
| Co widać | jedna rzecz na peronie (rozkład, tablica, drzwi) |
| Dokąd idą ludzie | kto wysiada i gdzie znika |
| Jedna rzecz niejasna | coś, co zostaje bez odpowiedzi |

Kolejność odkrywania (żeby notatki do siebie pasowały):
1. Przystanki są zawsze te same, świat wokół nich nie.
2. Ten sam człowiek wsiada i wysiada zawsze na tych samych przystankach.
3. Na peronie są drzwi.
4. Drzwi prowadzą tam, gdzie ktoś mieszka albo pracuje.
5. (twoje dalsze wyjaśnienia)

Wnioski z tego, co już jest w grze:
- Skoro świat wokół przystanku jest inny przy każdej wizycie, a człowiek zawsze wysiada na swoim przystanku i wraca do swojej pracy, to do jego świata prowadzą drzwi, a nie peron.
- Rozkład z urwanym 1. i 18. przystankiem pasuje do tego, że pociąg na nich nie staje.
- Teraz w dzienniku fragmenty są przypisane do światów (Mosiądz, Czerń, Szkło, Druga czerń, Kości), ale mówią o przystankach („Brass Alley to świat pary…”, „Peron Nameless jest czarny…”; od 25 grudnia nazwy przystanków w tekstach są po angielsku). To zgrzyta z zasadą „przystanki stałe, światy losowe”; po twoich notatkach rozdzielę je na notatki o przystankach i o światach.

Pytania (tak albo nie):
- Czy drzwi mają być widać na peronie w grafice?
- Czy konduktor może przejść przez drzwi?
- Czy każdy przystanek ma jedne drzwi?
- Czy na czarnym przystanku też są drzwi?
- Czy świat za oknem w czasie jazdy to ten sam świat co przy następnym przystanku?

## 3. Rozmowy w tle (do łączenia)

Zapis w `godot/data/story_v2.json`, klucz `talks`. Są trzy sposoby; można je mieszać.

**a) Rozmowa z wariantami.** W każdym zdaniu kilka wersji, gra bierze jedną:
```
{"A": "f", "B": "m",
 "parts": [
  ["A", ["Znowu spóźniony.", "Znowu tłok.", "Znowu ten sam wagon."]],
  ["B", ["Zawsze tak jest o tej porze.", "Przyzwyczaisz się."]]
 ]}
```
„A” i „B” to dwie osoby, „C” to trzecia (można ją dodać); „f” albo „m” to płeć (można pominąć). `"hat": "B"`: B to ktoś w kapeluszu.

**b) Klocki według tematu.** Gra łączy dowolny początek z dowolną odpowiedzią i dowolnym końcem z tego samego tematu (4 początki × 4 odpowiedzi × 3 końce = 48 rozmów):
```
"mix": {"praca": {"A": ["początek 1", "początek 2"], "B": ["odpowiedź 1", "odpowiedź 2"], "A2": ["koniec 1"]}}
```

**c) Słowa do wstawienia.** W zdaniu w nawiasach klamrowych:
- `{przystanek}`: losowy przystanek z nazwą;
- `{zawod}`: zawód mówiącego;
- `{frakcja}`: frakcja mówiącego;
- własne listy, np. `"words": {"jedzenie": ["chleb", "zupa", "jabłko"]}` i w zdaniu `{jedzenie}`.

Gra pamięta ostatnie 20 rozmów i ich nie powtarza; gdy wszystkie już były w tym życiu, pasażerowie mówią zwykłe pojedyncze zdania.

## 4. Monitor w pokoju konduktora

Autorka, 30 grudnia: wiadomości z innych światów i z miast przy przystankach, w działach: historia, wiadomości, memy, polityka, dramy. Dział to pole `sec`, widać go małym napisem nad nagłówkiem.

Klucz `monitor`. Pojedyncze rzeczy (`sec`, `head`, `lines`, `photo`), a do łączenia:
```
"mix": {"head": ["nagłówek 1", "nagłówek 2"], "lines": ["zdanie 1", "zdanie 2", "zdanie 3"], "photo": ["dziwne zdjęcie 1"]}
```
Gra bierze jeden nagłówek, 1–3 zdania i czasem zdjęcie. Działają warianty i słowa w klamrach jak w rozmowach.

## 5. Wydruki

Twoja odpowiedź (18 grudnia): wydruk to książka, gazeta albo inna rzecz, którą wybiera pasażer; widać tylko okładkę (1 strona). Teraz w grze: wydruk to przedmiot „Wydruk” (4 kartki i tusz, 20 s w maszynie do przekładania książek); pasażerowie kupują go za 16.

Od 25 grudnia: pasażer, który chce wydruku, losuje okładkę z tej listy. Okładkę widać w rozmowie z nim (obok jego twarzy) i w ekwipunku przy „Wydruku” (okładka ostatniego wydruku). Wydruk z monitora, który ma nagłówek, dostaje ten nagłówek. Dopóki lista jest pusta, okładek nie widać. Tytuł nie łączy się z danymi pasażera (frakcja, zawód).

Schemat jednej okładki (klucz `prints`):

| Pole | Co wpisać |
| --- | --- |
| Rodzaj | książka, gazeta, czasopismo, ulotka, rozkład… |
| Tytuł na okładce | kilka wariantów |

## 6. Symulacja (1101 minut, teraz 2376)

To nie jest część gry. To program, który gra sam (bot), żeby zmierzyć długość gry; gracz nic z tego nie widzi. Wcześniej przejechał 8 żyć konduktora, razem 1101 minut jazdy (jedno życie 100–186 minut). Teraz, po trasie 17 przystanków i zakończeniu, te same 8 żyć to 2376 minut (jedno życie 169–440 minut). Bot nie umie rozmawiać z naukowcami ani zbierać części, więc nigdy nie dochodzi do wybuchu; liczba mówi tylko, jak długo trwa jazda bez zakończenia.

## 7. „Zdrajcy to poprzedni konduktorzy”: gdzie można to wstawić

Miejsca, w których naraz dzieje się mało:
1. Czwarte przesłuchanie zdrajcy po zd1–zd3 (dziennik „Fabuła”, temat „Zdrajcy”). Przesłuchania przychodzą pojedynczo i rzadko. zd1 mówi już, że zdrajcy kiedyś sprzedawali bilety.
2. Kartka poprzedniego konduktora na dłuższym postoju (11., 21., 31. przejazd), gdy pociąg dłużej stoi i pokój jest otwarty.
3. Wydruk z monitora w pokoju, późno w grze (po zbudowaniu maszyny do przekładania książek).

Rozstrzygnięte (autorka, 19 grudnia): NIE WSTAWIAĆ. Gracz domyśli się sam z rozmów i zdjęć, więc żadna kartka, przesłuchanie ani wydruk nie mówi tego wprost.

## 8. Kobieta z pierwszego testu: kłamczyni

Jak jest teraz w grze: przy pierwszym spotkaniu demon każe oddać ludzi na ślepo, wśród nich lekarza (zielona opaska). Chwilę później kobieta sama podchodzi do konduktora: „Przepraszam… czy ktoś widział lekarza? Czy w pociągu są pasażerowie z zieloną opaską na walizce? Ktoś potrzebuje pomocy.” Konduktor idzie z nią, pasażer przy oknie oddycha coraz rzadziej i umiera. Wszyscy inni boją się konduktora.

Odpowiedzi autorki (17 grudnia). Całej historii nie opowiadać od razu; konduktor dowiaduje się powoli, co się stało, jak i dlaczego.
1. Kim był dla niej zmarły: jeszcze nie wiadomo. Pomysł: pasażer rozpoznał kobietę, np. ze zdjęcia dziadków; robienie zdjęć w pociągu to bardzo rzadka rzecz.
2. Pasażer nie idzie do konduktora; mówi innemu pasażerowi, że się boi, bo to kobieta, którą widział na zdjęciu dziadków (Claude ma ulepszyć to wytłumaczenie).
3. Nie może to wyglądać na morderstwo, żadnej krwi (Claude daje 5 propozycji). Kiedy: już na peronie. Pasażer ją widział, kojarzył, myślał skąd i sobie przypomniał; bez szczegółów, ogólnie.
4. Dlaczego podeszła: jej instynkt, żeby pomóc, jest silniejszy niż strach przed konduktorem; tak chce zostać jego sojuszniczką (Claude ma ulepszyć pomysł).
5. Wcześniej nie mogła go zabić, bo lekarz by go odratował, a ludzie bardziej uwierzyliby w jego historię. Nie każdy uwierzył: pasażer już na peronie mówił wsiadającym, że coś jest nie tak z tą kobietą. Konduktor najwyżej dowiaduje się tego od pasażerów, gdy pyta innych o tego pasażera.
6. Jest zdrajczynią, a zdrajca to były konduktor, więc wie coś o konduktorach. Tego się tu nie tłumaczy (informacja dla Claude'a; może później, w połowie albo pod koniec gry).
7. Kiedy konduktor się domyśla: najpierw przestaje jej ufać, bo do niego podeszła (nie jest naiwny), ale nie jest pewny (Claude ma zaproponować resztę).
8. Co z nią zrobi, to wybór gracza.
9. Konduktor wraca w kolejnych życiach i pamięta; ta pasażerka już nie wraca.

Decyzje autorki (17 grudnia, druga odpowiedź):
- Jak: zabrała mu czas, ale tylko sekundy bicia serca (nie np. 50 lat), więc nic go nie zniszczyło i nie wygląda to na morderstwo, bez krwi. Mogła to zrobić bez maszynki: konduktor nie potrzebuje jej na zawsze; sam odkrywa to tuż przed końcem drzewka ulepszeń (wtedy maszynkę można rozebrać na części z inżynierem i naukowcem). To, jak to zrobiła, ma być w fabule wyjaśnione.
- Zdjęcie dziadków (pkt 2): tak. Pasażer na peronie skojarzył ją ze starym zdjęciem dziadków, na którym stoi obok nich w mundurze konduktora, z tą samą twarzą; zdjęcia są rzadkie, więc rodzina trzyma je jak skarb. Do konduktora nie poszedł (boi się konduktorów, a ona też była konduktorką), szeptał wsiadającym; mało kto uwierzył.
- Dlaczego podeszła (pkt 4): tak. Innym wydaje się, że chęć pomocy była silniejsza niż strach; naprawdę chce być blisko nowego konduktora i zdobyć jego zaufanie. Co znaczy zielona opaska, wiedzą wszyscy, więc to nie jest jej błąd. Konduktor rozpoznaje coś dzięki temu, co widział za barem (powód realistyczny; podstawa z prawdziwych badań tylko dla Claude'a, nie do fabuły: sprawcy często sami zgłaszają się do pomocy i trzymają się blisko władzy, są spokojni, patrzą na władzę, nie na ofiarę; motyw: zazdrość, skoro ona nie dostanie kolejnej szansy, nikt jej nie dostanie albo zajmie czyjeś miejsce).
- Kiedy się domyśla (pkt 7): w 1. życiu tylko pierwsza nieufność (myśl, propozycje w raporcie). Nie przez kolory opasek. Nie przez zdjęcie w walizce zmarłego, bo zmarły nie wraca (fabuła jest jedna i się nie cofa).

Pytanie innych o zmarłego (pkt 5; od 25 grudnia gotowe w grze, czeka na twoje zdania; dopóki są puste, przycisku nie ma):

| Pole (klucz w `story_v2.json`, `firstTest`) | Co wpisać |
| --- | --- |
| Napis na przycisku (`whoAsk`) | jeden krótki napis |
| Szept (`whisper`) | zdania tych, którzy wsiadali ze zmarłym na tym samym peronie (że coś jest nie tak z tą kobietą); ile chcesz |
| Nic nie wiem (`whisperNo`) | zdania pozostałych pasażerów; ile chcesz |
| Myśl konduktora po pierwszym szepcie (`whisperThink`) | jedno zdanie albo nic |

Jak to działa w grze, gdy wpiszesz zdania: od 2. życia w zwykłej rozmowie z „!” jest przycisk z twoim napisem. Każdego można zapytać raz na całą grę, najwyżej 2 osoby na życie. Raz na życie, na zwykłym przystanku (szansa 12%), jeden ze świadków może wsiąść do wagonu konduktora z „!”. Zdania w złym rodzaju (np. „widziałem” u kobiety) gra pomija, więc możesz pisać w obu formach.

## 9. Banknoty kolekcjonerskie (autorka, 17 i 25 grudnia; w grze)

Razem 100 banknotów i wszystkie da się zebrać: 24 nasze prawdziwe i 76 z innych światów.

- **Prawdziwe** (wygląd stały, każdy raz): Złoty 10, 20, 50, 100, 200, 500; Euro 5, 10, 20, 50, 100, 200, 500; Dollar 1, 2, 5, 10, 20, 50, 100; Yen 1000, 2000, 5000, 10000.
- **Z innych światów, Twoje nazwy:** Lu, Śnieżki (Snowflakes), Koniczyny (Clovers), Morskie rybki (Seafry), Czerwona Runa (Red Runes), Żyła (Veins), Liście Dębu (Oakleaves), Yin i yang (Yinyang), Korony (Crowns), Insygnia (Insignia), Berło (Scepters), Kostki (Dice), Izuna, Miedziaki (Coppers), Metalówki (Metals), Mity (Myths), Plastik (Plastic), Ziemniaki (Spuds), Orzech (Nuts).
- **Z innych światów, podobne nazwy od Claude'a, tak jak „Korony → Insygnia, Berło”** (skreśl, co się nie podoba): Mo, Ki, Sople (Icicles), Szrony (Frosts), Paprocie (Ferns), Osty (Thistles), Muszle (Shells), Koralowce (Corals), Glify (Glyphs), Sygile (Sigils), Tętna (Pulses), Arterie (Arteries), Kora (Barks), Szyszki (Pinecones), Dzień i noc (Daynight), Słońce i księżyc (Sunmoon), Domina (Dominoes), Żetony (Tokens), Kitsune, Tanuki, Blaszki (Tins), Cynki (Zincs), Legendy (Legends), Baśnie (Fables), Winyle (Vinyls), Nylony (Nylons), Rzepy (Turnips), Buraki (Beets), Żołędzie (Acorns), Kasztany (Chestnuts).

Każda nazwa to jedna waluta. Nic się nie skleja. Jednej waluty są najwyżej 2 banknoty.

Wygląd (gra losuje po jednej pozycji; możesz dopisać albo skreślić):

| Lista | Pozycje |
| --- | --- |
| Kształt | prostokąt, prostokąt pionowy, prostokąt na skos, skrawek, kwadrat, trójkąt, koło, owal, liść, sześciokąt, kropla, gwiazda, tarcza, bilet ze ściętym rogiem |
| Na środku | najczęściej twarz (za każdym razem inna) albo postać mityczna: smok, jednorożec, feniks, syrena, meduza, minotaur, gryf, cyklop, pegaz, kraken, sfinks, wilkołak, faun; czasem rzecz z nazwy (koniczyna, kość do gry, orzech…) |
| Kolor | losowy, jeden albo przejście dwóch |
| Ramka | falbanki, kropki, kreski, fale, brak, mieszana |
| Wzór w tle | kropki, paski, kratka, pętle, brak |
| Stan | nowy, zgięty, naderwany róg, sklejony taśmą, pogniecione |

Bez powtórek: dwa banknoty mają najwyżej 3 takie same cechy (Twoje: „wzór kolor i kształt”), a środek nigdy się nie powtarza.

Własny banknot: od 10 znalezionych, z części znalezionych banknotów. Osiągnięcia: pierwszy banknot, 10, 50, 100, własny banknot. W Kolekcji same obrazki, bez liczby i podpisów.

Jak się je znajduje: banknot leży na podłodze wagonu albo na peronie przy drzwiach i lekko błyska; gracz musi go kliknąć. Naraz leży najwyżej jeden.

Drobne: nie ma. Wymyślimy je później, gdy banknoty będą gotowe (autorka, 25 grudnia).

## 10. Ciekawostki (autorka, 18 grudnia)

Mini ciekawostki, niedosłowne, które nie przeszkadzają w fabule: zdjęcie z podpisem z tyłu albo notatka. Mały wstęp do świata i jego historii (więcej tajemnic w 2. grze). Tematy można łączyć: dawne czasy (dawno, masa czasu temu: walki z demonami, bunty w pociągach, panika i nowa rzeczywistość 1000 lat temu) i pierwszy konduktor; nie musi być tylko jedno. Każda znaleziona ciekawostka zostaje na całą grę i widać ją w menu, w Kolekcji („Zdjęcie” albo „Notatka”, a po najechaniu treść). Teraz w grze: 7 zdjęć i 4 notatki autorki (18 i 25 grudnia; zdjęcie pociągu bez dachu ma już rysunek), bez tytułów, w każdym miejscu poza rozmową.

Schemat jednej ciekawostki (klucz `curios.list`):

| Pole | Co wpisać |
| --- | --- |
| Postać | zdjęcie albo notatka |
| Temat | dawne czasy, pierwszy konduktor albo oba |
| Gdzie | skrytka, rzeczy zgubione, dron, toaleta, chłodnia, szafka, lustro, pokój albo rozmowa; puste = każde miejsce poza rozmową |
| Tytuł | niepotrzebny (autorka, 18 grudnia) |
| Zdjęcie: co na nim widać | dla rysunku (narysuję je później, w grze tego zdania nie widać) |
| Zdjęcie: podpis z tyłu | 1–2 krótkie zdania albo słowa (to gracz czyta); może być pusty |
| Zdjęcie: data | w rogu z tyłu, np. 13.07.1589 (może jej nie być) |
| Notatka: treść | 1–3 krótkie zdania |
| Rozmowa (tylko „rozmowa”) | kilka kroków: co mówi pasażer, jedno dobre zdanie konduktora i 1–2 złe; złe zdanie kończy rozmowę, ciekawostka zostaje do znalezienia u kogoś innego |

Przykład do wypełnienia (bez treści):

```
Postać: zdjęcie
Temat: dawne czasy + pierwszy konduktor
Gdzie: skrytka
Tytuł:
Co na nim widać:
Podpis z tyłu:
```

W grze: przy kliknięciu miejsca jest 15% szansy na ciekawostkę z tego miejsca, której jeszcze nie masz; zwykły pasażer ma 10% szansy, że zacznie krótką rozmowę o ciekawostce (`v2_rules.curios`). Zdjęcie pokazuje się jako stare zdjęcie (przód pusty, rysunek później); „Odwróć” pokazuje tył z podpisem i datą w rogu. Notatka to urwana kartka z treścią.

## 11. Obłąkaniec (autorka, 19 grudnia: ma być, zdania usunięte)

W grze: ten sam mężczyzna, od 2. życia, po kartce „nie ma kierowcy”. Czasem wsiada na bezpiecznym przystanku, jedzie 2–4 przystanki i wysiada. Tylko on mówi o maszyniście. Na jeden przejazd mówi jedno zdanie: najpierw po kolei, a po ostatnim losowo. Bez zdań nie wsiada.

Jak pisać (sprawdzone w grze): w rodzaju męskim; bez cudzysłowu (gra sama go dodaje); zdań ile chcesz. Najpierw idą wszystkie po kolei przez całą grę (także po śmierci konduktora), potem losowo (to samo zdanie może paść dwa razy z rzędu). Gracz słyszy zdanie tylko wtedy, gdy podejdzie do „!” nad jego głową; niewysłuchane zdanie czeka na następny przejazd. Znika tylko wtedy, gdy gracz odda go w daninie (od 25 grudnia nie zabiera go losowe znikanie ludzi). Wyrzucić go nie można, bo nie ma go w dzienniku.

Autorka, 25 grudnia: obłąkaniec mówi jak szaleniec, ale jego słowa zapowiadają to, co będzie (np. wybuch pod koniec); ma też robić coś szalonego (ruch: `GRAFIKA.md`, 32a).

W grze (autorka, 25 grudnia; w tej kolejności). Te zdania będą bardzo ważne w drugiej grze:
1. Wszyscy już umarliśmy, piekielny ogień nas dosięgnął.
2. Przepaść, przepaść, wszędzie przepaść.
3. Nikt tu nie prowadzi. Słyszałeś koła? One mówią… One… mówią!
4. Słyszysz? Jeszcze nie wyskoczyli, sufit pęknie, pęknie sufit, niebo, niebo pęknie.
5. Liczyłem przystanki… Przystanki są… i ich nie ma…
6. Spłoniemy wszyscy naraz. Ładnie, prawda? Razem.
7. Pociąg nie ma końca!!… A koniec jest bliski!!
8. Ty też już kiedyś umarłeś. Widać po oczach.
9. Po ogniu jest trawa. Zielona, mówię ci, zielona!

## 12. Wspomnienia konduktora (animacje bez słów)

Krótkie, ciche animacje z dawnego życia konduktora. Na ekranie nie ma słów: gracz nic nie czyta, a poznaje bohatera i może go polubić (autorka, 24 grudnia). Animacje mają być przy oknie (chwila ciszy), przy śnie i przy omdleniu (Twoja odpowiedź z 24 grudnia).

Jak jest teraz w grze:
- Jedyne wspomnienie to bar na samym początku pierwszej gry: gracz czyta tam rozmowę (11 krótkich kwestii, kliknięcie pokazuje następną, Esc pomija). Rozmowę zatwierdziłaś w odpowiedzi po Prompcie 32; ruch (wycieranie szklanki, shaker) narysował Claude i podmienisz go przy grafice.
- Dawnych 7 stron „Wspomnienia” nie ma już w dzienniku. Spisał je Claude; starszej rozmowy nie ma w historii, więc nie wiadomo, ile było w nich Twoich słów.
- Chwila ciszy: na dłuższym postoju, w pokoju, jest przycisk „Popatrz przez okno”. Gra stoi 15 sekund, przyciski znikają, widać pokój i okno. Jest dobrowolna: gracz musi wejść do pokoju i kliknąć, więc wspomnienie tylko przy oknie łatwo przegapić.
- Sen (od 2. życia): ekran prawie ciemny przez 3–5 przystanków; po zastrzyku do następnego przystanku; po zaśnięciu na stojąco przez 5–6 przystanków. W symulacji sen w łóżku ok. 2–3 razy na życie i ok. 2 razy na stojąco.
- Omdlenie: prawie czarny ekran przez 5 sekund. Jest rzadkie (w symulacji 7 razy na 11 żyć), więc wspomnienie tylko przy omdleniu mało kto zobaczy.
- W tych trzech chwilach gra już wie, że się zaczynają, więc będzie można tam wstawić animację. Same animacje narysujemy przy grafice (`GRAFIKA.md`, punkt 32a); Twoje zdania „co widać” też trafią tam, a nie na ekran.

Odklejenie (autorka, 25 grudnia; w grze): przy stole demona, gdy demon wita konduktora, czasem przystanek przygasa falami, a zamiast „Usiądź” są dwa przyciski. „Skup się”: rozmowa idzie dalej, wspomnienie czeka na następny raz. „Przypomnij sobie”: wspomnienie na cały ekran, potem myśl „Ciekawe, czy będę musiał grać w szachy…”, demon wstaje i znika, a w wagonie brakuje ludzi (tylu, ilu wypadnie na kostkach; zostaje co najmniej 5, nie znikają osoby z fabuły ani sojusznicy). Raz w całej grze, bo na razie jest jedno takie wspomnienie.

Co napisać: przy każdym wspomnieniu jedno zdanie: co widać w animacji. To zdanie jest tylko do rysowania; gracz go nie zobaczy.

Ile: ile chcesz (w planie było 5–10).

Wspomnienie nie może zdradzać tego, co gracz poznaje później (np. kobieta z baru wsiada do pociągu dopiero w 10. życiu, a zakończenie jej wątku jest w drugiej grze).

Twoje ustalenia o jego przeszłości (z notatek z 7, 11 i 17 grudnia; skreśl, jeśli coś nie jest Twoje albo było tylko dla Claude'a):
- ma 32 lata; pamięta całe swoje dawne życie, ale nic o tym świecie (11 grudnia: to kolejny sekret);
- rozbita rodzina; mama zmarła, gdy miał 19 lat;
- był kasjerem i stracił pracę przez nieporozumienie; potem był barmanem (stąd przeczucie przy gapowiczach);
- dzień przed pociągiem to on pierwszy zagadał do kobiety z baru;
- demon znał go wcześniej (to raczej wiedza tylko dla Claude'a: gracz ma się tylko domyślać);
- bar to jego ostatnie wspomnienie z dawnego życia;
- 11 grudnia: wspomnienie z baru może wrócić później: konduktor zawstydzony, nieśmiały, kobieta pyta, czemu zagadał;
- charakter: lekkie skłonności psychopatyczne, bez śmiechu i bez oddawania ludzi bez litości.

Szczegóły z dawnych 7 stron (ojciec i trzaskanie drzwiami, zmiana numeru telefonu, pieniądze w szufladzie i inne) wymyślił Claude; nie musisz ich używać.

Twoje wspomnienia (autorka, 25 grudnia; w grze jest tylko 9., reszta czeka na Twoje „tak” i na animacje):
1. 7 lat. Pogrzeb ojca. Trzyma mamę za rękę i nie płacze. Ludzie odchodzą na stypę, mama upada na kolana i płacze, ktoś ją przytula, a on patrzy i nie rozumie, co się dzieje. Pyta, kim jest leżący pan (w tym wspomnieniu może mówić; autorka, 25 grudnia).
2. 13 lat. Droga do szkoły. Czarny kot patrzy na niego i przechodzi przez ulicę, ludzie jakby go nie widzieli, kot znika. Sekundę później wypadek po drugiej stronie ulicy: samochód pijanego kierowcy, który miał trafić w niego, trafia w inny samochód. Części aut przelatują o centymetr obok niego.
3. 18 lat. Urodziny, mama zabiera go do studia tatuażu. Wybiera kruka z koniczyną i nie wie, że taki sam miał ojciec. Zdradza to kadr na oczy mamy: zmieniają się, a potem delikatnie uśmiecha się do syna. Że to tatuaż ojca, wyjaśnia wspomnienie 10.
4. 21 lat. Adoptuje psa, który ma 4 lata. Pies nie patrzy na niego, tylko na psy wokół. Pies umiera ze starości, gdy on ma 29 lat.
5. 26 lat. Praca za barem. (do opisania)
6. 31 lat. Dziewczyna pierwszy raz pojawia się w barze. (do opisania)
7. Ok. 10 lat. Wspomnienie psychopatyczne. (do opisania)
8. Rozmowa z terapeutą; terapia pomaga. (do opisania)
9. Szachy w parku ze starszym mężczyzną, który zawsze go ogrywał i opowiadał, jak poznał żonę: ona miała 20 lat, on 23, przyszedł z kolegą, ona grała w szachy, a ludzie stali i komentowali. (przy stole demona)
10. Pół roku po tatuażu. Przegląda z mamą zdjęcia. (autorka, 25 grudnia)
11. Kilka dni później: choroba mamy (rak). Mama umiera, gdy on ma 19 lat. (autorka, 25 grudnia: „zapisz sobie tylko”)

Przy wspomnieniach nie dawać własnych propozycji (autorka, 25 grudnia).

Do decyzji (możesz odpowiedzieć przy pisaniu):
1. We śnie i przy omdleniu ma przychodzić wspomnienie, czy tylko krótka animacja, jak konduktor zasypia albo mdleje?
2. Jak często? Jeśli przy każdej chwili ciszy, 5 wspomnień skończy się w 1. życiu, a 10 w 2.–3.; gra ma 11 i więcej żyć. Ma tak być, czy rzadziej, np. jedno na życie?
3. Po kolei przez całą grę (po śmierci przychodzi następne), czy w każdym życiu od początku?
4. Czy powrót wspomnienia z baru (Twój pomysł z 11 grudnia) ma być jednym z nich?

```
Wspomnienie 1
Co widać:
Kiedy (rozmowa z demonem, okno, sen, omdlenie; puste: obojętnie):

Wspomnienie 2
Co widać:
Kiedy:

(tak dalej)
```

## 13. Kartka na 4.–5. życie

Kartka konduktora, którą gracz znajduje w 4. albo 5. życiu (po kartce z przepisem na tabletki z kofeiną). W grze nie trzeba nic zmieniać: gdy ją napiszesz, wstawię ją do listy kartek. Bez podpowiedzi, że zdrajcy to poprzedni konduktorzy (twoja decyzja z 19 grudnia: gracz domyśli się sam).

```
Od którego życia (4. albo 5.):
Tekst kartki:
```

## 14. Moment zaufania (sojusznik się zgadza)

Twój pomysł (24 grudnia): „człowiek, który postanawia mu pomóc, to jest moment zaufania, na początek jeszcze nie do konduktora, ale w niedorzeczności niektórych rzeczy”. W grze jest już miejsce na to zdanie: gdy pasażer zgadza się zostać sojusznikiem, mówi jedno z twoich zdań (gra losuje), jak inni pasażerowie na dolnym pasku.

W grze (autorka, 25 grudnia; te same dla kobiety i mężczyzny):
1. W porządku… Tylko proszę mnie nie oddawać…
2. Wydaje się pan taki… ludzki… prosząc o pomoc. Dobrze… Pomogę.
3. Tylko tyle? Dobrze… dobrze… Okej, szybko to zrobię i tyle, i tyle.

## 15. Napisy końcowe i zwiastun

Miejsca na twoje teksty są gotowe w `story_v2.json`: `ending.credits` (twój podpis, grafika, dźwięki, testerzy, pomoc AI, podziękowanie, gdzie śledzić twoje gry) i `ending.trailer` (zdania mini zwiastuna drugiej gry, po kolei na czarnym tle, dopóki nie będzie animacji). Puste gra pomija. Kolejność i część obowiązkowa: `NAPISY.md`.
