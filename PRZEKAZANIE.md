# Train to Hell — przekazanie projektu

Stan na 7 grudnia 2026, wersja 0.2.3 (na `main` dużo więcej, bez nowego wydania).

## W skrócie

**Train to Hell** to polski, mroczny kliker z elementami roguelite, zrobiony w Godocie 4.4. Grasz konduktorem w pociągu, którego nikt nie prowadzi, jadącym przez tunel czasoprzestrzenny. Kasujesz bilety (sekundy życia pasażerów), pilnujesz porządku i co pięć przystanków stajesz przed demonem losu, który bierze daninę.

Wersja 0.2.3 zawiera całą przebudowę 0.2 i pierwsze pięć części specyfikacji autora (Prompty 1–5). Na `main` są już Prompty 6–7 (bez nowego wydania). Grafika i dźwięk są generowane w kodzie, bez zewnętrznych plików poza fontami.

| Co | Link |
| --- | --- |
| Gra w przeglądarce (zawsze najnowsza) | https://sebix224.github.io/train_to_hell/ |
| Wydania do pobrania | https://github.com/Sebix224/train_to_hell/releases |
| Kod | https://github.com/Sebix224/train_to_hell |
| Błędy | https://github.com/Sebix224/train_to_hell/issues |

## Jak zacząć pracę

1. Zainstaluj Godot 4.4 stable (wersja standard, nie .NET) i jego wersję konsolową do testów.
2. Poproś właściciela repozytorium o zaproszenie: GitHub → Settings → Collaborators → Add people.
3. `git clone https://github.com/Sebix224/train_to_hell.git` albo GitHub Desktop.
4. W Godocie **Importuj** → `godot/project.godot`, potem **F5**.
5. Zapisy: `%APPDATA%\Godot\app_userdata\Train to Hell\` (`slot_1.json`…`slot_4.json`, `settings.cfg`, `profile.cfg`).

## Świat i fabuła

- Świat to wnętrze tunelu czasoprzestrzennego trzymanego ujemną energią. Cel gry: zbudować Ładunek egzotyczny i wywołać wybuch, który zamienia energię w dodatnią; tunel się zapada, a energia spływa do jąder planet, Słońca i wszechświata. „Ta sama energia, która niszczy tunel, chroni wszystko w jego wnętrzu.”
- Pociągu nikt nie prowadzi; o maszyniście mówi tylko obłąkaniec.
- Nie ma dat. Słońce i księżyc pojawiają się bez rytmu. Dzień = cykl od 2. przystanku do przedostatniego i z powrotem; ludzie jadą do pracy i wracają do domu, starzeją się nieprzewidywalnie.
- Światów jest nieskończenie wiele, pętle się powielają; gra tego nie tłumaczy.
- Trasa (Prompt 32 i odpowiedź po nim): stałe przystanki 2–17, pociąg jeździ od 2. do 17. i z powrotem w kółko. 2. Bezimienna (czarny), 3. Szklane Ogrody, 4. Odwrotna (czarny), 5. Stacja Kości (demon), 10. Zapomniane Akty (demon), pozostałe „P6”, „P7”… bez nazw. Pierwsza gra startuje na 4. (po wspomnieniu z baru), jedzie 3., 2. i zawraca; po śmierci start na 2. Światy wokół przystanków losowe przy każdej wizycie. W świecie jest tylko jeden konduktor.
- Konduktor: 32 lata, pamięta życie jako pasażer; rozbita rodzina, matka zmarła, gdy miał 19 lat; kasjer zwolniony przez nieporozumienie, potem barman („barmańskie oko” przy gapowiczach). Julia: dzień przed pociągiem on zagadał pierwszy. Demon znał go wcześniej. Omdlenie przy przenoszeniu jest tajemnicą.
- Kartki poprzedniego konduktora: pierwsza w pokoju, druga na 3. przystanku (pies Coco, babcia, zegar to jego). Kolejne kartki konduktorów leżą wszędzie.
- Naukowiec przy 75% drzewka (najbliższy przystanek poza demonem): „Tylko w tobie jest nadzieja.”, gasną światła, znika; potem karteczka z instrukcją wybuchu, z tyłu „Szukaj więcej notek.” Skrawek gracz daje sojusznikowi naukowcowi; naukowcy po kolei mówią, co zebrać, i składają Ładunek (`v2_rules.ending`).
- Demon losu (Prompt 9 i 15): czarny cień w ciemnofioletowym garniturze, głównie się śmieje, mówi tylko kwestie autorki w scenach 1–8 (bez wyborów odpowiedzi), do gracza mówi „G117”, od sceny 3 każe mówić do siebie „Unmei”. Ma 1000 życia i nie umiera nigdy. Sens gry tłumaczą kartki poprzednich konduktorów i historie zdrajców, nie demon. Finał to gra o Ładunek; przy ucieczce z pociągu demon odchodzi przez portal.

## Rozgrywka: co już działa

| System | Jak działa |
| --- | --- |
| Kasowanie biletów | Bilet = sekunda życia. 3 s (ulepszenia skracają, kilka naraz), +1 s energii, szacunek, punkty trasy. Energia to pasek do 100 s (autorka): przy 100 s fioletowe światło na pasku, demon zabiera te 100 s i pasek liczy od 0 (`v2_rules.energyFull`, zdarzenie `energy_full`). |
| Klikanie | Tylko to, co się pojawia (znaleziska, zwierzęta, bilety, dzieci, ptaki, kartki, „!”). Pusty wagon nic nie daje. Bez nagród offline. |
| Wagony, pokój, toaleta | Q/E między wagonami. Pokój tylko na dłuższym postoju (11, 21, 31…) i na starcie (K). Toaleta: lustro, apteczka. |
| Wytrzymałość i omdlenia | Klikanie męczy; omdlenie zaczyna się objawem (ból głowy); ratunek: przycisk, litera albo strzałka; lek: liść, potem krople z kwiatu; przegapione zabiera część sekund; pobudka w wagonie. |
| Choroby i leki | Oparzenia, bezsenność, gorączka, mdłości: test co 2–3 cykle od 3.; wolniejsze kasowanie i częstsze omdlenia; sposób leczenia od pasażerów; laboratorium z lekarzem albo biochemikiem, handlarz. Starsza pani na 2. przystanku daje maść z żółto-fioletowym kwiatem; potem kwiat rośnie na peronach. |
| Okno | Klik w szybę albo W. Ptaki, liście, kartki, ryzyko ataku. |
| Pasażerowie | Gapowicze (bezdomni), pijący, kłótnie, dzieci, zdrajcy, szacunek. „!” → rozmowa na dole ekranu; zakładka Pomoc. |
| Zdjęcie | Wkleja się do wpisu w dzienniku (Albumu nie ma od odpowiedzi autorki). |
| Zwierzak | Znaleziony na 2. przystanku (pies, kot albo królik), imię na 3. przystanku po skasowaniu biletów (własne, propozycje, kostka). Umiejętności po pierwszym ulepszeniu: podstawy i własna gałąź na 4 poziomy (pies czujność, kot polowanie, królik zbieranie), cudza do 2. poziomu za podwójny koszt. |
| Demon | Piąty przystanek: demon przy stole, puste krzesło, portal z krajobrazem frakcji. Fazy według kupionych poziomów: 1 fioletowe kości i ludzie, 2 (od 8) gra kośćmi o pasażerów albo kończynę, 3 (od 15) karty i życie demona; kartą staje się ten, kogo gracz wybierze z oddanych. |
| Pech | Mniej łupu i krytyków; zabicie ptaka przy mięsie psuje kolejne rzuty. |
| Drzewko | 8 gałęzi za Echa (śmierć, energia, demon: 5 za pierwszą wizytę w pętli, potem 2). |
| Autokliker, turbo | Autokliker po 5. demonie, tylko dzieci i bilety; ulepszenie otwiera okno. Turbo T od 2. pętli albo stacji 30. |
| Maszyny | Dron, handlarz, piec, laboratorium, maszyna zamiast zwierzęcia (słabsza wersja jednej umiejętności, 3 części). |
| Dziennik, kolekcja | Dziennik od stacji 6; banknoty tylko kolekcjonerskie, z nieskończenie wielu światów. |
| Finał | Ładunek z części: przy 75% drzewka kartka o maszynie, skrawek dla sojusznika naukowca, 8 kroków zbierania (cewki, kondensator, soczewki, rezonator, stabilizator, osłona z ołowiu, rdzeń, detonator, wielokrążek); maszyny pomocnicze: nawijarka, szlifierka do szkła, tokarka, wielokrążek, lutownica, miernik; coraz więcej ataków; „Odpal Ładunek” przy stole demona. |

## Menu, interfejs i sterowanie

Intro bez słów → pobudka w pokoju → lobby (Graj, Zapisy ×4, Kolekcja, Ustawienia z klawiszami, Wyjdź). Nowa gra: głos „Wake up, wake up, time to surrender to fate.”, klikanie ze śmiechem, opis, pokój, wybór zwierzaka, pierwsza kartka. Pauza Esc, autozapis i Ctrl+S, kursor-kasownik.

Klawisze: LPM (to, co się pojawia, okno), Spacja (skasuj bilet), Q/E (wagony), K (pokój), O (toaleta), P (dziennik), I (ekwipunek), U (opis budowy maszyn w dzienniku), W (okno), D (odjazd), T (turbo), M, F11, Ctrl+S, Esc. Bez zakładek 1–9 (Prompt 27).

## Grafika i dźwięk

Grafika proceduralna (`autoload/sprites.gd`, `scenes/train/*`), dźwięk z syntezatora (`autoload/audio.gd`). Paleta: szarości, biel, czerń, fiolet; złoto tylko w drzewku, czerwień tylko w drobiazgach (pomidor, pasek). Wyjątki od autorki: kolory światów (`world_art.RAMPS`), opaski czarnych walizek, żółty i szary papier kartek z atramentem, długopisem i ołówkiem, kolory mówiących i gracza (`Pal`), zielony lek w strzykawce, czerwona krawędź przy krwawieniu. Fonty OFL: Grenze Gotisch, Courier Prime, Jersey 10, a na kartkach odręczne Marck Script, Kalam, Caveat, Reenie Beanie i Patrick Hand. Nagranie `godot/audio/demon_wake.ogg` zastąpi syntetyczny głos.

## Specyfikacja autora: Prompty 1–32

| Prompt | Temat | W grze |
| --- | --- | --- |
| 1 | Świat, cel, styl | Tunel i wybuch, naukowiec na 22. przystanku, karteczka; wybuch ukryty do niej. |
| 2 | Wstęp, lobby, menu | Pobudka po intro, banknoty kolekcjonerskie, kolekcja przystanków. |
| 3 | Początek gry i gracz | Nowy głos, start na 3. przystanku, kartki poprzedniego konduktora, własny zwierzak. |
| 4 | Pokój gracza | Dłuższy postój co 10, pokój 3×3, zwierzak na łóżku, kartki wszędzie. |
| 5 | Czas, bilety, klikanie | Bilety jako energia, klik tylko w to, co się pojawia, „!” i Pomoc, pech za ptaka, autokliker po 5. demonie. |
| 6 | Omdlenia, choroby, leki | Objaw przed omdleniem, przycisk/litera/strzałka, liść → krople z kwiatu (lekarz albo biochemik, fiolka), utrata sekund, starsza pani z maścią na 2. przystanku, kwiat na peronach, test choroby co kilka cykli. |
| 7 | Pasażerowie | 40 na start, limit 200, numery zamiast imion, 9 stylów ubrań (gotyk, barok, punk, lata 50./70./90., dziwna przyszłość, dziwne), dziennik „Pasażerowie” zamiast listy, notes (kłamca, zdrajca, przydatny) i wyrzucanie, danina tylko z wyboru gracza z filtrami i gwiazdką, kłamcy potrzeb według fachu i pochodzenia, maks. 6 zdrajców, dioda kasownika, gapowicze i układ z demonem, mężczyzna w niedźwiedzim polarze na 17. przystanku (zegarek, handel), mięso ×10; dioda bez losowania (dojazdy tam i z powrotem). |
| 9 + 15 | Demon i sceny z demonem | Cień bez rogów w fioletowym garniturze (golf, hawajski), kwestie tylko ze scen autorki, dolny pasek z imieniem mówiącego, życie 1000 (od gry w karty; leczy się sekundami i ludźmi, zjada jednego z oddanych, przy zerze wraca), bez nagrody, sceny 1–8 z odstępami i progami drzewka, „Unmei” od sceny 3, autokliker po scenie 5, komentarze w tle (scena 6), wspomnienia (scena 8), „Opisy demona” i „Zapisz w notatniku” w dzienniku, tematy o świecie w kartkach konduktorów, finał z portalem. |
| 10 | Przystanki | Ludzie na peronie idą do miasta i od miasta, dron widzi rzeczy i kwiat na najbliższym peronie (plan łupu przystanku), fragmenty o przystankach przychodzą losowo i mają dziury „[…]”, 7 linii na świat (zagrożenie w drodze, co tam leży i rośnie), czarne przystanki 2. i 4. w cyklu. Bez: zwierzak na peronie, maszyna za brakującego zwierzaka jako osobne maszyny, frakcje, zwyczaje, historia i praca przystanku, sklejanie przez gracza (luki). |
| 11 | Zwierzątko: wybór i imię | Brak zwierzęcia na starcie; na 2. przystanku wołanie i wybór (pies, kot, królik), pociąg czeka; imię na 3. przystanku po skasowaniu biletów: własne, 18 propozycji autorki albo kostka „losuj”; bez domyślnego imienia; umiejętności z opisem dopiero po ulepszeniu czegoś innego. |
| 12 | Drzewko umiejętności zwierzaka | Wspólne podstawy (zbieranie, zabijanie zwierząt, czujność; ulepszone dają więcej), własna gałąź na 4 poziomy: pies (stres, strach przed kłamstwem, kłamca, zdrajca i ostrzeżenie), kot (szczury i ptaki, większa zwierzyna, lepsze mięso i cena, polowanie na przystankach), królik (podłoga, walizka na przystanku, ukryte liście, części); cudza gałąź do 2. poziomu ×2; maszyna zamiast zwierzęcia (słabsza wersja, części). |
| 13 | Przystanki i fazy gry | Piąty przystanek jako tło stołu demona (Stacja Kości, demon siedzi przy stole, puste krzesło, fioletowo-czarny portal po lewej z krajobrazem losowej frakcji przy każdej wizycie), rozmowy na tle przystanku z paskiem na dole; fazy według przystanków (poprawka autorki): 1 (5. przystanek) dwie fioletowe kości i tylu pasażerów, ile oczek, demon zjada jednego z oddanych; 2 (od 10.) gra kośćmi, potem powoli kolejne minigry; 3 (ok. 20., dopiero gdy gracz ma dziennik) karty, życie demona, obrażenia i leczenie. |
| 14 | Gra w karty (faza 3) | Kartą staje się tylko wybrany przez gracza z oddanych (widać fach, wiek i miejsce z opisem), demon zjada jednego z pozostałych; karty z frakcji miejsca, kliker kart: k6 obrażenia × punkty z 4 stacji, k9 los, małe kości wieku czerwona (minus) i niebieska (plus), kolejność według tego, która poleciała dalej. |
| 16 | Dziennik | Leży na podłodze wagonu na 6. przystanku, po pierwszej grze z demonem; otwiera go klik w prawym dolnym rogu albo P. Na starcie tylko pierwsza strona (historia pierwszego konduktora), reszta wyrwana; strony doszywa się z kartek. Kategorie pojawiają się, gdy coś w nich jest: Fabuła, Pasażerowie (po kartce „kn_pax”), Opisy demona, Frakcje (miejsca z rozmów, zdrajcy, kłamcy), Maszyny (co z czego i gdzie), Przystanki. Skróty P, I, U; powiadomienie „Dziennik: nowy wpis (kategoria)” bez spoilerów. |
| 17 | Kartki poprzednich konduktorów | Pierwsza strona i 6 kartek autorki słowo w słowo (bez dat, podpisów i opisu autorów), znajdowane w pokoju, wagonie, na przystanku i za oknem; nie opisują gracza. |
| 25 | Kwestie demona | Kwestie scen słowo w słowo, do gracza „G117”, scena 3: „Możesz mówić do mnie Unmei.”; rozmowy fabularne (sceny 3–7) dopiero od 25. przystanku, narracja skrócona. |
| 23 | Zasada pracy | Po każdym prompcie sprawdzenie całości (spójność, etapy, tempo, ilość informacji, sens, demon z Promptu 9) i krótka odpowiedź: „Sprzeczności”, „Luki”, „Zmiany zrobione bez twojej zgody”. |
| 18 | Ekwipunek i tworzenie | Ekwipunek po 3. przystanku albo 60 kliknięciach (I); materiały, jedzenie i części leżą w „Zapasach” bez miejsc (`expansion_rules.materials`); przepisy w ekwipunku widać, gdy masz choć jeden składnik; nić, tkanina, klej, miazga, tusz, smar z łączenia, kartki z miazgi z prasą, notes = 6 kartek + nić, książka = 8 notesów + okładka + klej + nić; bandaż, igła i odkażacz najpierw tylko znajdowane, po „Sile leku” do zrobienia; maść i wyciąg w laboratorium z destylatorem (lekarz albo chemik), tabletki na ból głowy i na skutki zmian cykli (przepis z wymiany); ręka zastępcza, silnik pociągu i Ładunek z części autorki; handel papierem z pasażerami, rzadka prośba o przełożenie e-booka (maszyna do przekładania książek) z dużą nagrodą (rzadki przedmiot, część wybuchu, przepis, specjalista na stałe, informacje o przystanku). |
| 19 | Maszyny | Maszyny odkrywane po jednej na przystanek od sojuszników z fachem (wcześniej: pasażerów w Albumie; kucharz: maszyna do soli, lekarz/chemik: destylator, spawacz/kowal: piec, prośba o e-book: maszyna do przekładania książek), komunikat „Brawo, odkryłeś …” na banerze „Osiągnięcie”; budowa w Warsztacie z części, dziennik „Maszyny” z częściami i skąd je wziąć; metal przetapia sojusznik spawacz albo kowal, własny piec daje 3× więcej (`v2_rules.machineList`, `machines`, `machineBuiltMul`). Gdy brakuje ludzi: istniejące ubytki, fiolki stazy i budowy. |
| 20 + 24 | Punkty, śmierć, ekran ulepszeń | Punkty liczone w tle (`Cond.run_points`): 1 za przejechany przystanek, +50% gdy bieg dojdzie do rekordu z początku biegu, 1 za scenę z demonem, 0,5 za nową kartkę albo fragment, 1 od wdzięcznego gapowicza (8%); bez punktów za wizyty, energię i tunel. Po przegranej sam wyskakuje fioletowo-czarny prostokąt ze złotymi napisami i drzewkiem: „Wróć do lobby” w lewym dolnym rogu, „Graj dalej” w prawym; 8 kategorii jako strony u góry; ulepszenia 5–10 poziomów (poza włącz/wyłącz oraz v_kids i v_clicks, gdzie kolejne poziomy nic by nie dały); w grze słowo „punkty” zamiast „Echa”. Fazy gry dalej według przystanków (sprzeczność z P20 zgłoszona). |
| 8 | Podróżnik i zdrajcy | Pierwszy demon w nowym zapisie jako test na ślepo (lekarz z walizką, śmiech demona, śmierć w wagonie), podróżnik (plecak, zamówienia za towar albo na kredyt, wyprawy, kara: liczba na dwie kości albo zabrana rzecz), zdrajcy (pierwszy sam, kolejni z zaniedbań, maks. 6; kradzież sekund, sabotaż kasownika lub okna, zabicie zwierzaka). |
| 21 | Lista ulepszeń | Porównana z drzewkiem z Promptu 20: wszystkie punkty już są (kasowanie, sprzęt, klasy, wagony, pociąg i T, ekwipunek, przystanek, kości i karty, narzędzia i kończyny, maszyny, omdlenia, autokliker za 5 pkt, mięso, podróżnik, zwierzak, propozycje dodatkowe); zdrajcy dostali „szybciej ich widać” (`v_traitors` zwiększa szansę na poszlakę). |
| 22 | Znajdowanie rzeczy, mini samouczek | Bez opisów otoczenia i przedmiotów (podpowiedzi przy przedmiotach pokazują tylko nazwę), bez okienek z narracją i bez okienka „Pokój w pociągu”; kartki i karteczka naukowca bez tytułu, podpisu i okienka „w kieszeni”. Na starcie kartka 1 leży pod łóżkiem w świecącym jasnomorskim kółku (`Pal.MORSKI`), na dole ekranu napis „Szukaj wskazówek, a wszystko stanie się jaśniejsze” (`story_v2.tutorial`) z czarną obwódką; klik pokazuje samą notatkę i napis znika. |
| Odp. 21–22 | Odpowiedzi autorki | Walizki na przystankach (`v2_rules.suitcase`): zostawione przez pasażerów, którzy zapomnieli bagażu, umarli albo zniknęli (szansa rośnie z ubytkiem pasażerów); 3 poziomy rzeczy odblokowane najdalszym przystankiem (10, 20) albo kolejnym podejściem; leki z etykietą w walizkach; od 2. poziomu część rzeczy u podróżnika. Igły do szycia (narzędzie przy notesie, książce, tkaninie i doszywaniu stron), bandaże, sól i pieprz do ciepłego dania. Tabletki na głowę leczą „ból głowy i słabość” (strefy czasowe) i mdłości. Maść z wyciągu z kwiatu goi rany, maść z czarnego kwiatu (kwiat z czarnych przystanków) zatrzymuje krwotok po zabranej ręce lub nodze. Mechaniczne serce wyłączone (`demon.takeHeart`). Skrytka za obrazem (`v2_rules.storage`: 3 rodzaje po 10 sztuk) przetrwa śmierć; skrzynia w pokoju na nadmiar, rzeczy leżące 3+ przystanki może podebrać zdrajca albo gapowicz, kłódka `x_lock` od 50. przystanku. Odjazd nie zabiera leżącej rzeczy, a raniony szkodnik ginie po przyjeździe. Karty: żywioły w kole (`v2_rules.elements`), demon staje po stronie jednego żywiołu na wizytę, łączenia z sensem fizycznym. Frakcje: nazwy jak żywioły, w dzienniku moda frakcji (`story_v2.factionFashion`) zamiast miejsc. Rozmowa sama nie wpisuje do dziennika, robi to przycisk „Dodaj do notatnika” (Prompt 29). |
| Odp. 23–25 | Odpowiedzi autorki | Igła do wstrzykiwania do żyły się zużywa, igła do szycia może zniknąć losowo przy użyciu (`v2_rules.needleLoss`, 6%). Skrytka za obrazem pojawia się po pierwszej śmierci. Maszyny odkrywane w kolejności: piec, foremki, destylator, sól, prasa do papieru, drukarka (`v2_rules.machineList`). |
| 26 | Teksty | Krótkie zdania, każde w osobnej linii (`scenes/ui/text_fmt.gd`, wszędzie, gdzie tekst się zawija); tekst w nawiasie mniejszą czcionką; notatki jak urwane kartki z notesu, każda trochę inna (`scenes/ui/torn_note.gd`); rodzaje tekstu różnią się wyglądem (kartka: tusz na papierze, rozmowa: dolny prostokąt, dziennik: arkusz). |
| 27 | Ekran | Bez logu pod grą i bez paska zakładek; dolny prostokąt tylko w czasie rozmowy; skróty P, I, U, K, T zostają; dziennik ikoną w prawym dolnym rogu; kategorie dziennika: Fabuła, Pasażerowie, Opisy demona, Frakcje, Maszyny, Przystanki. Ekwipunek i Warsztat w arkuszu na środku ekranu. |
| 28 | Kasowanie i rozmowy | Przed odjazdem pociąg jest zamknięty, dopóki wsiadający nie mają skasowanych biletów (bez przycisku Odjazd); osobna grafika kasowania (ręce); czerwona dioda zaczyna rozmowę; pasażerowie czasem mówią sami w tle (`v2_rules.pax.talkEvery`), gra się nie zatrzymuje; w dolnym prostokącie opis mówiącego („pani z dziwną czapką”) i pod nim krótki dialog. |
| 29 | Notatnik i aparat | Przycisk „Zapisz w notatniku” przy rozmowach, gracz sam decyduje, co zapisać; aparat leży w walizce pasażera (pierwsza walizka po podniesieniu dziennika); bez aparatu nie ma zdjęć (zdjęcie wkleja się do wpisu w dzienniku). |
| Odp. 26–29 | Odpowiedzi autorki | Kartki: 4 papiery (żółty w linię, szary w kratkę, żółty i szary gładki), urwane, stare i zniszczone, pismo atramentem, długopisem albo ołówkiem (fonty odręczne). Wagony: 24 miejsca siedzące (`v2_rules.seats`), strzałki między wagonami, scena na cały ekran. Opisy mówiących z wielkiej litery. Strzykawki: biała (strach i stres, czarne plamy, bez zastrzyku omdlenie), zielona (krwawienie, maść tylko częściowo i na chwilę), na presję (drżenie ekranu; koloru autorka nie podała); nóż zdrajcy rani i wywołuje krwawienie (`traitors.attack.knife`); `v2_rules.playerState`. Portret na rozmytym tle, gdy gracz widział i słyszał postać więcej niż raz, inaczej czarne tło. Dziennik „Informacje” (temat, „?”, jedno zdanie gracza) po pierwszym omdleniu, strachu, chorobie; przed omdleniem „Boli mnie głowa.”, po przebudzeniu komentarz autorki, omdlenie omija przystanek. Bez narracji po wyrzuceniu pasażera. Pasażer wysiadający przed końcem książki prosi o wydruk za uczciwą cenę (`pax.trade.ebookPrice`). Rozmowy w tle częściej i krótko (`pax.talkEvery` 25–50 s, jedno zdanie), 15% szans na odpowiedź drugiego pasażera (`talkPair`). |
| 30 | Walizki i plecaki | Każdy pasażer ma bagaż (`v2_rules.luggage`): walizki o różnym wyglądzie, czasem duży plecak (20%), czarna prostokątna walizka na sprzęt tylko u ludzi ze sprzętem do pracy, z opaską w kolorze zawodu (zielony lekarz i mundurowi, niebieski inżynier i naukowiec, żółty kucharz, czerwony spawacz i kowal, brązowy ludzie jak podróżnik); znaczenie kolorów gracz poznaje dopiero po historii z umierającym (wpis „Czarne walizki” w „Informacjach”). |
| 31 | Spójność i kolory | Odpowiednia ilość informacji, nic z etapu przed tym etapem (licznik PT dopiero od kart, strzykawki w apteczce dopiero po znalezieniu); światy w osobnych, abstrakcyjnych kolorach (`world_art.RAMPS`, wyjątek od palety); kolory mówiących (`Pal.MOWI_TLO` pasażer w tle, `Pal.MOWI_ROZMOWA` liliowy rozmówca, `Pal.INFO_ROZMOWA` informacje o rozmowie, `Pal.GRACZ` tylko słowa gracza); bez zakładek po prawej. |
| Odp. 30–31 | Odpowiedzi autorki (18 punktów) | Strach 10 s; strzykawki białe, zielone i żółte, z walizek i z laboratorium (zielona po węźle `v_green`); maść spowalnia krwotok na 2 przystanki; opaski w 6 kolorach dla podgrup fachów, wpisy w Informacjach po sytuacjach (bez listy kolorów); rozmowy w tle zdanie po zdaniu ze „Słuchaj dalej” (odejście po 3 s) i monitor w pokoju (schematy `story_v2.talks` i `story_v2.monitor` czekają na teksty autorki); ekraniki przy stolikach (1 s życia pasażera, dla Unmei czas); po śmierci start od 2. przystanku; zakończenie: Ładunek → portal przy wybuchu → opis wybuchu i Finał autorki → animacja łąki → „Ciąg dalszy nastąpi”; teksty skrócone, stare okienka-zdarzenia wyłączone; ubrania w kolorach mody frakcji, wnętrze pociągu bez zieleni, żółci i czerwieni. Wspomnienie z baru czeka na akceptację autorki (nie ma go w grze). |
| 32 | Trasa i liczba przystanków | Trasa ma 13 stałych przystanków, pociąg jeździ tam i z powrotem; liczba w promptach to liczba przejechanych przystanków; nowych przystanków się nie tworzy. W grze nadal 5 przystanków w kółko (brak nazw, rodzajów i światów 8 pozostałych), licznik `run.station` liczy przyjazdy i od niego zależą progi. Wspomnienie z baru poprawione bez opisów; przy stole demona usunięta narracja gestów (`story_v2.lines`, zostało „G117.”). |
| Odp. 32 | Długa odpowiedź autorki | Trasa 17 przystanków (2–17 tam i z powrotem, start na 4., demon na 5. i 10.), dźwięki wyłączone, bez opisów, kto co robi, wspomnienie z baru jako animacja na początku, dziennik zatrzymuje grę na 5 s, krzyżyki i „Zastosuj” przy daninie, kasowanie maszynką przy nadgarstku, zmęczenie (rozmycie obrazu) i kartka o tabletkach od drugiej gry, sojusznicy z hasłami w dzienniku (Zostaw albo Wywal przy podróbce), zakończenie przy 75% drzewka z sojusznikami naukowcami, częściami, maszynami pomocniczymi i atakami. |

Decyzje do potwierdzenia z autorem: dłuższy postój na 11/21/31 (10/20/30 to demon); „scena 5 z demonem” = 5. spotkanie; energia → Echa przy śmierci. Prompt 7: wszystkie ilości mięsa ×10 (100 kawałków ≈ 1 dziecko), wagon mieści 44, a widać 40 osób, dioda kasownika w kolorach czerwonym, zielonym i żółtym (wyjątek od palety), gapowicz przyjęty bez mięsa blokuje zbieranie na 60 s, nagroda gapowicza po przegranej: +10 Ech z szansą 8%, rzadki przedmiot 25%, komunikaty w pasku pod sceną zamiast na niej. Prompt 8: po teście z lekarzem gra toczy się dalej; „kolejna tura” liczby podróżnika = następny przystanek; części zapasowe i protezy jako zapłata dopiero po węzłach `v_machines` i `v_limbs`; liczby podróżnika i zdrajców w `v2_rules.traveler` i `v2_rules.traitors`. Prompt 9 i 15: demon przy zerze życia rozpada się w dym i składa z powrotem (danina z wizyty przepada); dawne fragmenty przeszłości demona usunięte, ich ulepszenia dają sceny i trzy zapisane śmiechy; tematy o świecie (wybraniec, nauka, tunel) to nowe kartki konduktorów, zdrajcy z przesłuchań; scena 2 „od 10. przystanku” (z 3 spotkaniami odstępu po scenie 1); „Niemły” w scenie 3 poprawione na „Niemiły”; liczby w `v2_rules.demon`. Prompt 10: łup przystanku planowany z góry (dron widzi go dokładnie tylko dla najbliższej stacji), fragmenty Stacji Kości bez kwestii demona; pasek mówiącego pod sceną. Prompt 24: bez komunikatów o punktach w trakcie gry; Echa i licznik PT w drzewku zostają do decyzji autorki. Prompt 11 i 12: umiejętności zwierzaka odblokowuje pierwsze ulepszenie w drzewku (łata, autorka nie podała co); koszty umiejętności w więzi (30/60/120/240); „zbieranie rzeczy klikanych przez gracza na przystanku” to królik zbierający łup z peronu od 2. poziomu; kot łapie ptaki bez pecha; maszyna działa za zwierzę, którego nie ma przy konduktorze w wagonie; zwierzę wybiera się od nowa w każdej pętli. Imię zwierzęcia na 3. przystanku (decyzja autorki: 2. przystanek był przeładowany). Prompt 13 i 14: progi faz 8 i 15 poziomów (`v2_rules.demon.phases`); w fazie 2 gra kośćmi zastępuje daninę z danej wizyty (stawka: tylu pasażerów, ile oczek, albo kończyna), pozostałe minigry tylko w finale; jedna karta na daninę; życie demona widać od fazy 3; krajobraz za portalem losowany przy każdej wizycie; kości wieku czerwona i niebieska jako wyjątek od palety. Poprawka autorki do 13/14 i Prompty 16, 17, 25: fazy według przystanków (`v2_rules.demon.phases` games 10, cards 20, karty dopiero z dziennikiem); minigry od 10. przystanku po kolei (`demon.games`: kości 10, wyżej-niżej 20, oczko 25, koperty 30, bilety 35); podróżnicy od 15. przystanku (`traveler.firstStation`); frakcje widać tylko na kartach (faza 3) i w dzienniku po rozmowach; sceny 3–7 od 25. przystanku (`demon.storyFrom`) oprócz progów drzewka; dziennik (`v2_rules.journal`: 6. przystanek, doszycie strony 4 kartki +2 za każdą następną, najwyżej 8) zostaje między pętlami; jedna strona mieści jeden fragment przystanku na świat; opisy demona przybywają po 2 na spotkanie od podniesienia dziennika; kartki i zapiski o pasażerach dopiero z dziennikiem (zapiski po kartce „kn_pax”); usunięte kartki kn01–kn11, kn_wy3, kn_wy4, pozostałe moje skrócone (czekają na tekst autorki); toaleta pod O (U to maszyny); zakładka „Dziennik” po prawej usunięta; pierwszy zdrajca nadal na 8. przystanku; teksty narracji i podpowiedzi skrócone (bez zdań autorki).

## Budowa kodu

| Miejsce | Zawartość |
| --- | --- |
| `godot/autoload/game.gd` | Rdzeń: stan, podróż, przystanki, demon, śmierć, `Game.view()`. |
| `godot/autoload/ext.gd` | Rozbudowa: szacunek, okno, bilety, gapowicze, incydenty, rozmowy, zdrajcy, ekwipunek, nauka, karty (`run.x`). |
| `godot/autoload/cond.gd` | Konduktor 0.2: miejsca, kasowanie, energia, omdlenia, choroby, automaty, maszyny, dziennik, banknoty, kartki, naukowiec, postój, rozmowy, pasażerowie (notes, gapowicze, handel, niedźwiedzi polar, dojazdy), pierwszy demon-test, podróżnik, zdrajcy (`run.v2`). |
| `godot/autoload/prog.gd` | Drzewko ulepszeń. |
| `godot/autoload/save.gd`, `settings.gd` | Sloty i ustawienia. |
| `godot/data/*.json` | Dane, drzewko, reguły 0.2, fabuła (`story_v2.json`). |
| `godot/scenes/main.gd`, `scenes/ui/` | Ekran główny, lobby, panele, HUD. |
| `godot/scenes/train/` | Sceny wagonu, pokoju, toalety, intro. |
| `godot/tests/` | Testy, symulacja, generator obrazków. |

Zasady: `CLAUDE.md` i `godot/GODOT.md`.

## Testy, buildy i wydania

Polecenia w `CLAUDE.md`. W sesji Claude Code w chmurze: `bash dev/godot.sh test` (logika i kompilacja) i `bash dev/godot.sh tour <folder>` (zrzuty); skrypt sam pobiera Godota, a `.claude/settings.json` pozwala go uruchamiać. Przy wersji 0.2.3: v2_selftest 154/0, ext_selftest OK, ui_tour 101 zrzutów bez błędów, ui_v2_tour 49 bez błędów, symulacja: część I ok. 420–560 min. Po Prompcie 7: v2_selftest 243/0, ui_tour 102 zrzuty, ui_v2_tour 52 i 23 (w main.tscn) bez błędów, symulacja: część I ok. 385 min. Po Promptach 30–31: v2_selftest 562/0, ui_tour 104 zrzuty, ui_v2_tour 48; po Prompcie 32: v2_selftest 592/0, ui_tour 106 zrzutów, ui_v2_tour 48, bez błędów; symulacja (8 pętli, seed 7): 1178 min jazdy, pętla 92–241 min, część I nieukończona. Po odpowiedziach do 30–31: v2_selftest ok. 591/0, symulacja (8 pętli, seed 7): 1101 min jazdy, pętla 100–186 min, część I nieukończona. Po odpowiedzi do Promptu 32 (trasa, sojusznicy, zakończenie): v2_selftest 671/0, ui_tour 113 zrzutów, ui_v2_tour 48 i 86 (w main.tscn), bez błędów; symulacja (8 pętli, seed 7): 2376 min jazdy, pętla 169–440 min, gra nieukończona. Po scenie z hasłami i zwierzęciem (bez fachu „Konduktor” u pasażerów): v2_selftest 692/0, ui_tour 112 zrzutów, ui_v2_tour 48 i 91 (w main.tscn), bez błędów; symulacja: 2213 min jazdy, pętla 174–413 min. Po usunięciu Albumu (zdjęcie do dziennika, nauka od sojuszników): v2_selftest 711/0, ui_tour 111 zrzutów, ui_v2_tour 48 i 92 (w main.tscn), bez błędów; symulacja: 2264 min jazdy, pętla 245–479 min. Po nauce, która zostaje po śmierci, i znakach szczególnych: v2_selftest 722/0, ui_tour 110 zrzutów, ui_v2_tour 48 i 92, bez błędów; symulacja: 2922 min jazdy (dłuższe życia, bo konduktor od 2. życia umie to, czego nauczył się wcześniej), gra nieukończona. Po usunięciu drugiego biletu, pracowników i paska „Siły” (bot przechodzi zakończenie): v2_selftest 730/0, ui_tour 111 zrzutów, ui_v2_tour 48 i 92, bez błędów; symulacja (seed 7, do końca gry): 11 żyć, 4873 min jazdy (ok. 81 h), życie 199–665 min; drzewko 75% po 10. życiu (ok. 4570 min), skrawek na pierwszym przystanku 11. życia, kroki s1–s8 w ok. 300 min, Ładunek pokazany demonowi w 4873. minucie. Po sojusznikach „później” i punktach +5: v2_selftest 758/0, ui_tour 110 zrzutów, ui_v2_tour 48 i 99 (w main.tscn), bez błędów; symulacja (seed 7, `--storylog`): 11 żyć, 4258 min jazdy (ok. 71 h), sojusznicy w 53. minucie 1. życia (złącze), skrawek w 4053. minucie. CI buduje Windows i web, odświeża Pages. Wydania: v0.1.0, v0.1.1, v0.2.0, v0.2.1, v0.2.2 (Prompty 1–3), v0.2.3 (Prompty 4–5); nowe tylko za zgodą autora.

## Otwarte sprawy

- Kolejne prompty od autora (od 33).
- Schematy w `SCHEMATY.md` (światy, notatki o przystankach, rozmowy w tle, monitor, wydruki, miejsce na „zdrajcy to poprzedni konduktorzy”) czekają na odpowiedzi autorki; listy w `story_v2` (`talks`, `monitor`, `prints`) są puste.
- Przepis na tabletki na zmęczenie i serum na sen: propozycja w raporcie, w grze tylko kartka `kn_sen` bez przepisu.
- Skąd hasła (autorka): sojusznik najpierw bez hasła; raz kłamca wygląda dokładnie jak sojusznik z dziennika i zabija konduktora (śmierć `impost`, ekran punktów). W następnym życiu, chwilę po starcie, konduktor myśli zdanie autorki „Muszę coś wymyślić, aby nie dać się znowu nabrać.. raczej nie wiedział po co się spotykamy..” (przed nim moje „To nie był on.”; `meta.v2.pwNext`) i od tej chwili są hasła (`meta.v2.allyPw`, zostaje na kolejne gry). Zwierzę z czujnością daje szansę na warczenie na podszywającego się (`allies.petSniff`). Moje teksty czekają na autorkę: „To nie był on.”/„To nie była ona.” i żeńska forma zdania autorki (`allies.pwIdeaF`), „{pet} warczy.” (`allies.growl`) i wpis `info.allyPw`.
- Pytania do autorki: sekcja „Pytania na jutro” niżej (autorka: „Pytania i resztę rzeczy zrobimy jutro od kategorii czego potrzebuje do zakończenia”).
- Po odpowiedziach do Promptów 30–31: przeniesione do „Pytań na jutro”.
- Wiedza ukryta, nie do gry (autorka, „żebyś nie zapełniał luk”): siedem frakcji nie jest na jednej planecie i nic o sobie nie wiedzą; tylko konduktor ma w pociągu gazety ze wszystkich frakcji i może wydrukować książkę z frakcji (wychodzą elektronicznie tylko w pociągu) i sprzedać ją pasażerowi. Gazety w grze: luka (np. wojna polityczna, przez którą nie kupi się leków na podróż, i wyłapywanie, kto nie jest z frakcji).
- Język: główny angielski, na razie wszystko po polsku; zmiana później.
- Na później (prośba autorki): scena 7 z demonem ma za dużo słów i za dużo mówi o nim samym; postać demona trzeba rozbudowywać powoli i scenę 7 przerobić.
- Na sam koniec, po wszystkich promptach: autorka przepisze kartki o nauce, tunelu i wybuchu (kn12–kn16, kn_na*, kn_tu*, kartka naukowca, strony zakończenia), prosto, żeby gracz się domyślał; wtedy zadać jej pytania. Wybraniec usunięty całkiem.
- Luki po odpowiedziach do 18–25: co się wstrzykuje igłą do żyły (lek), własna uprawa roślin (później), gazety, ulepszenia włącz/wyłącz czekają na rozwiązanie autorki, mechaniczne serce jako opcja demona później (`demon.takeHeart`).
- Luki po Promptach 26–29: moje teksty nie są przepisane na nawiasy „(zrób później)”, mechanizm jest; portrety w dzienniku „Pasażerowie” widać bez zdjęcia; dokąd trafiają komunikaty, które dawniej szły do logu (choroba, omdlenie, nowy wpis w dzienniku); teksty po wyrzuceniu pasażera usunięte (odpowiedź autorki).
- Luki po Promptach 30–31 i odpowiedziach: kolor leku na presję; kiedy przychodzi presja (u mnie: koniec przejazdu przy wielu nieskasowanych biletach, 12%); zawody bez koloru opaski (mechanik, złomiarz, złotnik, krawiec, fotograf); kwestie odpowiedzi w rozmowach w tle (u mnie zdania z tej samej puli); gazety od pasażerów i elektroniczny system informacji konduktora (niezrobione); filmy (pasażer z ekranem, bez treści); moje zdania w „Informacjach” (strach, krwawienie, presja, choroba, czarne walizki) i komunikaty po zastrzykach czekają na tekst autorki.
- Prompt 16: kiedy pojawia się miejsce do kraftingu, zatrzymanie pociągu (T, późniejsza faza), opisy frakcji w dzienniku, grafika dziennika w pokoju; moje kartki kn12–kn16, kn_wy*, kn_na*, kn_tu* czekają na tekst autorki.
- Własny banknot gracza: czeka na schemat.
- Balans: gra dłuższa niż w 0.1; decyzja, czy skracać.
- Zakończenie w praktyce (bot w `tests/sim.gd` przechodzi całą grę): ołów do osłony jest tylko od pasażerów, a handel z pasażerami otwiera rozmowa z mężczyzną w niedźwiedzim polarze (17. przystanek); śruby do nawijarki, szlifierki i wielokrążka robi piec tylko z foremkami; na liście jest jedna para haseł („Zjadłem kromkę.” / „Wolę z dżemem.”), resztę gracz wpisuje sam; Ładunek przy stole demona działa dopiero po scenie 5 (temat „demon”, najwcześniej w życiu po scenie 4). Poprawka: naukowiec-sojusznik bez hasła (sprzed pomysłu z hasłami) mówi kroki od razu, wcześniej koniec gry stawał.
- itch.io: strona w trybie Draft ze starym opisem; nowe materiały w `itch/`; wysyłka przez CI po dodaniu `BUTLER_API_KEY`.
- Głos demona syntetyczny (opcjonalne nagranie).


### Kolejka pytań (zadawać po 3, od góry)

Zasada autorki: po 3 pytania naraz, nic nie zgadywać. Po odpowiedzi wdrożyć tylko to, co powiedziała, i skreślić z kolejki.

**A. Rzeczy z wersji 0.1, które gryzą się ze światem autorki (najpierw, bo wiszą na nich inne mechaniki)**
1. ~~Album~~ ZROBIONE (odpowiedź autorki): Albumu nie ma, zdjęcie nigdy nie zabiera pasażera; „Zrób zdjęcie” zapisuje, jak wygląda i skąd jest, we wpisie w dzienniku; w opisie „Znaki szczególne:” (włosy, okulary, broda, nakrycie głowy, bagaż; słowa od Claude w `story_v2.pax.details`, do poprawy).
2. ~~Co zamiast Albumu~~ ZROBIONE: laboratorium jest małe, w walizce, w zamkniętym pokoju; kto uczy robić rzeczy, musi być sojusznikiem (laboratorium, odkrywanie maszyn, piec bez własnego pieca, budowa w Warsztacie, przepisy i budowy z fachem, rozpoznanie choroby, leczenie protezy). Sojusznicy tylko pomagają: premie „pracowników” (straż, mięso, bilety, punkty, zniżki, wytwarzanie, naprawy, kości) usunięte. Wiedza zostaje, nawet gdy sojusznik wysiądzie, i po śmierci (3a).
3. ~~Twarz bez zdjęcia~~ ZROBIONE: wpis i karta sojusznika bez zdjęcia mają postać z pytajnikiem, po zdjęciu wkleja się zdjęcie (nowe zdjęcie tylko, gdy ktoś wygląda inaczej).
3a. ~~Nauka po śmierci~~ ZROBIONE (odpowiedź autorki: tak, zostaje): fach poznany od sojusznika zapisuje się w `meta.v2.learned` i działa w każdym następnym życiu.
3b. ~~Znaki szczególne~~ ZROBIONE (odpowiedź autorki: i z wyglądu, i nowe, dużo): 11 nowych znaków dorysowanych na portrecie i postaci (blizna na policzku, blizna przez brew, kolczyki w uszach, w nosie, w brwi, w wardze, wytatuowana łza i gwiazdka, piegi, pieprzyk, wąsy); zwykle 1–2 na osobę, czasem 0 albo 3. Słowa od Claude w `story_v2.pax.details.marks`, do poprawy.
4. ~~Klisza~~ ZROBIONE (odpowiedź autorki: tak): zdjęcie kosztuje 1 kliszę.
5. ~~Drugi bilet~~ ZROBIONE (odpowiedź autorki: nie chce go; ulepszenia biletów to tylko szybkość i liczba kasowanych naraz): usunięte „Bilet w zapasie”, przedmiot Drugi bilet (z Warsztatu, od podróżnika, ze zdarzenia „Bilet na następny cykl”, ratunek przy demonie i przy sercu) i „Lepszy kasownik” (+25% szacunku i punktów). „Pamięć mięśni” (siła kliknięcia, więcej łupu na przystanku) przeniesiona z biletów do „Pociąg i wagony”.
6. ~~Pracownicy~~ ZROBIONE (autorka: NIE MA PRACOWNIKÓW POCIĄGU POZA KONDUKTOREM; nie pytać o to więcej): z tekstów zniknęło „dla pracowników”; dłuższy postój co 10 przejazdów z otwartym pokojem zostaje (Prompt 4), pasażerowie wysiadają wtedy do pracy.
7. ~~Siły~~ ZROBIONE (autorka: usunąć): paska „Siły” nie ma; wytrzymałość (omdlenia z Promptu 6, ulepszenie „Wytrzymałość”) działa bez liczby na ekranie. 7a. ~~Pasek energii~~ ZROBIONE (autorka): pasek do 100 s; przy 100 s fioletowe światło, demon zabiera te 100 s, pasek od 0; nic więcej w tej sprawie.

**B. Fabuła**
8. ~~Hasła~~ ZROBIONE (autorka): pierwszy fałszywy sojusznik to kłamca, który zabija konduktora; w następnym życiu myśl autorki i hasła.
8a. ~~Punkty za małe sytuacje~~ ZROBIONE (autorka: +5 raz na całą grę; z listy zatwierdziła 1, 2, 3 i 5, warczenie zwierzaka odrzuciła): kłamca w twarzy sojusznika, układ z mężczyzną w niedźwiedzim polarze, przeżyty rzut podróżnika, pierwszy zdrajca wyrzucony albo złapany, gapowicz zatrzymany w pociągu i oddany w daninie zamiast kogoś ważnego (gracz ma się domyślić sam, bez podpowiedzi). Autorka prosi o jeszcze jeden przykład w miejsce warczenia (propozycja w raporcie z 8 grudnia, druga część).
8b. ~~Sojusznicy później~~ ZROBIONE (autorka: „gdy w fabule przyda się pomoc w budowaniu, np. ręki czy części, których gracz nie umie jeszcze”): `meta.v2.allyOpen` przy pierwszym ubytku (demon zabrał część ciała albo pociągu), przy składnikach na część z fachem (złącze, płyn) albo przy skrawku naukowca (~75%). Przed tym „Nie umiesz tego zrobić.” zamiast „Potrzebny sojusznik”. Części pociągu z Warsztatu nie otwierają sojuszników (materiały na nie bot ma w 1. minucie). Kłamca przesuwa się razem z sojusznikami.
9. Pies: czujność 2–4 zawsze pokazuje strach, kłamcę, zdrajcę nad głową; nowa zasada mówi o szansie. Zostają oba?
10. Kartki o tunelu (kn_tu*) mogą wypaść przed ostatnią teorią naukowców o tunelu.
11. ~~Naukowiec w pociągu~~ nieaktualne: naukowców (uczony, inżynier, chemik, biochemik, biolog) jedzie dużo, bot widział ich 14–60 naraz; bot przechodzi zakończenie.
12. „Zdrajcy to poprzedni konduktorzy”: które z trzech miejsc (`SCHEMATY.md` pkt 7)?
13. Zwierzak na łące po portalu? Wygląd łąki, stworów i pociągu (teraz od Claude).
14. Zasada „bez opisów, kto co robi” dotyczy całej gry (przykłady niżej w pkt 4 starej listy)?
15. Style epok (krój, dodatki) i moda frakcji (kolor, wzór): tak ma zostać?

**C. Mechanika i informacje**
16. Wydruki: gdzie gracz czyta treść i jak działa wskazówka o kłamcy/zdrajcy?
17. Ekraniki przy stolikach: od którego etapu (teraz od początku)?
18. Tabletki na zmęczenie i serum na sen: propozycja przepisu czeka na akceptację.
19. Długość gry (autorka: 11 żyć jest OK, godziny skrócić do 60 bez usuwania czegokolwiek i bez zmiany logiki; najpierw powiedzieć jak): teraz bot kończy grę po 14 życiach i 5325 min jazdy (ok. 89 h; 1. życie kończy kłamca po 10 min; ziarno 7, czas jazdy bez turbo i bez wizyt u demona). Plan czeka na zgodę: tempo trasy ×0,7 (przejazd 15–24 s zamiast 22–34 s, postój 7 s zamiast 10 s, dłuższy postój też ×0,7). Próba w symulacji na kopii: 11 żyć, 3350 min (ok. 56 h), koniec gry przechodzi. Po zgodzie: wdrożyć jedną liczbą w `v2_rules`, sprawdzić 3 ziarnami. Autorka (9 grudnia): „Nie zmieniaj jeszcze nic”, pomysł: szybciej zdobywane punkty; prośba o ocenę, czy fabuły nie jest za mało. Pomiar `--storylog` (ziarno 7): przed zmianą sojuszników 14 żyć, ok. 89 h, ostatnia nowa rzecz fabularna (temat „zdrajcy”) w ok. 21,5 h, potem nic nowego do skrawka naukowca w ok. 80,7 h (ok. 59 h przerwy). Po zmianie sojuszników i punktach +5: 11 żyć, ok. 71 h, przerwa od ok. 20,8 h do 67,6 h (ok. 47 h). Próba na kopii z punktami ×1,5 (bez wdrożenia): 8 żyć, ok. 47 h, przerwa ok. 28 h. Ocena: fabuły nie jest za mało, ale jest źle rozłożona (prawie wszystko w pierwszym życiu i pierwszych ok. 20 h).

**D. Czytelność i praktyczność**
20. Panel po prawej: „Gorączka”, „Pech 15,6 s”, „Energia” z paskiem, „Kasownik 2,8 s ×2”, „Autoklik 3/s: wł.” bez objaśnień.
21. Warsztat: jedna długa lista (narzędzia, przepisy, maszyny); nowe rzeczy na dole.
22. Sojusznika i hasło robi się tylko przez dziennik → Pasażerowie → wpis, nie z rozmowy.
23. Myśl konduktora zostaje na ekranie i przesuwa się nad okno rozmowy (dwa teksty naraz).
24. W środku gry dużo rzeczy blisko siebie (notes, sojusznicy, drzewko zwierzaka, Warsztat, ekwipunek, danina, karty, monitor).

**E. Teksty od autorki (na koniec)**: rozmowy w tle, monitor, wydruki, schematy światów i notatek o przystankach (`SCHEMATY.md`), moje teksty do przepisania (hasła, „Informacje”, kroki zakończenia), pary haseł.

### Pytania na jutro (stara lista, przeniesiona do kolejki wyżej)

**1. Czego potrzebuję do zakończenia**
- Czy zwierzak przechodzi przez portal i jest na łące? Teraz go tam nie ma.
- Wygląd łąki, stworów i pociągu. Teraz wszystko jest od Claude: fioletowe niebo, zielona trawa, tabliczka przystanku, pociąg wjeżdża z prawej, 9 fioletowych stworów z czerwonymi oczami goni konduktora, który wskakuje do pociągu.

**2. Trasa (po odpowiedzi do Promptu 32)**
- Nazwy, rodzaje i światy przystanków 6–9 i 11–17 (w grze „P6”, „P7”…, rodzaje na zmianę bezpieczny i czarny). Zaułek Mosiężny jest w danych jako 1. przystanek, na którym pociąg nie staje.
- Dłuższe postoje są co 10 przejazdów (11, 21, 31…), niezależnie od tego, który to przystanek trasy.

**3. Ekraniki, dziennik, tempo**
- Od którego etapu mają być ekraniki przy stolikach? Teraz od początku.
- Ile trwa gra człowieka? Bot (8 pętli, seed 7): po trasie 17 przystanków 2376 min, jedna pętla 169–440 min (wcześniej 1101 min); bot nie kończy gry.

**4. Teksty od autorki**
- Rozmowy w tle (`story_v2.talks`, schemat w pliku) i monitor (`story_v2.monitor`).
- Co jest na wydruku.
- W grze zostały inne opisy, kto co robi (wpisywał je Claude, nie wiadomo, które są przepisane z promptów autorki), np. „Demon patrzy na nich długo. Potem wybucha śmiechem.” (pierwszy test), „Starsza pani kiwa na ciebie palcem.”, „{name} przestaje czekać na rozmowę. Odwraca się do okna i już się nie odwraca.” (zdrajcy), „Bierze swoje, przelicza i chowa. „Uczciwie. Do następnego razu.”” (podróżnik). Czy zasada „bez opisów” dotyczy całej gry?

**5. Sprzeczności (jak jest teraz w grze)**
- Jeden konduktor: drugiego konduktora nie ma, ale są kartki poprzednich konduktorów; w grze działa to jako jeden konduktor naraz (zdanie zdrajcy o „innych” usunięte). Pasażerowie nie mają już fachu „Konduktor” (waga 0 w `game_data.jobs`).
- Album usunięty (odpowiedź autorki); zdjęcie wkleja się do wpisu w dzienniku. Złapani zdrajcy, związani i więzienie są teraz na końcu karty „Pasażerowie”.
- Pies: czujność 2–4 zawsze pokazuje strach, kłamcę i zdrajcę nad głową, a nowa zasada mówi o szansie (`allies.petSniff`); zostały obie.
- Zakończenie stoi, gdy w pociągu nie jedzie żaden naukowiec (sojuszników wybiera się od nowa w każdym życiu).
- Tajemnica tunelu dopiero na końcu: teoria o tunelu w zakończeniu jest ostatnia, ale kartki o tunelu (kn_tu*) są wcześniej; czekają na przepisanie przez autorkę.
- Style epok (Prompt 7) i moda frakcji: kolor i wzór dają frakcje, krój i dodatki (peruka, ćwieki, czapka z anteną) dają epoki.

**Wspomnienie z baru (w grze jako animacja na początku pierwszej gry)**
- On: „Często panią tu ostatnio widuję.” „Pije pani sama. I nigdy tyle, żeby się upić.”
- Ona: „To już szósty raz.” „Przychodzę popatrzeć. Posiedzieć, posłuchać.” „Pooglądać ludzi.” „Zwłaszcza pana. Przy pracy.”
- On: „Też lubię patrzeć na ludzi.” „Nie mam z nimi dobrych relacji. A obserwowanie ich jest ciekawe.” „Ale że ktoś przygląda się mnie…” „No i co tam wydedukowałaś?”
- Ona: „Zacznę od tego, co mamy wspólnego.”

## Praca z Claude Code

Otwórz folder repozytorium w Claude Code (czyta `CLAUDE.md`), wklej kolejny prompt autora, poproś o porównanie z grą, wdrożenie, testy i commit. Rozmowy z Claude Code nie da się udostępnić linkiem; wiedza z niej jest w tym pliku, `CLAUDE.md`, `godot/V2.md` i historii commitów.
