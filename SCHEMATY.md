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
- Teraz w dzienniku fragmenty są przypisane do światów (Mosiądz, Czerń, Szkło, Druga czerń, Kości), ale mówią o przystankach („Zaułek Mosiężny to świat pary…”, „Peron Bezimiennej jest czarny…”). To zgrzyta z zasadą „przystanki stałe, światy losowe”; po twoich notatkach rozdzielę je na notatki o przystankach i o światach.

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
„A” i „B” to dwie osoby; „f” albo „m” to płeć (można pominąć).

**b) Klocki według tematu.** Gra łączy dowolny początek z dowolną odpowiedzią i dowolnym końcem z tego samego tematu (4 początki × 4 odpowiedzi × 3 końce = 48 rozmów):
```
"mix": {"praca": {"A": ["początek 1", "początek 2"], "B": ["odpowiedź 1", "odpowiedź 2"], "A2": ["koniec 1"]}}
```

**c) Słowa do wstawienia.** W zdaniu w nawiasach klamrowych:
- `{przystanek}`: losowy przystanek z nazwą;
- `{zawod}`: zawód mówiącego;
- `{frakcja}`: frakcja mówiącego;
- własne listy, np. `"words": {"jedzenie": ["chleb", "zupa", "jabłko"]}` i w zdaniu `{jedzenie}`.

Gra pamięta ostatnie 20 rozmów i ich nie powtarza.

## 4. Monitor w pokoju konduktora

Klucz `monitor`. Pojedyncze rzeczy jak dotąd (`head`, `lines`, `photo`), a do łączenia:
```
"mix": {"head": ["nagłówek 1", "nagłówek 2"], "lines": ["zdanie 1", "zdanie 2", "zdanie 3"], "photo": ["dziwne zdjęcie 1"]}
```
Gra bierze jeden nagłówek, 1–3 zdania i czasem zdjęcie. Działają warianty i słowa w klamrach jak w rozmowach.

## 5. Wydruki

Twoja odpowiedź (18 grudnia): wydruk to książka, gazeta albo inna rzecz, którą wybiera pasażer; widać tylko okładkę (1 strona). Teraz w grze: wydruk to przedmiot „Wydruk” (4 kartki i tusz, 20 s w maszynie do przekładania książek); pasażerowie kupują go za 16.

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

Czekam, które miejsce i na jakich zasadach.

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

## 9. Banknoty kolekcjonerskie (autorka, 17 grudnia; listy do potwierdzenia)

Banknoty są bardzo rzadkie, ale można je znajdować przez całą grę (ok. 100–120 na całą grę, mniej więcej jeden na 40 minut). Znaleziony banknot widać wyraźnie, nie da się go przeoczyć. Bez historii władców i bez opisów: liczy się tylko wygląd.

Waluty (tylko nazwy). Prawdziwe: Złoty i grosz, Dollar i cent, Euro i cent, Yen i sen. Wymyślone przez autorkę, po angielsku, z propozycją Claude'a, jak nazwać „grosze”:

| Po polsku | Waluta | Drobne |
| --- | --- | --- |
| Lu | Lu | Lits |
| Śnieżki | Snowflakes | Drops |
| Koniczyny | Clovers | Leaflets |
| Morskie rybki | Seafry | Scales |
| Czerwona Runa | Red Runes | Marks |
| Żyła | Veins | Beats |
| Liście Dębu | Oakleaves | Acorns |
| Yin i yang | Yinyang | Dots |
| Korony | Crowns | Gems |
| Kostki | Dice | Pips |
| Izuna | Izuna | Tails |
| Miedziaki | Coppers | Bits |
| Mity | Myths | Tales |
| Plastik | Plastic | Chips |
| Ziemniaki | Spuds | Peels |

Nowe waluty: gra skleja 2 albo 3 słowa z listy słów w jedno (np. Snow + Rune = Snowrune, Oak + Fry = Oakfry); drobne bierze od ostatniego słowa. Autorka może dopisywać do listy dowolne słowa.

Wygląd (gra losuje po jednej pozycji z każdej listy; autorka może dopisać albo skreślić pozycje):

| Lista | Pozycje |
| --- | --- |
| Kształt | prostokąt, kwadrat, trójkąt, koło, owal, liść, sześciokąt, kropla, gwiazda, tarcza, bilet ze ściętym rogiem |
| Na środku | rzecz z nazwy waluty (koniczyna, ziemniak, kość do gry, korona, serce, lis, ryba, runa…) albo twarz (bez historii); prawdziwe waluty: znak waluty i liczba |
| Kolor | pasujący do słowa (śnieg biało-niebieski, koniczyna zielony, runa czerwony, miedź miedziany, yinyang czarno-biały) albo gradient |
| Ramka | falbanki, kropki, kreski, fale, brak, mieszana |
| Wzór w tle | kropki, paski, kratka, pętle, brak |
| Nominał | 1, 2, 5, 10, 20, 50, 100, 500, 1000, a dla wymyślonych też dziwne (3, 7, 13, 99) |
| Stan | rzadkie: pogniecione; reszta: nowy, zgięty, naderwany róg, sklejony taśmą |

Bez powtórek: każdy banknot ma 8 cech (waluta, kształt, środek, kolor, ramka, wzór, nominał, stan); nowy może mieć najwyżej 2 cechy takie same jak każdy banknot w kolekcji (25%, czyli poniżej dopuszczalnych 30%).

Własny banknot: gracz składa go z części znalezionych banknotów (kształt, ramka, kropki albo kreski, twarz albo rzecz ze środka, kolor).

Osiągnięcia: pierwszy banknot, 10, 50, 100 banknotów; własny banknot.

## 10. Ciekawostki (autorka, 18 grudnia)

Mini ciekawostki, niedosłowne, które nie przeszkadzają w fabule: zdjęcie z podpisem z tyłu albo notatka. Mały wstęp do świata i jego historii (więcej tajemnic w 2. grze). Tematy można łączyć: dawne czasy (dawno, masa czasu temu: walki z demonami, bunty w pociągach, panika i nowa rzeczywistość 1000 lat temu) i pierwszy konduktor; nie musi być tylko jedno. Każda znaleziona ciekawostka zostaje na całą grę i widać ją w menu, w Kolekcji („Zdjęcie” albo „Notatka”, a po najechaniu treść). Teraz w grze: 6 zdjęć i 4 notatki autorki (18 grudnia), bez tytułów, w każdym miejscu poza rozmową.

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

```
Zdanie 1:
Zdanie 2:
Zdanie 3:
(ile chcesz)
```
