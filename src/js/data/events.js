/* Losowe wydarzenia i omeny podróży. Dane deklaratywne, efekty wykonuje TTH.Systems.
   buff.mag to ułamek premii (0.25 = +25%); przy 'crit' punkty proc. jako ułamek (0.1 = +10 pkt). */
(function () {
const IT = (id, n) => ({ t: 'item', id, n });

TTH.Events = [
  /* ── PRZEJAZD ── */
  {
    id: 'walizka', title: 'Walizka bez właściciela', weight: 3, phase: 'travel', minStation: 0, once: false,
    text: 'Na półce nad siedzeniem leży walizka. Nikt się do niej nie przyznaje, choć kilka osób bardzo uważnie patrzy w okno.',
    choices: [
      { label: 'Otwórz walizkę', outcomes: [
        { w: 5, text: 'W środku starannie ułożone narzędzia, każde owinięte w gazetę z innego kraju.', fx: [IT('gwozdzie', 20), IT('sprezyny', 8)] },
        { w: 3, text: 'Ubrania pachnące cudzym domem.', fx: [IT('ubrania', 6)] },
        { w: 2, text: 'To, co tam śpi, nie lubi światła.', fx: [{ t: 'spawnVermin', n: 3 }] },
      ] },
      { label: 'Zostaw na półce', outcomes: [
        { w: 1, text: 'Po następnym zakręcie walizki już nie ma. Do tego też nikt się nie przyznaje.', fx: [] },
      ] },
    ],
  },
  {
    id: 'listonosz', title: 'Listonosz bez torby', weight: 2, phase: 'travel', minStation: 0, once: false,
    text: 'Stary człowiek w mundurze poczty, której nie znasz, wręcza ci plik listów. Są zaadresowane do osób z tego wagonu.',
    choices: [
      { label: 'Rozdaj listy', outcomes: [
        { w: 1, text: 'Ktoś płacze, ktoś się śmieje, ktoś czyta list od samego siebie. W wagonie robi się cieplej.', fx: [{ t: 'loyalty', n: 6 }, IT('kartki', 5)] },
      ] },
      { label: 'Zatrzymaj papier', outcomes: [
        { w: 1, text: 'Dobry, gruby papier. Nikt nie pyta o listy, bo nikt na nie nie czekał. Tak przynajmniej sobie mówisz.', fx: [IT('kartki', 30)] },
      ] },
    ],
  },
  {
    id: 'herbata', title: 'Szklanka herbaty', weight: 2, phase: 'travel', minStation: 0, once: false,
    text: 'Ktoś stawia przed tobą szklankę herbaty w metalowym koszyku. Kiedy podnosisz wzrok, obok nikogo nie ma.',
    choices: [
      { label: 'Wypij', outcomes: [
        { w: 7, text: 'Ciepło wraca do palców. Świat na chwilę jest dokładny.', fx: [{ t: 'buff', id: 'crit', dur: 45, mag: 0.1 }, { t: 'favor', n: 1 }] },
        { w: 3, text: 'Smakuje jak czyjeś wspomnienie o niedzieli. Przez chwilę tęsknisz za kimś nieznanym.', fx: [{ t: 'echoes', n: 2 }] },
      ] },
      { label: 'Odstaw', outcomes: [
        { w: 1, text: 'Herbata stygnie sama. W połowie drogi szklanka jest już czysta.', fx: [] },
      ] },
    ],
  },
  {
    id: 'szczurza_droga', title: 'Szczurza droga', weight: 3, phase: 'travel', minStation: 0, once: false,
    text: 'Spod ławki wysypuje się rząd szczurów i biegnie prosto do wagonu restauracyjnego, którego ten pociąg nie ma.',
    choices: [
      { label: 'Zapoluj', outcomes: [
        { w: 1, text: 'Robi się gwarno. I bardzo mięsnie.', fx: [{ t: 'spawnVermin', n: 5 }, { t: 'buff', id: 'meat', dur: 30, mag: 0.5 }] },
      ] },
      { label: 'Zastaw przynętę', cost: { mieso: 3 }, outcomes: [
        { w: 7, text: 'Przychodzą całą rodziną. Potem już nie odchodzą.', fx: [IT('mieso', 12)] },
        { w: 3, text: 'Przynęta znika. Szczury także. Zostaje uczucie, że ktoś cię podsumował.', fx: [] },
      ] },
      { label: 'Odsuń nogi', outcomes: [
        { w: 1, text: 'Przebiegają po twoich butach, bardzo uprzejmie.', fx: [] },
      ] },
    ],
  },
  {
    id: 'kontrola', title: 'Kontrola biletów', weight: 3, phase: 'travel', minStation: 3, once: false,
    text: 'Konduktor, którego twarzy nie da się zapamiętać, prosi o bilety. Twój jest ważny do odwołania. Z biletami reszty bywa gorzej.',
    choices: [
      { label: 'Zapłać za gapowiczów', cost: { pieniadze: 20 }, outcomes: [
        { w: 1, text: 'Konduktor kiwa głową i odchodzi. Dwie osoby spod okna zostają. Patrzą na ciebie jak na kogoś, kto się liczy.', fx: [{ t: 'passengers', n: 2 }, { t: 'loyalty', n: 4 }] },
      ] },
      { label: 'Wskaż gapowiczów', outcomes: [
        { w: 1, text: 'Dostajesz znaleźne. Wyprowadzają ich między wagony, tam gdzie nie ma drzwi.', fx: [{ t: 'passengers', n: -2 }, IT('pieniadze', 25), { t: 'loyalty', n: -5 }] },
      ] },
      { label: 'Patrz w okno', outcomes: [
        { w: 2, text: 'Konduktor mija wszystkich jak meble.', fx: [] },
        { w: 1, text: 'Ktoś bez biletu znika z siedzenia w połowie zdania.', fx: [{ t: 'passengers', n: -1 }] },
      ] },
    ],
  },
  {
    id: 'kabel', title: 'Iskrzący kabel', weight: 2, phase: 'travel', minStation: 0, once: false,
    text: 'Spod sufitu zwisa kabel i cicho trzeszczy. Przydałby się, tylko że jest do czegoś podłączony.',
    choices: [
      { label: 'Wyszarp go', outcomes: [
        { w: 6, text: 'Pęka bez protestu. Zwijasz go na łokciu.', fx: [IT('kable', 12)] },
        { w: 3, text: 'Parzy. Ręka drży, ale zdążasz urwać kawałek.', fx: [IT('kable', 5)] },
        { w: 1, text: 'Lampy gasną w całym wagonie. Coś przestało działać i ktoś to zauważy.', fx: [IT('kable', 8), { t: 'trainBreak' }] },
      ] },
      { label: 'Wezwij mechanika', needsJob: 'mechanik', outcomes: [
        { w: 1, text: 'Mechanik wyłącza to, co trzeba, i oddaje ci resztę w idealnym porządku.', fx: [IT('kable', 15), IT('sprezyny', 8)] },
      ] },
      { label: 'Nie dotykaj', outcomes: [
        { w: 1, text: 'Trzeszczy dalej. Przyzwyczajasz się do tego szybciej, niż wypada.', fx: [] },
      ] },
    ],
  },
  {
    id: 'dziecko_kostka', title: 'Dziecko z kostką', weight: 2, phase: 'travel', minStation: 2, once: false,
    text: 'Dziecko przy oknie rzuca jedną kostką i zapisuje wyniki na zaparowanej szybie. Patrzy na ciebie i proponuje zakład.',
    choices: [
      { label: 'Postaw drobne', cost: { pieniadze: 10 }, outcomes: [
        { w: 1, text: 'Wypada szóstka. Dziecko bez żalu oddaje ci więcej, niż postawiono.', fx: [IT('pieniadze', 25)] },
        { w: 1, text: 'Wypada szóstka. Tym razem to była jego szóstka.', fx: [] },
      ] },
      { label: 'Zapytaj, co zapisuje', outcomes: [
        { w: 1, text: '„Same szóstki”, mówi. „Mama kazała liczyć, dopóki nie wypadnie co innego”. Na szybie nie ma już miejsca.', fx: [{ t: 'echoes', n: 1 }] },
      ] },
    ],
  },
  {
    id: 'kanapka', title: 'Podejrzany przysmak', weight: 2, phase: 'travel', minStation: 0, once: false,
    text: 'Twoje zwierzę znajduje pod siedzeniem coś, co kiedyś było kanapką. Albo planowało nią zostać.',
    choices: [
      { label: 'Pozwól zjeść', outcomes: [
        { w: 7, text: 'Znika w dwóch ruchach. Wdzięczność jest ogromna i dość głośna.', fx: [{ t: 'bond', n: 25 }] },
        { w: 3, text: 'Kilka minut później wszystko wraca na podłogę. Więź to także sprzątanie.', fx: [{ t: 'bond', n: 8 }] },
      ] },
      { label: 'Zabierz i schowaj', outcomes: [
        { w: 1, text: 'Dostajesz spojrzenie pełne zawodu i kawałek czegoś w rodzaju szynki.', fx: [IT('mieso', 3)] },
      ] },
    ],
  },
  {
    id: 'zegarek', title: 'Zegarek do tyłu', weight: 2, phase: 'travel', minStation: 4, once: false,
    text: 'Ktoś z tylnego rzędu sprzedaje zegarek, który chodzi wstecz. Twierdzi, że to wada fabryczna świata, a nie zegarka.',
    choices: [
      { label: 'Kup', cost: { pieniadze: 30 }, outcomes: [
        { w: 1, text: 'Przez pewien czas wszyscy oddychają wolniej, a nic złego nie ma czasu się zdarzyć.', fx: [{ t: 'buff', id: 'calm', dur: 60, mag: 0.5 }] },
      ] },
      { label: 'Odkup i rozbierz', cost: { pieniadze: 12 }, outcomes: [
        { w: 1, text: 'W środku jest więcej sprężyn, niż powinno się zmieścić.', fx: [IT('sprezyny', 15)] },
      ] },
      { label: 'Odmów', outcomes: [
        { w: 1, text: 'Sprzedawca kiwa głową i wraca na miejsce, tyłem.', fx: [] },
      ] },
    ],
  },
  {
    id: 'siedzenie', title: 'Rozprute siedzenie', weight: 3, phase: 'travel', minStation: 0, once: false,
    text: 'Z rozprutego siedzenia wystaje sprężyna i rąbek czegoś, co wygląda jak banknot.',
    choices: [
      { label: 'Pogrzeb ostrożnie', outcomes: [
        { w: 2, text: 'Banknot jest prawdziwy, choć z nieistniejącego banku.', fx: [IT('pieniadze', 15)] },
        { w: 1, text: 'Sprężyna odskakuje, ale ją łapiesz.', fx: [IT('sprezyny', 6)] },
      ] },
      { label: 'Wsuń rękę aż po ramię', outcomes: [
        { w: 6, text: 'Ktoś tam schował oszczędności całego życia. Nie swojego.', fx: [IT('pieniadze', 40), IT('zloto', 1)] },
        { w: 4, text: 'Całe gniazdo sprężyn, ciepłych jak jaja.', fx: [IT('sprezyny', 20)] },
        { w: 1, text: 'Coś w środku zamyka się bardzo dokładnie. Wyciągasz mniej, niż wkładasz.', fx: [{ t: 'limb' }, IT('zloto', 2)] },
      ] },
    ],
  },
  {
    id: 'kolysanka', title: 'Kołysanka zza ściany', weight: 2, phase: 'travel', minStation: 0, once: false,
    text: 'W sąsiednim przedziale ktoś śpiewa kołysankę w obcym języku. Znasz jej słowa.',
    choices: [
      { label: 'Słuchaj', outcomes: [
        { w: 1, text: 'Pasażerowie zamykają oczy. Twoi mali pracownicy też.', fx: [{ t: 'loyalty', n: 5 }, { t: 'buff', id: 'calm', dur: 30, mag: 0.3 }] },
      ] },
      { label: 'Zapisz słowa', cost: { kartki: 5 }, outcomes: [
        { w: 1, text: 'Zapisujesz je własnym pismem, które wygląda na równie stare jak ta melodia. Demon to zauważy.', fx: [{ t: 'echoes', n: 3 }, { t: 'favor', n: -1 }] },
      ] },
    ],
  },
  {
    id: 'szuler', title: 'Szuler w za dużym kapeluszu', weight: 2, phase: 'travel', minStation: 4, once: false,
    text: 'Elegancka postać rozkłada na walizce trzy karty i proponuje grę o złoto. Ma zbyt dużo palców, żeby to było uczciwe.',
    choices: [
      { label: 'Postaw złoto', cost: { zloto: 1 }, outcomes: [
        { w: 45, text: 'Wygrywasz. Kapelusz unosi się w grzecznym ukłonie, sam.', fx: [IT('zloto', 3)] },
        { w: 55, text: 'Karta była inna. Karta zawsze była inna.', fx: [] },
      ] },
      { label: 'Odmów grzecznie', outcomes: [
        { w: 1, text: 'Wzrusza ramionami. Oboma, a potem trzecim.', fx: [] },
      ] },
    ],
  },
  {
    id: 'odbicie', title: 'Odbicie w szybie', weight: 2, phase: 'travel', minStation: 2, once: false,
    text: 'W szybie widzisz wagon pełen ludzi. Za tobą nikogo nie ma, a mimo to twoje odbicie macha do kogoś.',
    choices: [
      { label: 'Odmachaj', outcomes: [
        { w: 2, text: 'Kiedy się odwracasz, na pustych miejscach siedzą dwie osoby i wyglądają na zaskoczone.', fx: [{ t: 'passengers', n: 2 }] },
        { w: 1, text: 'Odbicie przestaje machać. Ktoś z wagonu przestaje być.', fx: [{ t: 'passengers', n: -2 }] },
      ] },
      { label: 'Zasłoń okno', cost: { ubrania: 2 }, outcomes: [
        { w: 1, text: 'Przez chwilę w wagonie robi się zwyczajnie.', fx: [{ t: 'buff', id: 'calm', dur: 40, mag: 0.4 }] },
      ] },
    ],
  },
  {
    id: 'pieczen', title: 'Zapach pieczeni', weight: 2, phase: 'travel', minStation: 0, once: false,
    text: 'Wagon wypełnia zapach pieczeni, chociaż nikt nic nie piecze. Spod ławek zaczynają się schodzić zwierzęta.',
    choices: [
      { label: 'Niech przyjdą', outcomes: [
        { w: 1, text: 'Przychodzą.', fx: [{ t: 'spawnVermin', n: 4 }, { t: 'buff', id: 'vermin', dur: 30, mag: 0.6 }] },
      ] },
      { label: 'Zamknij wywietrzniki', outcomes: [
        { w: 1, text: 'Zapach słabnie. Ślina jeszcze długo nie.', fx: [] },
      ] },
    ],
  },
  {
    id: 'gapowicz', title: 'Ranny między wagonami', weight: 2, phase: 'travel', minStation: 3, once: false,
    text: 'W przejściu między wagonami leży ktoś ze skaleczoną nogą i prosi, żeby nie wołać konduktora.',
    choices: [
      { label: 'Opatrz', cost: { ubrania: 2 }, outcomes: [
        { w: 1, text: 'Wdzięczność ma kształt kliszy wciśniętej ci w dłoń i jednego miejsca więcej zajętego w wagonie.', fx: [{ t: 'passengers', n: 1 }, IT('film', 1)] },
      ] },
      { label: 'Zawołaj lekarza z albumu', needsJob: 'lekarz', outcomes: [
        { w: 2, text: 'Lekarz kończy, nim zdążysz zapytać. Ranny siada, dziękuje i podaje wizytówkę: inżynier, linie nieistniejące.', fx: [{ t: 'worker', job: 'inzynier' }] },
        { w: 3, text: 'Rana zamknięta. Lekarz wygląda na zadowolonego. To pierwsza taka mina w tym pociągu.', fx: [{ t: 'loyalty', n: 8 }, { t: 'passengers', n: 1 }] },
      ] },
      { label: 'Zabierz buty', outcomes: [
        { w: 1, text: 'Dobre buty. Sprzedają się dobrze. Pracownicy w albumie odwracają głowy.', fx: [IT('pieniadze', 15), { t: 'loyalty', n: -5 }] },
      ] },
    ],
  },
  {
    id: 'rozklad_blad', title: 'Rozkład z błędem', weight: 1, phase: 'travel', minStation: 6, once: true,
    text: 'Na podłodze leży rozkład jazdy pisany odręcznie. Ktoś postawił wykrzyknik przy czwartej dwanaście.',
    choices: [
      { label: 'Zatrzymaj', outcomes: [
        { w: 1, text: 'Kartka jest ciepła. Na marginesie widać ślady stukania palcami.', fx: [{ t: 'echoes', n: 5 }, { t: 'favor', n: 1 }] },
      ] },
      { label: 'Przeczytaj na głos', outcomes: [
        { w: 1, text: 'Przy czwartej dwanaście ktoś w wagonie zaczyna płakać i nie umie powiedzieć dlaczego.', fx: [{ t: 'echoes', n: 2 }, { t: 'passengers', n: -1 }, { t: 'favor', n: 2 }] },
      ] },
    ],
  },
  {
    id: 'plomba', title: 'Złota plomba', weight: 1, phase: 'travel', minStation: 5, once: false,
    text: 'Na podłodze błyszczy złota plomba. Właściciel rozgląda się nerwowo, dotykając językiem zębów.',
    choices: [
      { label: 'Zatrzymaj', outcomes: [
        { w: 1, text: 'Mała, ciężka i wciąż ciepła.', fx: [IT('zloto', 1), { t: 'loyalty', n: -2 }] },
      ] },
      { label: 'Oddaj', outcomes: [
        { w: 1, text: 'Pasażer ściska ci dłoń. Wieści o takich rzeczach szybko rozchodzą się po wagonie.', fx: [{ t: 'loyalty', n: 6 }] },
      ] },
    ],
  },
  {
    id: 'wentylacja', title: 'Dym z wentylacji', weight: 2, phase: 'travel', minStation: 7, once: false,
    text: 'Z kratki wentylacyjnej sączy się dym, a wraz z nim dziwne, słodkie ciepło. Da się to załatać. Da się to też podkręcić.',
    choices: [
      { label: 'Załataj', cost: { plyty: 5, gwozdzie: 10 }, outcomes: [
        { w: 1, text: 'Porządna robota. Oddychać robi się łatwiej.', fx: [{ t: 'buff', id: 'calm', dur: 45, mag: 0.4 }, { t: 'loyalty', n: 3 }] },
      ] },
      { label: 'Odkręć przepustnicę', outcomes: [
        { w: 7, text: 'Ciepło idzie po wagonie. Palce pracują same, a wszystko wokół wydaje się do wzięcia.', fx: [{ t: 'buff', id: 'loot', dur: 45, mag: 0.5 }] },
        { w: 2, text: 'Coś w środku pęka z głuchym trzaskiem. Dym ustaje. Działało tam jednak coś ważnego.', fx: [{ t: 'trainBreak' }, IT('plyty', 8)] },
      ] },
      { label: 'Otwórz okno', outcomes: [
        { w: 1, text: 'Wpada wiatr z trzech pór roku naraz.', fx: [] },
      ] },
    ],
  },
  {
    id: 'stukanie', title: 'Stukanie z przodu', weight: 1, phase: 'travel', minStation: 12, once: true,
    text: 'Przy zamkniętych drzwiach na przód składu słychać stukanie. Trzy szybkie, dwa wolne.',
    choices: [
      { label: 'Odpowiedz tym samym', outcomes: [
        { w: 1, text: 'Stukanie cichnie na całą minutę. Potem słychać je znowu, tak samo, jakby nic nie zaszło.', fx: [{ t: 'echoes', n: 4 }, { t: 'favor', n: 2 }] },
      ] },
      { label: 'Odejdź', outcomes: [
        { w: 1, text: 'Twoje palce jeszcze długo nie mogą się uspokoić.', fx: [] },
      ] },
    ],
  },

  /* ── POSTÓJ ── */
  {
    id: 'handlarz', title: 'Handlarz z wózkiem', weight: 4, phase: 'stop', minStation: 0, once: false,
    text: 'Na peronie ktoś sprzedaje z wózka rzeczy z dziesięciu światów i nie patrzy nikomu w oczy.',
    choices: [
      { label: 'Kup kliszę', cost: { pieniadze: 40 }, outcomes: [
        { w: 1, text: 'Zawinięta w papier. Pachnie octem i czyjąś pamiątką.', fx: [IT('film', 1)] },
      ] },
      { label: 'Kup mięso', cost: { pieniadze: 25 }, outcomes: [
        { w: 1, text: 'Nie pytasz.', fx: [IT('mieso', 10)] },
      ] },
      { label: 'Sprzedaj gwoździe', cost: { gwozdzie: 30 }, outcomes: [
        { w: 1, text: 'Liczy je jeden po drugim i płaci bez słowa.', fx: [IT('pieniadze', 35)] },
      ] },
    ],
  },
  {
    id: 'zmiana_robotnikow', title: 'Syrena fabryczna', weight: 3, phase: 'stop', minStation: 0, once: false,
    text: 'Syrena. Tłum robotników rusza do wagonu, jakby to był zwykły tramwaj z domu do pracy.',
    choices: [
      { label: 'Wpuść wszystkich', outcomes: [
        { w: 1, text: 'Pachnie olejem i tanim tytoniem. Ktoś pyta, czy jedziesz do końca.', fx: [{ t: 'passengers', n: 4 }, IT('pieniadze', 10)] },
      ] },
      { label: 'Przytrzymaj drzwi', outcomes: [
        { w: 1, text: 'Tłum napiera przez chwilę, po czym ustępuje. Wrócą na następnej zmianie.', fx: [] },
      ] },
    ],
  },
  {
    id: 'mundur', title: 'Porzucony mundur', weight: 2, phase: 'stop', minStation: 0, once: false,
    text: 'Na ławce leży mundur kolejarza, jeszcze ciepły. Na metce jest nazwisko, które podobno należy do ciebie.',
    choices: [
      { label: 'Załóż', outcomes: [
        { w: 1, text: 'Nikt cię już nie pyta, co robisz w schowkach. Kieszenie same się napełniają.', fx: [{ t: 'buff', id: 'loot', dur: 40, mag: 0.4 }] },
      ] },
      { label: 'Oddaj krawcowi', needsJob: 'krawiec', outcomes: [
        { w: 1, text: 'Z jednego munduru powstaje kilka zupełnie innych ubrań. Żadne nie pamięta poprzedniego życia.', fx: [IT('ubrania', 12)] },
      ] },
      { label: 'Zostaw', outcomes: [
        { w: 1, text: 'Odjeżdżając, widzisz, że ktoś już go nosi.', fx: [] },
      ] },
    ],
  },
  {
    id: 'latarnik', title: 'Latarnik z drabiną', weight: 2, phase: 'stop', minStation: 0, once: false,
    text: 'Człowiek z drabiną proponuje przejrzenie lamp w zamian za coś do jedzenia. Patrzy na twój worek bardzo konkretnie.',
    choices: [
      { label: 'Daj mięso', cost: { mieso: 5 }, outcomes: [
        { w: 1, text: 'Lampy świecą równiej. Ktoś w wagonie wreszcie czyta, zamiast udawać.', fx: [{ t: 'buff', id: 'calm', dur: 90, mag: 0.4 }, IT('kable', 5)] },
      ] },
      { label: 'Odmów', outcomes: [
        { w: 1, text: 'Odchodzi z drabiną, na której jest o jeden szczebel za dużo.', fx: [] },
      ] },
    ],
  },
  {
    id: 'szklana_galaz', title: 'Szklana gałąź', weight: 3, phase: 'stop', minStation: 2, once: false,
    text: 'Tuż przy peronie rośnie krzew ze szkła. Na najwyższej gałęzi wisi coś złotego. Ogrodnik właśnie się odwrócił.',
    choices: [
      { label: 'Sięgnij', outcomes: [
        { w: 6, text: 'Owoc odpada z dźwiękiem małego dzwonka.', fx: [IT('zloto', 1)] },
        { w: 3, text: 'Gałąź pęka. Zbierasz okruchy, ale ogrodnik wszystko widzi i płacisz za krzew.', fx: [IT('pieniadze', -15), IT('plyty', 6)] },
      ] },
      { label: 'Zapytaj ogrodnika', outcomes: [
        { w: 1, text: 'Wręcza ci ubranie po kimś, kto też pytał.', fx: [IT('ubrania', 5)] },
      ] },
    ],
  },
  {
    id: 'fotograf_peron', title: 'Fotograf z peronu', weight: 2, phase: 'stop', minStation: 3, once: false,
    text: 'Fotograf z miechowym aparatem narzeka, że ma za dużo klisz i za mało twarzy.',
    choices: [
      { label: 'Pozuj z albumem w ręku', outcomes: [
        { w: 7, text: 'Błysk. Dostajesz dwie klisze i dziwnie przenikliwy portret.', fx: [IT('film', 2)] },
        { w: 2, text: 'Błysk. Odbitka pokazuje o jedną osobę za mało. W albumie też.', fx: [IT('film', 3), { t: 'loseWorker' }] },
      ] },
      { label: 'Odkup klisze', cost: { zloto: 1 }, outcomes: [
        { w: 1, text: 'Odlicza trzy i obiecuje, że nie sprawdzi, co na nich zapiszesz.', fx: [IT('film', 3)] },
      ] },
      { label: 'Wezwij swojego fotografa', needsJob: 'fotograf', outcomes: [
        { w: 1, text: 'Dwóch fotografów wymienia się narzekaniami, a potem materiałem.', fx: [IT('film', 2), { t: 'loyalty', n: 4 }] },
      ] },
    ],
  },
  {
    id: 'moja_stacja', title: 'Czy to już moja stacja?', weight: 3, phase: 'stop', minStation: 0, once: false,
    text: 'Pasażer pyta, czy to już jego stacja. Od tylu lat pyta o to na każdym przystanku.',
    choices: [
      { label: 'Powiedz, że tak', outcomes: [
        { w: 1, text: 'Wysiada z ulgą i walizką. Stoi na peronie i rozgląda się, gdy ruszacie.', fx: [{ t: 'passengers', n: -1 }, { t: 'loyalty', n: 3 }] },
      ] },
      { label: 'Powiedz prawdę', outcomes: [
        { w: 1, text: 'Siada z powrotem, kiwa głową i dziękuje. Na najbliższej Stacji Kości ktoś będzie o tym wiedział.', fx: [{ t: 'favor', n: 1 }] },
      ] },
    ],
  },
  {
    id: 'mosiezna_zbiorka', title: 'Rozbiórka maszyny', weight: 3, phase: 'stop', minStation: 0, once: false,
    text: 'Robotnicy rozbierają zepsutą maszynę i rozdają części każdemu, kto weźmie. Starczy czasu na jedno podejście.',
    choices: [
      { label: 'Bierz sprężyny', outcomes: [{ w: 1, text: 'Pełne garście. Jedna wciąż próbuje uciekać.', fx: [IT('sprezyny', 15)] }] },
      { label: 'Bierz płyty', outcomes: [{ w: 1, text: 'Ciężkie, gładkie, numerowane.', fx: [IT('plyty', 12)] }] },
      { label: 'Bierz kable', outcomes: [{ w: 1, text: 'Zwijasz je na ramieniu, jeszcze brzęczą.', fx: [IT('kable', 12)] }] },
    ],
  },
  {
    id: 'targ_miesny', title: 'Targ mięsny', weight: 3, phase: 'stop', minStation: 1, once: false,
    text: 'Stoisko z mięsem niewiadomego pochodzenia. Sprzedawca zapewnia, że to nic z człowieka, i patrzy w bok.',
    choices: [
      { label: 'Kup porcję', cost: { pieniadze: 30 }, outcomes: [
        { w: 1, text: 'Zapakowane w gazetę z jutra.', fx: [IT('mieso', 15)] },
      ] },
      { label: 'Wyślij rzeźnika', needsJob: 'rzeznik', outcomes: [
        { w: 1, text: 'Rzeźnik zamienia dwa słowa ze sprzedawcą i wraca z pełnym workiem. Nikt nie płaci.', fx: [IT('mieso', 15)] },
      ] },
      { label: 'Odpuść', outcomes: [
        { w: 1, text: 'Sprzedawca odprowadza cię wzrokiem jak towar.', fx: [] },
      ] },
    ],
  },
  {
    id: 'ulotki', title: 'Rozdawana data', weight: 2, phase: 'stop', minStation: 3, once: false,
    text: 'Kobieta przy wyjściu rozdaje ulotki. Na każdej jest czyjeś imię i jedna data, a stos jest bardzo gruby.',
    choices: [
      { label: 'Weź cały plik', outcomes: [
        { w: 1, text: 'Porządny papier. Starasz się nie czytać.', fx: [IT('kartki', 25)] },
      ] },
      { label: 'Poszukaj swojej', outcomes: [
        { w: 2, text: 'Znajdujesz. Data jest dzisiejsza i ktoś ją przekreślił.', fx: [{ t: 'echoes', n: 4 }, { t: 'favor', n: 1 }] },
        { w: 1, text: 'Nie ma twojego imienia. Nie wiesz, czy to dobrze. Twoje ręce także nie wiedzą.', fx: [{ t: 'buff', id: 'crit', dur: 30, mag: 0.08 }] },
      ] },
    ],
  },

  /* ── CZARNE STACJE ── */
  {
    id: 'czarne_drzwi', title: 'Otwarte drzwi', weight: 3, phase: 'black', minStation: 0, once: false,
    text: 'Przez otwarte drzwi wagonu nic nie widać, nawet mroku. Z tego czegoś wysuwa się ręka i trzyma paczkę.',
    choices: [
      { label: 'Przyjmij paczkę', outcomes: [
        { w: 5, text: 'Ciężka. W środku metal cieplejszy od ręki.', fx: [IT('zloto', 2)] },
        { w: 3, text: 'Trzy rolki klisz, wszystkie już naświetlone. Część da się odzyskać.', fx: [IT('film', 2)] },
        { w: 2, text: 'W zamian ręka chwyta kogoś z twojego albumu. Nie słychać nawet szelestu.', fx: [{ t: 'loseWorker' }, IT('zloto', 3)] },
        { w: 1, text: 'Coś, czego nie umiesz nazwać. Czujesz, że nie pochodzi z żadnego świata na tej linii.', fx: [IT('osobliwosci', 1)] },
      ] },
      { label: 'Zamknij drzwi', outcomes: [
        { w: 1, text: 'Ktoś po drugiej stronie długo trzyma klamkę. Puszcza. W wagonie nikt nie mówi.', fx: [{ t: 'buff', id: 'calm', dur: 25, mag: 0.3 }] },
      ] },
    ],
  },
  {
    id: 'minuta_ciszy', title: 'Minuta bez oddechu', weight: 2, phase: 'black', minStation: 0, once: false,
    text: 'Wszyscy pasażerowie jednocześnie przestają oddychać. Trwa to dokładnie minutę.',
    choices: [
      { label: 'Policz ich', outcomes: [
        { w: 1, text: 'Zgadza się co do osoby. Oddycha tylko jedna z nich i masz ją pod własnymi żebrami.', fx: [{ t: 'echoes', n: 2 }] },
      ] },
      { label: 'Zamknij oczy', outcomes: [
        { w: 1, text: 'Słyszysz tylko swoje serce i tory. Trzy szybkie, dwa wolne.', fx: [{ t: 'buff', id: 'calm', dur: 30, mag: 0.3 }] },
      ] },
    ],
  },
  {
    id: 'dwa_razy', title: 'Ta sama osoba dwa razy', weight: 2, phase: 'black', minStation: 0, once: false,
    text: 'Na sąsiednich miejscach siedzi ta sama osoba. Dwa razy. Obie patrzą na siebie z lekką niechęcią.',
    choices: [
      { label: 'Każ im się rozliczyć', outcomes: [
        { w: 1, text: 'Dzielą między siebie pieniądze i bagaż. Jedna wstaje i wychodzi nie wiadomo dokąd, a ty masz co zbierać.', fx: [{ t: 'passengers', n: -1 }, IT('pieniadze', 20)] },
      ] },
      { label: 'Zostaw obie', outcomes: [
        { w: 1, text: 'Siadają wygodniej. Jedna wyjmuje kanapkę i dzieli na pół.', fx: [{ t: 'passengers', n: 1 }] },
      ] },
      { label: 'Sfotografuj je razem', cost: { film: 1 }, outcomes: [
        { w: 1, text: 'Na zdjęciu jest tylko jedna postać i ma bardzo fachowe spojrzenie. Teraz pracuje dla ciebie.', fx: [{ t: 'worker', job: 'uczony' }] },
      ] },
    ],
  },
  {
    id: 'bagaze', title: 'Bagaże zostają', weight: 3, phase: 'black', minStation: 0, once: false,
    text: 'Ludzie zniknęli, ich bagaże nie. Pozostali pasażerowie starannie tego nie zauważają.',
    choices: [
      { label: 'Przeszukaj', outcomes: [
        { w: 5, text: 'Praktyczne rzeczy. Komuś już niepotrzebne.', fx: [IT('ubrania', 8), IT('pieniadze', 20)] },
        { w: 3, text: 'Zeszyt z wyliczeniem, kiedy to się stanie. Autor pomylił się o jeden dzień.', fx: [IT('kartki', 15), { t: 'echoes', n: 1 }] },
        { w: 2, text: 'W walizce coś się rusza.', fx: [{ t: 'spawnVermin', n: 3 }] },
      ] },
      { label: 'Odstaw pod ścianę', outcomes: [
        { w: 1, text: 'Pracownicy w albumie patrzą na ciebie trochę inaczej.', fx: [{ t: 'loyalty', n: 5 }] },
      ] },
    ],
  },
  {
    id: 'kartka_w_kieszeni', title: 'Kartka w kieszeni', weight: 2, phase: 'black', minStation: 3, once: false,
    text: 'Znajdujesz w kieszeni kartkę zapisaną twoim pismem. Napisano na niej: nie ufaj temu w zielonym szaliku.',
    choices: [
      { label: 'Przejrzyj album', outcomes: [
        { w: 1, text: 'Przyglądasz się każdemu po kolei. Oni przyglądają się tobie. Teraz wszyscy są ostrożniejsi.', fx: [{ t: 'buff', id: 'calm', dur: 45, mag: 0.5 }, { t: 'loyalty', n: -3 }] },
      ] },
      { label: 'Zjedz kartkę', outcomes: [
        { w: 1, text: 'Tak bywa bezpieczniej. Smakuje atramentem i jutrem.', fx: [{ t: 'echoes', n: 1 }] },
      ] },
    ],
  },
  {
    id: 'reka_w_ciemnosci', title: 'Ręka w ciemności', weight: 2, phase: 'black', minStation: 4, once: false,
    text: 'Gdy światło gaśnie, ktoś bierze cię za rękę i prowadzi. Ma bardzo zimne palce.',
    choices: [
      { label: 'Idź', outcomes: [
        { w: 5, text: 'Puszcza cię przy schowku, którego za dnia tu nie ma.', fx: [IT('zloto', 2), IT('plyty', 10)] },
        { w: 3, text: 'Na końcu czeka coś, co nie ma nazwy. Zabierasz to, nie patrząc.', fx: [IT('osobliwosci', 1)] },
        { w: 2, text: 'Puszcza, ale nie wszystko. Światło wraca, a ty liczysz.', fx: [{ t: 'limb' }] },
      ] },
      { label: 'Wyrwij rękę', outcomes: [
        { w: 1, text: 'Twoje zwierzę tuli się do ciebie i długo drży.', fx: [{ t: 'bond', n: 10 }] },
      ] },
    ],
  },
  {
    id: 'kat_wagonu', title: 'Pusty kąt', weight: 2, phase: 'black', minStation: 0, once: false,
    text: 'Twoje zwierzę stoi nieruchomo i wpatruje się w pusty kąt wagonu. Sierść ma zjeżoną.',
    choices: [
      { label: 'Uspokój je', outcomes: [
        { w: 1, text: 'Wreszcie się kładzie. Do końca postoju trzyma łapę na twoim bucie.', fx: [{ t: 'bond', n: 15 }] },
      ] },
      { label: 'Sprawdź ten kąt', outcomes: [
        { w: 3, text: 'Coś stamtąd wybiega, nie jedno.', fx: [{ t: 'spawnVermin', n: 4 }] },
        { w: 2, text: 'Pusto. Ale na ścianie ktoś wydrapał rachunki bardzo stare i bardzo dokładne.', fx: [{ t: 'echoes', n: 3 }] },
      ] },
    ],
  },
  {
    id: 'odmlodzona', title: 'Dwadzieścia lat mniej', weight: 2, phase: 'black', minStation: 2, once: false,
    text: 'Staruszka z czwartego rzędu ma nagle dwadzieścia lat i szeptem prosi, żeby nikomu tego nie mówić.',
    choices: [
      { label: 'Daj jej inne ubranie', cost: { ubrania: 2 }, outcomes: [
        { w: 1, text: 'Przebiera się w toalecie i wraca z cudzą młodością oraz dobrą pamięcią do twarzy.', fx: [{ t: 'loyalty', n: 6 }, { t: 'passengers', n: 1 }] },
      ] },
      { label: 'Zapisz obserwację', cost: { kartki: 3 }, outcomes: [
        { w: 1, text: 'Wiek, szalik, godzina. Ktoś na końcu wagonu notuje dokładnie to samo.', fx: [{ t: 'echoes', n: 3 }, { t: 'favor', n: 1 }] },
      ] },
    ],
  },
  {
    id: 'glosnik', title: 'Komunikat', weight: 2, phase: 'black', minStation: 0, once: false,
    text: 'Z głośnika, którego nie ma, dobiega spokojny głos: „Prosimy nie wychylać się poza siebie”.',
    choices: [
      { label: 'Posłuchaj się', outcomes: [
        { w: 1, text: 'Trzymasz się w środku. Znika tylko to, co musiało.', fx: [{ t: 'buff', id: 'calm', dur: 25, mag: 0.5 }] },
      ] },
      { label: 'Wychyl się', outcomes: [
        { w: 6, text: 'Przez chwilę widzisz wszystkie wagony naraz i kieszenie wszystkich pasażerów.', fx: [{ t: 'buff', id: 'loot', dur: 45, mag: 0.6 }] },
        { w: 1, text: 'Ktoś delikatnie zabiera to, co się wychyliło.', fx: [{ t: 'limb' }] },
      ] },
    ],
  },
  {
    id: 'wymiana_z_mroku', title: 'Oferta z ciemności', weight: 2, phase: 'black', minStation: 5, once: false,
    text: 'Z ciemności pada propozycja, rzeczowa, bez powitania: jeden pasażer za skrzynię części.',
    choices: [
      { label: 'Przyjmij', outcomes: [
        { w: 1, text: 'Ktoś wstaje, jakby usłyszał swoje nazwisko. Skrzynia ląduje na podłodze z miłym, ciężkim dźwiękiem.', fx: [{ t: 'passengers', n: -1 }, IT('czesci', 1), IT('gwozdzie', 30)] },
      ] },
      { label: 'Odmów', outcomes: [
        { w: 1, text: '„Szkoda”. Ten sam głos słychać potem w kilku innych wagonach. Twoi ludzie słyszeli, co mówisz.', fx: [{ t: 'loyalty', n: 5 }, { t: 'favor', n: -1 }] },
      ] },
    ],
  },

  /* ── KAŻDA FAZA ── */
  {
    id: 'sen', title: 'Krótki sen', weight: 2, phase: 'any', minStation: 0, once: false,
    text: 'Zasypiasz na chwilę z głową przy szybie. Śni ci się morze, którego nigdy nie widzisz.',
    choices: [
      { label: 'Śnij dalej', outcomes: [
        { w: 2, text: 'Budzisz się z ciałem wyspanym czasem, który nie jest twój.', fx: [{ t: 'buff', id: 'crit', dur: 40, mag: 0.08 }] },
        { w: 1, text: 'Ktoś cię obserwował przez cały sen. Masz o jedną rzecz mniej w kieszeni.', fx: [IT('pieniadze', -12)] },
      ] },
      { label: 'Zmuś się do pobudki', outcomes: [
        { w: 1, text: 'Morze ucieka szybciej niż powinno. Zostaje sól na wargach.', fx: [{ t: 'echoes', n: 1 }] },
      ] },
    ],
  },
  {
    id: 'moneta', title: 'Moneta na krawędzi', weight: 2, phase: 'any', minStation: 0, once: false,
    text: 'Na podłodze stoi moneta. Na krawędzi. Pociągiem rzuca, a ona ani drgnie.',
    choices: [
      { label: 'Podnieś', outcomes: [
        { w: 1, text: 'Pod monetą jest druga, leżąca zwyczajnie, i jeszcze kilka następnych.', fx: [IT('pieniadze', 15)] },
      ] },
      { label: 'Zostaw', outcomes: [
        { w: 1, text: 'Ktoś bardzo chciałby wiedzieć, jak to się skończy. Ktoś to zapamięta.', fx: [{ t: 'favor', n: 1 }] },
      ] },
    ],
  },
  {
    id: 'ranny_kruk', title: 'Ranny kruk', weight: 2, phase: 'any', minStation: 0, once: false,
    text: 'Kruk ze złamanym skrzydłem patrzy na ciebie z podłogi jednym okiem. Patrzy też trochę z wyrzutem.',
    choices: [
      { label: 'Dobij', outcomes: [
        { w: 1, text: 'Szybko. Niewiele tego mięsa, ale jest.', fx: [IT('mieso', 3)] },
      ] },
      { label: 'Opatrz skrzydło', cost: { kartki: 5 }, outcomes: [
        { w: 1, text: 'Twoje zwierzę nadzoruje całą operację. Kruk odlatuje przez zamknięte okno.', fx: [{ t: 'bond', n: 20 }] },
      ] },
    ],
  },
  {
    id: 'wzor_na_scianie', title: 'Wzór na ścianie', weight: 1, phase: 'any', minStation: 8, once: false,
    text: 'Ktoś zapisał całą ścianę drobnymi obliczeniami. Na końcu wychodzi liczba pięćset, podkreślona trzy razy.',
    choices: [
      { label: 'Pokaż uczonemu', needsJob: 'uczony', outcomes: [
        { w: 1, text: 'Uczony milczy długo, potem prosi o nowy ołówek. Coś z tego zostanie w tobie na zawsze.', fx: [{ t: 'echoes', n: 6 }] },
      ] },
      { label: 'Przepisz', cost: { kartki: 8 }, outcomes: [
        { w: 1, text: 'Nie rozumiesz ani słowa, ale twoja ręka nie myli się ani razu.', fx: [{ t: 'echoes', n: 3 }] },
      ] },
      { label: 'Zamaż', outcomes: [
        { w: 1, text: 'Pod spodem jest to samo, starsze.', fx: [{ t: 'favor', n: -1 }] },
      ] },
    ],
  },
  {
    id: 'zupa', title: 'Zupa z niczego', weight: 2, phase: 'any', minStation: 0, once: false,
    text: 'Między wagonami ktoś gotuje zupę na małym palniku. Pachnie niedzielą i bardzo cienko wygląda.',
    choices: [
      { label: 'Dorzuć mięsa', cost: { mieso: 5 }, outcomes: [
        { w: 1, text: 'Starcza dla całego wagonu. Pracownicy dostają najgrubsze porcje.', fx: [{ t: 'loyalty', n: 10 }] },
      ] },
      { label: 'Przyślij kucharza', needsJob: 'kucharz', outcomes: [
        { w: 1, text: 'Kucharz próbuje, krzywi się i bierze sprawy w swoje ręce. Jest lepiej i jest więcej.', fx: [{ t: 'loyalty', n: 12 }, IT('mieso', 3)] },
      ] },
      { label: 'Tylko powąchaj', outcomes: [
        { w: 1, text: 'Darmowa niedziela.', fx: [] },
      ] },
    ],
  },
  {
    id: 'szmer_albumu', title: 'Szmer w albumie', weight: 2, phase: 'any', minStation: 4, once: false,
    text: 'Album szeleści, kiedy na niego nie patrzysz. Gdy spojrzysz, wszystkie zdjęcia stoją na baczność.',
    choices: [
      { label: 'Porozmawiaj z nimi', outcomes: [
        { w: 1, text: 'Mówisz do fotografii. To nie jest najdziwniejsze, co się tu dzieje.', fx: [{ t: 'loyalty', n: 6 }] },
      ] },
      { label: 'Zamknij na gumkę', outcomes: [
        { w: 5, text: 'Szelest ustaje.', fx: [{ t: 'loyalty', n: -3 }] },
        { w: 1, text: 'Szelest ustaje. Jedna kieszonka jest pusta.', fx: [{ t: 'loseWorker' }] },
      ] },
    ],
  },
  {
    id: 'bojka', title: 'Bójka o miejsce', weight: 2, phase: 'any', minStation: 2, once: false,
    text: 'Dwóch pasażerów szarpie się o miejsce przy oknie, chociaż pół wagonu jest wolne.',
    choices: [
      { label: 'Rozdziel ich', outcomes: [
        { w: 3, text: 'Dostajesz łokciem, ale się uspokajają. Zostawiają kilka drobnych na zadośćuczynienie.', fx: [IT('pieniadze', 10), { t: 'loyalty', n: 3 }] },
        { w: 1, text: 'Jeden z nich jest silniejszy, niż wygląda. Ten drugi też. W tłoku ktoś wypada między wagony.', fx: [{ t: 'passengers', n: -2 }] },
      ] },
      { label: 'Przyjmij zakłady', outcomes: [
        { w: 1, text: 'Pół wagonu stawia. Bank zawsze wygrywa, a dziś bankiem jesteś ty.', fx: [IT('pieniadze', 30), { t: 'loyalty', n: -3 }] },
      ] },
    ],
  },
  {
    id: 'obchod', title: 'Prośba o obchód', weight: 1, phase: 'any', minStation: 4, once: false,
    text: 'Twój strażnik melduje, że chciałby obejść skład nocą. Potrzebuje tylko twojego przyzwolenia i jednej zapałki.',
    choices: [
      { label: 'Zgódź się', needsJob: 'straznik', outcomes: [
        { w: 1, text: 'Wraca nad ranem. Mało mówi, ale w albumie od razu jest spokojniej.', fx: [{ t: 'buff', id: 'calm', dur: 90, mag: 0.5 }, { t: 'loyalty', n: 5 }] },
      ] },
      { label: 'Trzymajcie się razem', outcomes: [
        { w: 1, text: 'Nikt nigdzie nie idzie. Czasem to najlepszy rozkaz.', fx: [] },
      ] },
    ],
  },
  {
    id: 'skrzynka', title: 'Skrzynka serwisowa', weight: 2, phase: 'any', minStation: 3, once: false,
    text: 'Pod podłogą znajdujesz zamkniętą skrzynkę serwisową. Zamek jest z innego stulecia niż kłódka.',
    choices: [
      { label: 'Daj to inżynierowi', needsJob: 'inzynier', outcomes: [
        { w: 1, text: 'Otwiera ją spinką do krawata i wyjmuje wszystko po kolei, z nabożeństwem.', fx: [IT('czesci', 1), IT('plyty', 10)] },
      ] },
      { label: 'Rozbij', outcomes: [
        { w: 5, text: 'Otwiera się, zanim zdążysz się zmęczyć. Trochę się pogięło.', fx: [IT('plyty', 8), IT('gwozdzie', 15)] },
        { w: 1, text: 'Rozbijasz też coś pod spodem. Podłoga jęczy.', fx: [IT('plyty', 12), { t: 'trainBreak' }] },
      ] },
      { label: 'Przykryj dywanikiem', outcomes: [
        { w: 1, text: 'Ktoś na pewno odnajdzie ją później.', fx: [] },
      ] },
    ],
  },
  {
    id: 'sloj', title: 'Słój na półce', weight: 1, phase: 'any', minStation: 10, once: false,
    text: 'Na półce stoi słój z etykietą: twoje imię, dziś, pismo starannie urzędowe. W środku coś pływa, całkiem zdrowe.',
    choices: [
      { label: 'Zabierz', cost: { kartki: 10 }, outcomes: [
        { w: 1, text: 'Etykietę przepisujesz na czystą. W księgowości światów wszystko się zgadza.', fx: [IT('organ', 1)] },
      ] },
      { label: 'Odstaw', outcomes: [
        { w: 1, text: 'Odstawiasz i przez jakiś czas oddychasz bardzo świadomie.', fx: [{ t: 'echoes', n: 2 }] },
      ] },
    ],
  },
  {
    id: 'drewniana_noga', title: 'Części ciała z demobilu', weight: 1, phase: 'any', minStation: 8, once: false,
    text: 'W schowku ktoś zostawił mosiężne przedramię. Palce drgają w rytm kół. Na metce napisano: po przeglądzie.',
    choices: [
      { label: 'Odkup od właściciela', cost: { pieniadze: 50 }, outcomes: [
        { w: 1, text: 'Właściciel podpisuje kwit drugą ręką.', fx: [IT('proteza', 1)] },
      ] },
      { label: 'Rozbierz na surowce', outcomes: [
        { w: 1, text: 'Sprężyny są pierwszorzędne. Palce jeszcze chwilę drgają w twoim worku.', fx: [IT('sprezyny', 12), IT('kable', 6)] },
      ] },
    ],
  },
  {
    id: 'bilet_z_data', title: 'Bilet z datą jutrzejszą', weight: 1, phase: 'any', minStation: 25, once: true,
    text: 'Z wymazanej rubryki twojego biletu wysuwa się drugi, cieniutki jak bibuła. Ktoś oczekuje za niego czegoś nie z tego świata.',
    choices: [
      { label: 'Zapłać osobliwością', cost: { osobliwosci: 1 }, outcomes: [
        { w: 1, text: 'Drugi bilet ma twoje miejsce i datę, która jeszcze nie nastąpiła. Trzymasz go bardzo ostrożnie.', fx: [IT('drugi_bilet', 1)] },
      ] },
      { label: 'Wsuń go z powrotem', outcomes: [
        { w: 1, text: 'Wchodzi z lekkim oporem. Ktoś to odnotowuje i zostawia ci mały rabat.', fx: [{ t: 'favor', n: 1 }] },
      ] },
    ],
  },
];

TTH.Omens = [
  { id: 'mgla', name: 'Podróż Mgieł', desc: 'Za oknami nic nie widać. Czarne stacje zabierają więcej, ale w wagonie łatwiej coś znaleźć.', mods: { vanish: 1, loot: 1.1 } },
  { id: 'uczta', name: 'Podróż Uczty', desc: 'Pod ławkami roi się od zwierząt, a mięso psuje się szybciej.', mods: { vermin: 1.5, spoil: 1.25 } },
  { id: 'glod', name: 'Podróż Głodu', desc: 'Zwierząt jest mało, za to demon chętniej przyjmuje mięso.', mods: { vermin: 0.7, meatAccept: 0.15 } },
  { id: 'tlok', name: 'Podróż Tłoku', desc: 'Na każdej stacji wsiada więcej osób i więcej ich znika.', mods: { board: 2, vanish: 1 } },
  { id: 'puste_lawki', name: 'Podróż Pustych Ławek', desc: 'Mało kto wsiada. Pozostawione rzeczy leżą na każdym kroku.', mods: { board: -1, loot: 1.25 } },
  { id: 'hazard', name: 'Podróż Hazardzisty', desc: 'Demon częściej chce grać. Ręce same trafiają w dobre miejsca.', mods: { gameChance: 0.15, crit: 0.03 } },
  { id: 'zima', name: 'Podróż Zimy', desc: 'Mięso długo wytrzymuje, ale pociąg z trudem nabiera prędkości.', mods: { spoil: 0.5, leg: 1.1 } },
  { id: 'pospiech', name: 'Podróż w Pośpiechu', desc: 'Stacje następują szybciej, a na szukanie zostaje mniej czasu.', mods: { leg: 0.8, loot: 0.9 } },
  { id: 'kontrolerzy', name: 'Podróż Kontrolerów', desc: 'Pasażerowie płacą rzetelnie. Demon woli dziś liczyć niż grać.', mods: { fare: 1.4, gameChance: -0.05 } },
  { id: 'czarne_okna', name: 'Podróż Czarnych Okien', desc: 'Czarne stacje są hojne i zabierają więcej.', mods: { blackLoot: 1.6, vanish: 1 } },
  { id: 'cisza', name: 'Podróż Ciszy', desc: 'Nikt nie wsiada chętnie, ale znikanie też ustało. Prawie.', mods: { vanish: -1, board: -1 } },
  { id: 'szostki', name: 'Podróż Szóstek', desc: 'Traf sprzyja rękom. Demon jest wybredny przy stole.', mods: { crit: 0.05, meatAccept: -0.1 } },
];
})();
