# Schematy do wypełnienia (dla autorki)

Każdy schemat to lista pól. Wystarczy wpisać kilka wariantów w każdym polu; gra sama losuje i łączy je w nowe wersje, więc nie trzeba wymyślać każdej rzeczy od zera. Przykłady w nawiasach są z tego, co już jest w grze.

## 1. Światy (tło przystanku i widok za oknem)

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

Teraz: wydruk to przedmiot „Wydruk” (4 kartki i tusz, 20 s w maszynie do przekładania książek). Pasażerowie kupują go za 16. Nie ma na nim żadnej treści, bo monitor jest pusty i szumi.

Schemat jednego wydruku (klucz `prints`):

| Pole | Co wpisać |
| --- | --- |
| Rodzaj | gazeta, fragment książki, ulotka, rozkład, przepis, list, plakat… |
| Nagłówek | kilka wariantów |
| Zdania | 1–3, kilka wariantów |
| Frakcja | z której frakcji (można pominąć) |
| Wskazówka | nic, kłamca albo zdrajca: drobny szczegół, który pomaga rozpoznać kłamcę albo zdrajcę z tej frakcji |

W grze: każdy wydruk dostaje treść, to, co konduktor ostatnio czytał na monitorze, a gdy nic nie czytał, wylosowaną z `prints` (warianty i słowa w klamrach działają jak w rozmowach). Na razie treści nigdzie nie widać. Gdzie gracz ma ją czytać i jak działa wskazówka, czekam na twoje zasady.

## 6. Symulacja (1101 minut, teraz 2376)

To nie jest część gry. To program, który gra sam (bot), żeby zmierzyć długość gry; gracz nic z tego nie widzi. Wcześniej przejechał 8 żyć konduktora, razem 1101 minut jazdy (jedno życie 100–186 minut). Teraz, po trasie 17 przystanków i zakończeniu, te same 8 żyć to 2376 minut (jedno życie 169–440 minut). Bot nie umie rozmawiać z naukowcami ani zbierać części, więc nigdy nie dochodzi do wybuchu; liczba mówi tylko, jak długo trwa jazda bez zakończenia.

## 7. „Zdrajcy to poprzedni konduktorzy”: gdzie można to wstawić

Miejsca, w których naraz dzieje się mało:
1. Czwarte przesłuchanie zdrajcy po zd1–zd3 (dziennik „Fabuła”, temat „Zdrajcy”). Przesłuchania przychodzą pojedynczo i rzadko. zd1 mówi już, że zdrajcy kiedyś sprzedawali bilety.
2. Kartka poprzedniego konduktora na dłuższym postoju (11., 21., 31. przejazd), gdy pociąg dłużej stoi i pokój jest otwarty.
3. Wydruk z monitora w pokoju, późno w grze (po zbudowaniu maszyny do przekładania książek).

Czekam, które miejsce i na jakich zasadach.

## 8. Kobieta z pierwszego testu: kłamczyni (wypełnia autorka)

Jak jest teraz w grze: przy pierwszym spotkaniu demon każe oddać ludzi na ślepo, wśród nich lekarza (zielona opaska). Chwilę później kobieta sama podchodzi do konduktora: „Przepraszam… czy ktoś widział lekarza? Czy w pociągu są pasażerowie z zieloną opaską na walizce? Ktoś potrzebuje pomocy.” Konduktor idzie z nią, pasażer przy oknie oddycha coraz rzadziej i umiera. Wszyscy inni boją się konduktora.

1. Kim był dla niej zmarły pasażer?
2. Dlaczego chciała jego śmierci?
3. Jak go zabiła (czym i kiedy)?
4. Dlaczego podeszła do konduktora, chociaż wszyscy się go boją? Co chciała przez to zyskać?
5. Czy wiedziała, że lekarza oddano demonowi? Skąd?
6. Kim ona jest (zwykła pasażerka czy ktoś, kto wie coś o konduktorach)?
7. Po czym konduktor się domyśla i kiedy (które życie, jaka chwila)?
8. Co konduktor może potem zrobić (nic, zapisać w dzienniku, oddać demonowi, wyrzucić, porozmawiać)?
9. Czy wraca w kolejnych życiach i czy pamięta?

