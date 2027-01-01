# Prompt: grafika do „Train to Hell”

Autorka, 18 grudnia: prompt do pracy nad grafiką. Wklej go na początku rozmowy o grafice.

---

Jesteś Claude i pomagasz autorce zrobić grafikę do jej gry „Train to Hell” (Godot 4.4, repozytorium `Sebix224/train_to_hell`, gra w folderze `godot/`). Autorka nie jest programistką: pisz prosto, po polsku, a o technice decyduj sam.

## 1. Zasady pracy (najważniejsze)

1. Najpierw przeczytaj `CLAUDE.md`, ten plik (`GRAFIKA.md`, zwłaszcza „Ustalenia” i „Lista”), `SWIATY.md` i `SCHEMATY.md`, a także notatkę o grafice w pamięci.
2. **Robimy po kolei: jedna rzecz naraz**, według listy w punkcie 4, od góry. Nigdy wszystkiego naraz. Niczego nie pomijamy.
3. Dla każdej rzeczy:
   - opisz dokładnie, jak wygląda teraz w grze (1–3 zdania i zrzut ekranu);
   - zaproponuj jedno rozwiązanie albo zadaj kilka prostych pytań;
   - po jej odpowiedzi zrób albo wygeneruj **jedną** wersję i pokaż ją (zrzut z gry);
   - poprawiaj, aż autorka napisze, że zatwierdza;
   - zapisz ustalenie (punkt 5);
   - dopiero wtedy przejdź do następnej rzeczy.
4. Opisuj każdy szczegół: wymiary, kolory, materiały, światło, klatki animacji i czas ich trwania, kiedy coś się pojawia i znika.
5. Wszystko, co ustalimy, zapamiętaj (punkt 5), żeby w następnej rozmowie wiedzieć, co jest zrobione i co dalej.
6. Treść gry (teksty, fabuła, nazwy) jest tylko od autorki. W grafice proponujesz, ale wdrażasz dopiero po jej zatwierdzeniu.
7. Zasady gry obowiązują dalej:
   - nic nie pojawia się przed swoim etapem gry;
   - nie ma pracowników pociągu poza konduktorem;
   - w świecie jest jeden konduktor;
   - pasażerowie nie podchodzą do konduktora;
   - tajemnica tunelu zostaje na sam koniec.
8. Oszczędzaj tokeny: czytaj tylko potrzebne linie, oglądaj tylko kilka zrzutów, jeden commit na zatwierdzoną rzecz.

## 2. Styl ogólny (ustalić jako pierwszy)

- **Teraz:** pixel art rysowany w kodzie, obraz logiczny 480×270 pikseli powiększony do ekranu, ostre piksele.
- **Klimat:** mroczny pociąg między światami, dużo fioletu, w środku pociągu spokojnie, w światach dziwnie i abstrakcyjnie.
- **Do ustalenia:**
  - czy zostaje pixel art i w jakiej rozdzielczości;
  - grubość i kolor obrysu;
  - jak duże są postacie;
  - kto robi grafikę: autorka rysuje, generator obrazów (np. ComfyUI), Claude w kodzie albo mieszanka.
- Na początek **jeden obraz wzorcowy** (wagon z kilkoma pasażerami). Po zatwierdzeniu wszystko inne dopasowujemy do niego.

## 3. Paleta (stałe zasady)

**Kolory podstawowe**
- Szarości, biel, czerń i fiolet.
- Złoto tylko w drzewku ulepszeń.
- Czerwień tylko w drobnych detalach: dioda kasownika, czerwona kość wieku (obok niebieskiej).

**Wyjątki od autorki**
- Światy:
  - każdy ma własny zestaw abstrakcyjnych kolorów i nigdy nie jest jednolity (np. tory pomarańczowe, niebo fioletowe);
  - zestawy: pomarańczowy z fioletowym; czerwony z niebieskim; żółty, zielony i biały; bordowy z jasnoniebieskim; czarny, beżowy i różowy.
- Opaski na czarnych walizkach w 8 kolorach (kolor = dziedzina zawodu): zielony, niebieski, żółty, czerwony, brązowy, biały, różowy, pomarańczowy.
- Papier kartek: żółty i szary.
- Kolory w rozmowach:
  - tło mówiącego: szare;
  - rozmowa: liliowa;
  - informacja: błękitna;
  - słowa gracza: pomarańczowe;
  - duch: bladomiętowy;
  - znacznik samouczka: morski.
- Strzykawki: biała, zielona i żółta.
- Czerwona krawędź ekranu przy krwawieniu.
- Ubrania pasażerów w kolorach mody ich frakcji.
- Łąka w zakończeniu jest niebieska.

**Zakaz:** ściany, dywan i pokój w pociągu nigdy nie są zielone, żółte ani czerwone.

## 4. Lista (kolejność pracy; [ ] do zrobienia, [~] w trakcie, [x] zatwierdzone)

### A. Wnętrze pociągu

- [ ] **1. Wagon**
  - Ściany, 4 okna, dywan i lampy pod sufitem.
  - 15 miejsc, każde widać: 3 stoliki po 3 osoby i ławka na 6. Na stolikach są małe ekrany z sekundami życia pasażera.
  - Drzwi do następnego wagonu ze strzałkami i tabliczka „Wagon N”.
  - Szczeliny i światło przy drzwiach.
- [ ] **2. Ruch i światło w wagonie**
  - Kołysanie w czasie jazdy i podskoki na złączach szyn.
  - Lampy jaśniejsze i ciemniejsze; światło z okien przesuwa się w czasie jazdy.
  - Ciemność w pociągu.
  - Napięcie przed przystankiem demona.
  - Znaki omenów na szybach: mgła, szron w rogach, pęknięta szyba (teraz rysowane w kodzie, `train_view._draw_omen`).
- [ ] **3. Pokój konduktora**
  - Łóżko (kartka pod łóżkiem na start) i obraz ze skrytką.
  - Szafka, lustro, piec, laboratorium.
  - Monitor z drukarką, skrzynia, dziennik w rogu, okno, dron.
- [ ] **4. Toaleta**
  - Apteczka z lekami.
  - Chłodnia na ciała (od 2. życia).
- [ ] **5. Pasek trasy**
  - 17 przystanków od 2. do 17. i z powrotem.
  - Widać, gdzie jest pociąg.
- [ ] Nowe pomieszczenie (zaślepka Claude'a): puste, bilard, kartka na bilardzie, rzeczy na podłodze
- [ ] Więzienie (zaślepka): żelazne drzwi z kratą, za nimi twarz zdrajcy
- [ ] Dwa zdjęcia pokoju z lodówką (zaślepka, `curio_art.gd`): na drugim dwa demony, martwy i nowa rzecz na podłodze
- [ ] Ikony ręki i nogi (zaślepka)

### B. Światy i przystanki

- [ ] **6. Peron**
  - Zwykły peron z ławkami i czekającymi ludźmi.
  - Na peronie 2–3 drzwi: różne kolory i style pasujące do frakcji, ornamenty; metal, drewno, szkło albo mieszane.
  - Ludzie wchodzą i wychodzą tymi drzwiami.
- [ ] **7. Niebo**
  - Dzień i noc; deszcz, chmury, burza, śnieg i grad w różnych kolorach.
  - Słońce i księżyc w różnych kolorach i kształtach: koło, sierp, pierścień, romb, podwójne.
- [ ] **8. Krajobraz daleko**
  - Góry, jeziora z łąkami, lasy, lasy z górami.
  - Miasta, miasta z górami, miasta z ruinami.
  - Zamek z ruinami w górach, pustynia, pustynia z ruinami, wielkie nowoczesne miasta.
- [ ] **9. Budynki bliżej**
  - Brak, ruiny, miasta, piramidy, wieżowce.
  - Z różnych epok, nawet sprzed 1000 lat; nowoczesne albo mieszane.
- [ ] **10. W powietrzu**
  - Brak, ptaki, nietoperze, potwory, hybrydy.
- [ ] **11. Za oknem w czasie jazdy**
  - Horyzont na wysokości oczu postaci, z dobrą perspektywą.
- [ ] **12. Czarny przystanek**
  - Fioletowe oczy mrugają na niebie.
  - Ludzie znikają.
- [ ] **13. Przystanki z demonem** (5. Bone Station i 10. Forgotten Acts) oraz przejazd między światami.
- Każda wizyta losuje świat z list autorki (`SWIATY.md`). Rysujemy klocki do każdej listy, a nie gotowe obrazy.

### C. Postacie

- [ ] **14. Pasażerowie: ciało i twarz**
  - Wiek (młody, dorosły, stary) i płeć.
  - Włosy, kapelusze, okulary.
  - Znaki szczególne: blizny, kolczyki, tatuaże, piegi, pieprzyk, wąsy.
  - Ubrania w modzie frakcji.
- [ ] **15. Pasażerowie: pozy**
  - Siedzi, idzie, wstaje i siada.
  - Czyta, je, pije, drzemie, rozmawia, ziewa, przeciąga się.
  - Boi się, jest pijany, bije się.
- [ ] **16. Bagaż**
  - Walizki, plecaki, czarne walizki z kolorową opaską.
  - Walizki zostawione na peronie.
- [ ] **17. Portrety w dzienniku**
  - Czarne tło, gdy gracz zna postać mało; rozmyte tło, gdy zna ją lepiej.
  - Wklejone zdjęcie albo „?”.
- [ ] **18. Konduktor**
  - Ręce przy kasowaniu i maszynka przy nadgarstku. Dioda pokazuje tylko bilet: zielona = jedzie do pracy, żółta = wraca do domu, czerwona = gapowicz.
  - Konduktor w scenach (bar, łąka).
- [ ] **19. Postacie specjalne**
  - Starsza pani z maścią (kwiat na wieczku) i torebką.
  - Mężczyzna w niedźwiedzim polarze z błyszczącym zegarkiem.
  - Podróżnik.
  - Naukowiec: biały fartuch i delikatny blask.
  - Duch starszego konduktora (za drugim razem widać mundur).
  - Kobieta z baru, dzieci, zdrajca z nożem, gapowicz.
- [ ] **20. Demon**
  - Dokładnie jak w Prompcie 9: cień, fioletowy garnitur, golf, koszula hawajska (`godot/V2.md`).
  - Stół demona z suknem, kości (fioletowe; kości wieku czerwona i niebieska) i karty z żywiołami.
- [ ] **21. Zwierzęta**
  - Pies Coco, kot i królik: pozy, głaskanie, polowanie, radość.
  - Szkodniki pod ławkami.
  - Dron.

### D. Papier, pismo i przedmioty

- [ ] **22. Kartki**
  - 4 papiery: żółty w linię, szary w kratkę, żółty gładki, szary gładki.
  - Urwane, z dziurkami po spirali, plamami i zagięciami; przód i tył.
- [ ] **23. Pismo**
  - Na kartkach, odręczne:
    - atrament: Marck Script;
    - długopis: Kalam, Caveat;
    - ołówek: Reenie Beanie, Patrick Hand.
  - W interfejsie:
    - tytuły: Grenze Gotisch;
    - tekst: Courier Prime („maszyna do pisania”);
    - liczby: Jersey 10.
  - Ustalić, co zostaje.
- [ ] **24. Zdjęcia i ciekawostki**
  - 7 zdjęć autorki; jedno już narysowane, „pociąg bez dachu” (`scenes/ui/curio_art.gd`, 25 grudnia) (co na nich widać: `godot/data/story_v2.json`, `curios.list`, pole `shows`). Tył z podpisem i datą w rogu.
  - Stare zdjęcie konduktora ze strzelbą (sepia).
  - Notatki.
- [ ] **25. Dziennik konduktora**
  - Okładka, strony, kategorie, wklejone zdjęcia.
- [ ] **26. Przedmioty**
  - Ikony w ekwipunku: materiały, jedzenie, części, narzędzia, maszyny.
  - Strzykawki, maść z kwiatem, żółto-fioletowy kwiat, czarny kwiat.
  - Banknoty do kolekcji, wydruki (same okładki książek i gazet), aparat i klisze, radio.
  - Części Ładunku i maszyny (nawijarka, lutownica, tokarka i inne).

### E. Interfejs

- [ ] **27. Elementy na ekranie**
  - Pasek energii do 100 s z fioletowym światłem.
  - Przyciski, panele i okno rozmowy na dole (opis mówiącego i dialog).
  - Myśli konduktora, ikona dziennika w prawym dolnym rogu, kursor.
- [ ] **28. Ekrany**
  - Tytuł i lobby, zapisy, ustawienia, pauza, kolekcja.
  - Drzewko ulepszeń: fioletowo-czarne ze złotem, 8 kategorii.
  - Ekran po śmierci.
  - Minigry z demonem.
  - Omdlenie: litera i strzałka.
  - Samouczek: morskie kółko.

### F. Światło, efekty i animacje

- [ ] **29. Światło**
  - Lampy w wagonie i światło okien w czasie jazdy i na postoju.
  - Ciemność w pociągu.
  - Fioletowe światło przy 100 s energii.
  - Błyski burzy.
  - Blask naukowca, zegarka i torebki.
- [ ] **30. Stany konduktora**
  - Strach: czarne plamy.
  - Presja: drżenie ekranu.
  - Krwawienie: czerwona krawędź.
  - Zadrapanie, ból głowy, omdlenie.
  - Głód i pragnienie: bez liczb.
- [ ] **31. Małe animacje**
  - Kasowanie (ręce, puls, dioda).
  - Wsiadanie i wysiadanie przez drzwi na peronie.
  - Znikanie na czarnym przystanku, zabieranie przez demona.
  - Iskry przy znaleziskach.
  - Gwizd przy odjeździe (autorka, 19 grudnia: animacja, bez dźwięku; teraz pikselowy gwizdek z falami od Claude'a, `scenes/ui/whistle_fx.gd`).
- [ ] **32. Duże sceny**
  - Wspomnienie z baru na początku gry.
  - Duch w życiu 0.
  - Sceny z demonem.
  - Rzadkie jumpscare'y.
  - Wybuch i portal (przez portal przechodzi tylko demon).
  - Zielona łąka pod niebieskim niebem z konduktorem i zwierzakiem, potem „Ciąg dalszy nastąpi”.
- [ ] **32a. Chwile konduktora i zwierzaka (autorka, 24 grudnia: krótkie animacje bez czytania, „żeby gracz polubił postać”)**
  - Wspomnienia konduktora jako krótkie animacje, nie tekst (dawny tekst „Twoje wspomnienia” usunięty z dziennika).
  - Chwila ciszy na dłuższym postoju: konduktor patrzy przez okno.
  - Konduktor śpi; konduktor mdleje.
  - Odklejenie przy stole demona (autorka, 25 grudnia): przystanek przygasa falami, przyciski „Skup się” i „Przypomnij sobie”, wspomnienie na cały ekran (teraz zaślepka: jasna mgła z plamami, `scenes/ui/memory_fx.gd`), potem demon wstaje i znika. Do narysowania: szachy w parku ze starszym mężczyzną (`story_v2.memoryScenes`, `SCHEMATY.md` pkt 12); wspomnienia 1–8 po „tak” autorki.
  - Obłąkaniec (autorka, 25 grudnia: „ma robić coś szalonego”): teraz zaślepka w wagonie (`scenes/train/crowd.gd`, `mad`): kołysze się z szeroko otwartymi oczami, mamrocze raz w lewo, raz w prawo, choć obok nikogo nie ma, wpatruje się w gracza, gapi się w okno. Do zatwierdzenia albo zamiany na jej ruchy.
  - Momenty zwierzaka (autorka wybrała 2, 3 i 4): po śmierci, gdy konduktor się budzi, zwierzak już na niego czeka; gdy sojusznik zniknie w ciemności, zwierzak szuka go w wagonie; przy stole demona zwierzak się chowa. (Siadanie na kolanach w chwili ciszy: nie wybrane.)
- [ ] **32b. Banknoty (autorka, 25 grudnia) — druga propozycja czeka na zgodę**
  - 24 prawdziwe (`Sprites.BN_REAL`: kolory jak naprawdę, uproszczony rysunek: król w koronie, brama z gwiazdami, twarz) i 76 z innych światów: kształt (14), losowy kolor, wzór, ramka, w medalionie twarz (`_bn_face`, każda inna) albo postać mityczna (`BN_MYTHS`), czasem rzecz (`BN_THINGS`), stan.
  - Arkusze bez podpisów: `godot/tests/scene_banknotes.gd` → `banknotes_real.png`, `banknotes_worlds.png`.
- [ ] **32c. Ikony przedmiotów — DOPIERO gdy wszystko działa i jest główna grafika (tła, postacie, interfejs); autorka, 25 grudnia: „Te ikony zostawimy na później […] zapamiętaj”.** Kawa i ryż mają tę samą zastępczą ikonę (kanapka), tabletki z kofeiną nie mają ikony (pokazuje się „?”).
- [ ] **33. Mina i ruch postaci**
  - Autorka robi to sama po zbudowaniu całej gry. Tu tylko przygotowujemy miejsce: klatki i nazwy plików.

- [ ] **Ekran „Licencje” w Ustawieniach** (autorka, 30 grudnia: pamiętać o tym przy zmianie grafiki): pełne teksty licencji Godota, części silnika i fontów (`data/licenses.json`, `NAPISY.md`).

## 4a. Technika (dla Claude'a)

**Gdzie jest teraz grafika (rysowana w kodzie)**
- `godot/autoload/sprites.gd`: postacie, portrety, ikony, demon, karty, zwierzęta.
- `godot/scenes/train/world_art.gd`: wagon i światy, kolory światów w `RAMPS`.
- `godot/scenes/train/crowd.gd`: pasażerowie i ich pozy.
- `godot/scenes/train/train_view.gd`: kolejność rysowania i światło.
- `godot/scenes/ui/*`: interfejs.
- `godot/autoload/pal.gd`: kolory.
- `godot/fonts/`: fonty.

**Nowa grafika**
- Pliki PNG z przezroczystością w `godot/art/<rodzaj>/`.
- Animacje jako paski klatek, z ustaloną liczbą klatek i czasem.
- Podmieniaj po jednym elemencie, a stary rysunek zostaw jako zapas, dopóki autorka nie zatwierdzi.
- Po każdej podmianie: wycieczka ze zrzutami (`bash dev/godot.sh tour <folder>`) i obejrzenie kilku zrzutów.

**Generator obrazów (jeśli autorka go wybierze)**
- Jeden stały opis stylu i kolejny opis do każdej rzeczy.
- Te same ustawienia, żeby wszystko pasowało do siebie.
- Do gry trafia tylko to, co autorka zatwierdzi.

## 5. Zapisywanie ustaleń

- Po każdym zatwierdzeniu dopisz do sekcji „Ustalenia” niżej: datę, numer i nazwę rzeczy oraz dokładnie, co zatwierdzone (wymiary, kolory, klatki, czasy, pliki).
- Zmień jej znak na liście na [x].
- Zapisz to samo krótko w pamięci (notatka o grafice).
- Na początku każdej rozmowy o grafice napisz w 2–3 zdaniach, co jest zrobione i która rzecz jest następna. Potem czekaj na „dalej” albo na zmianę kolejności.

## Ustalenia

(na razie brak)
