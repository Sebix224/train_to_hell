/* Przedmioty, tabele łupów, zawody, zwierzęta na podłodze. */
TTH.Items = {
  kartki: { name: 'Kartki', group: 'zlom', desc: 'Zapisane cudzym pismem. Idą na wszystko.' },
  gwozdzie: { name: 'Gwoździe', group: 'zlom', desc: 'Wyciągnięte z podłogi. Podłoga nie protestuje.' },
  sprezyny: { name: 'Sprężyny', group: 'zlom', desc: 'Z siedzeń, zegarów i protez poprzedników.' },
  plyty: { name: 'Płyty', group: 'zlom', desc: 'Blacha z wagonów, których już nie ma.' },
  kable: { name: 'Kable', group: 'zlom', desc: 'Prąd w tym pociągu pochodzi z innego świata.' },
  ubrania: { name: 'Ubrania', group: 'pasazer', desc: 'Pasażerowie o nie proszą. Pracownicy też.' },
  pieniadze: { name: 'Pieniądze', group: 'pasazer', desc: 'Waluty z pięciu światów. Tutaj kurs jest jeden.' },
  zloto: { name: 'Złoto', group: 'pasazer', desc: 'Kupuje lojalność szybciej niż dobre słowo.', rare: true, flat: true },
  film: { name: 'Klisza', group: 'specjalne', desc: 'Jedno zdjęcie, jeden mały pracownik.', rare: true, flat: true },
  mieso: { name: 'Mięso', group: 'specjalne', desc: 'Czasem zastępuje człowieka przy daninie. Psuje się.', flat: true },
  osobliwosci: { name: 'Osobliwości', group: 'specjalne', desc: 'Rzeczy, których nie ma w zwykłym świecie. Płacisz nimi pomocnikom.' },
  proteza: { name: 'Proteza', group: 'ratunek', desc: 'Ratuje kończynę tuż po przegranej albo zastępuje utraconą.' },
  organ: { name: 'Organ w słoju', group: 'ratunek', desc: 'Ratuje wnętrzności albo je zastępuje.' },
  czesci: { name: 'Części zapasowe', group: 'ratunek', desc: 'Ratują element pociągu albo naprawiają uszkodzenie.' },
  drugi_bilet: { name: 'Drugi bilet', group: 'ratunek', desc: 'Jedno życie więcej. Demon szanuje dokumenty.', rare: true },
};

TTH.ResourceBar = ['kartki', 'gwozdzie', 'sprezyny', 'plyty', 'kable', 'ubrania', 'pieniadze', 'zloto', 'film', 'mieso', 'osobliwosci'];

TTH.LootTables = {
  car: [
    { id: 'kartki', w: 28, min: 1, max: 2 },
    { id: 'gwozdzie', w: 28, min: 1, max: 3 },
    { id: 'pieniadze', w: 16, min: 1, max: 2 },
    { id: 'sprezyny', w: 11, min: 1, max: 1 },
    { id: 'kable', w: 7, min: 1, max: 1 },
    { id: 'plyty', w: 6, min: 1, max: 1 },
    { id: 'ubrania', w: 4, min: 1, max: 1 },
    { id: 'film', w: 0.7, min: 1, max: 1 },
    { id: 'zloto', w: 0.5, min: 1, max: 1 },
  ],
  mosiadz: [
    { id: 'sprezyny', w: 26, min: 1, max: 3 },
    { id: 'gwozdzie', w: 24, min: 2, max: 4 },
    { id: 'plyty', w: 18, min: 1, max: 2 },
    { id: 'kable', w: 14, min: 1, max: 2 },
    { id: 'kartki', w: 8, min: 1, max: 2 },
    { id: 'pieniadze', w: 8, min: 1, max: 3 },
    { id: 'film', w: 1.5, min: 1, max: 1 },
    { id: 'zloto', w: 0.8, min: 1, max: 1 },
  ],
  szklo: [
    { id: 'pieniadze', w: 26, min: 2, max: 4 },
    { id: 'ubrania', w: 24, min: 1, max: 2 },
    { id: 'kartki', w: 18, min: 1, max: 3 },
    { id: 'kable', w: 10, min: 1, max: 1 },
    { id: 'sprezyny', w: 8, min: 1, max: 1 },
    { id: 'zloto', w: 3, min: 1, max: 1 },
    { id: 'film', w: 2.5, min: 1, max: 1 },
  ],
  czern: [
    { id: 'kartki', w: 20, min: 2, max: 5 },
    { id: 'plyty', w: 12, min: 1, max: 2 },
    { id: 'ubrania', w: 12, min: 1, max: 2 },
    { id: 'kable', w: 12, min: 1, max: 2 },
    { id: 'mieso', w: 8, min: 1, max: 2 },
    { id: 'zloto', w: 6, min: 1, max: 1 },
    { id: 'film', w: 5, min: 1, max: 1 },
  ],
};

/* prod: jednostek na sekundę na poziomie 1; auto: rzuty na łupy na sekundę */
TTH.Jobs = {
  pomocnik: { name: 'Bez fachu', weight: 34, desc: 'Szpera po kątach, powoli, ale bez przerwy.', auto: 0.2 },
  zlomiarz: { name: 'Złomiarz', weight: 10, desc: 'Przeszukuje wagon za ciebie.', auto: 0.7 },
  mechanik: { name: 'Mechanik', weight: 8, desc: 'Daje sprężyny i gwoździe. Na postojach naprawia jedno uszkodzenie za części zapasowe.', prod: { sprezyny: 0.12, gwozdzie: 0.25 } },
  inzynier: { name: 'Inżynier', weight: 8, desc: 'Buduje elementy pociągu z przekazanych części. Każdy poziom obniża ich koszt o 5%.', prod: { plyty: 0.06, kable: 0.06 } },
  lekarz: { name: 'Lekarz', weight: 6, desc: 'Protezy i organy tanieją o 15% na poziom. Może przywrócić stan z protezy do pełnej sprawności.' },
  rzeznik: { name: 'Rzeźnik', weight: 7, desc: '+15% mięsa na poziom i własna, skromna dostawa.', prod: { mieso: 0.05 } },
  krawiec: { name: 'Krawiec', weight: 7, desc: 'Szyje ubrania.', prod: { ubrania: 0.12 } },
  konduktor: { name: 'Konduktor', weight: 6, desc: '+1 wsiadający na poziom i +25% wpływów z biletów.' },
  kieszonkowiec: { name: 'Kieszonkowiec', weight: 7, desc: 'Zawsze ma przy sobie cudze pieniądze. Zdradza chętniej.', prod: { pieniadze: 0.7 }, betray: 1.6 },
  hazardzista: { name: 'Hazardzista', weight: 4, desc: 'Daje przerzut w grach z demonem i +3% przewagi na poziom.' },
  straznik: { name: 'Strażnik', weight: 5, desc: '+10 czujności na poziom.', betray: 0.6 },
  uczony: { name: 'Uczony', weight: 4, desc: '+10% Ech na poziom i +1 do przychylności po każdej opowieści demona.' },
  fotograf: { name: 'Fotograf', weight: 4, desc: 'Wywołuje klisze. 20% szansy na poziom, że zdjęcie nic nie kosztuje.', prod: { film: 0.012 } },
  zlotnik: { name: 'Złotnik', weight: 3, desc: 'Wyciąga złoto z rzeczy, które wyglądały na zwykłe.', prod: { zloto: 0.016 } },
  kucharz: { name: 'Kucharz', weight: 5, desc: 'Mięso psuje się o 20% wolniej na poziom. Dwa poziomy obniżają cenę mięsa przy daninie.' },
};

TTH.Vermin = {
  szczur: { name: 'Szczur', hp: 3, meat: [1, 2], speed: 0.09, weight: 50 },
  gacek: { name: 'Gacek', hp: 2, meat: [1, 1], speed: 0.14, weight: 30 },
  wij: { name: 'Wij', hp: 5, meat: [2, 3], speed: 0.05, weight: 16 },
  kruk: { name: 'Kruk z Odwrotnej', hp: 8, meat: [3, 5], speed: 0.11, weight: 9 },
  dzik: { name: 'Dzik z tunelu', hp: 30, meat: [10, 16], speed: 0.05, weight: 2.5 },
};

TTH.BodyParts = {
  prawa_reka: { name: 'Prawa ręka', kind: 'limb', effect: 'Siła kliknięcia' },
  lewa_reka: { name: 'Lewa ręka', kind: 'limb', effect: 'Siła kliknięcia i krytyki' },
  prawa_noga: { name: 'Prawa noga', kind: 'limb', effect: 'Długość postoju' },
  lewa_noga: { name: 'Lewa noga', kind: 'limb', effect: 'Długość postoju' },
  zoladek: { name: 'Żołądek', kind: 'innards', effect: 'Psucie mięsa' },
  watroba: { name: 'Wątroba', kind: 'innards', effect: 'Ilość łupu' },
  pluco: { name: 'Płuco', kind: 'innards', effect: 'Długość przejazdu' },
};

TTH.PetSpecies = {
  cat: { name: 'Kot', bonus: 'watch', desc: 'Widzi to, czego nie widzisz. Zaczyna z poziomem Czujności.' },
  dog: { name: 'Pies', bonus: 'hunt', desc: 'Nie odpuszcza. Zaczyna z poziomem Polowania.' },
  rabbit: { name: 'Królik', bonus: 'collect', desc: 'Włazi wszędzie. Zaczyna z poziomem Zbierania.' },
};

TTH.PetBranches = {
  collect: { name: 'Zbieranie', desc: '+3% łupu i 0,2 samoczynnego szperania na sekundę za poziom.' },
  hunt: { name: 'Polowanie', desc: '+0,6 obrażeń na sekundę i +4% mięsa za poziom.' },
  watch: { name: 'Czujność', desc: '+5 czujności za poziom. Trudniej cię zdradzić.' },
};
