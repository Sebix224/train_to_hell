/* Narzędzia gracza (bez inżyniera), elementy pociągu (z inżynierem), rzemiosło, Pamięć. */
TTH.Gear = [
  { id: 'rekawice', name: 'Rękawice robocze', desc: '+1 do siły kliknięcia.', base: { gwozdzie: 12, kartki: 8 }, growth: 1.42, max: 80 },
  { id: 'wnyki', name: 'Ciężki but', desc: '+1 obrażeń zadawanych zwierzętom.', base: { gwozdzie: 18, kartki: 6 }, growth: 1.5, max: 40 },
  { id: 'lom', name: 'Łom', desc: '+1,5 pkt proc. szansy na krytyk.', base: { gwozdzie: 30, plyty: 4 }, growth: 1.55, max: 20 },
  { id: 'worek', name: 'Worek', desc: '+12% łupu.', base: { kartki: 24, ubrania: 3 }, growth: 1.5, max: 40 },
  { id: 'latarka', name: 'Latarka', desc: 'Rzadkie przedmioty trafiają się o 15% częściej.', base: { kable: 8, sprezyny: 6 }, growth: 1.65, max: 15 },
  { id: 'siatka', name: 'Siatka', desc: '+1 znalezisko na każdym postoju.', base: { sprezyny: 10, kable: 5 }, growth: 1.75, max: 10 },
  { id: 'album', name: 'Strony albumu', desc: '+1 miejsce na pracownika.', base: { kartki: 40, kable: 4 }, growth: 1.9, max: 9 },
];

TTH.TrainParts = [
  { id: 'siedzenia', name: 'Dodatkowe ławki', desc: '+3 miejsca dla pasażerów.', base: { plyty: 8, gwozdzie: 30 }, growth: 1.7, max: 6 },
  { id: 'lampy', name: 'Lampy', desc: 'Na czarnych stacjach znika mniej osób. +6 czujności.', base: { kable: 12, sprezyny: 6 }, growth: 1.7, max: 6 },
  { id: 'ogrzewanie', name: 'Ogrzewanie', desc: '+1 wsiadający na bezpiecznej stacji.', base: { plyty: 10, kable: 10 }, growth: 1.75, max: 6 },
  { id: 'hamulce', name: 'Hamulce', desc: '+2 s każdego postoju.', base: { sprezyny: 15, plyty: 6 }, growth: 1.7, max: 6 },
  { id: 'sprzegi', name: 'Sprzęgi', desc: 'Przejazd krótszy o 5%.', base: { sprezyny: 18, gwozdzie: 40 }, growth: 1.75, max: 6 },
  { id: 'chlodnia', name: 'Chłodnia', desc: 'Mięso psuje się o 30% wolniej.', base: { plyty: 12, kable: 14 }, growth: 1.8, max: 5 },
  { id: 'pulapki', name: 'Pułapki', desc: 'Co 20 s łapie zwierzę za poziom.', base: { sprezyny: 14, gwozdzie: 30, kartki: 20 }, growth: 1.8, max: 5 },
  { id: 'automat', name: 'Automat biletowy', desc: '+40% wpływów z biletów.', base: { kable: 16, plyty: 8, pieniadze: 40 }, growth: 1.8, max: 5 },
  { id: 'klucz', name: 'Klucz do kabiny', desc: 'Wymaga wiedzy o pięciu tematach i inżyniera na poziomie 2. Otwiera ostatnią grę.', base: { osobliwosci: 12, plyty: 60, sprezyny: 60, zloto: 12 }, growth: 1, max: 1, final: true },
];

TTH.Crafts = [
  { id: 'proteza', name: 'Proteza', cost: { sprezyny: 12, gwozdzie: 25, plyty: 6, kable: 4 }, medical: true },
  { id: 'organ', name: 'Organ w słoju', cost: { mieso: 18, kartki: 15, zloto: 1 }, medical: true },
  { id: 'czesci', name: 'Części zapasowe', cost: { plyty: 6, sprezyny: 8, kable: 4 } },
  { id: 'film', name: 'Klisza', cost: { kartki: 35, kable: 4, pieniadze: 15 } },
  { id: 'drugi_bilet', name: 'Drugi bilet', cost: { osobliwosci: 3, zloto: 5, kartki: 40 } },
];

TTH.MetaUpgrades = [
  { id: 'm_click', name: 'Pamięć mięśni', desc: '+15% siły kliknięcia.', base: 6, growth: 1.5, max: 20 },
  { id: 'm_crit', name: 'Szósty zmysł', desc: '+1 pkt proc. szansy na krytyk.', base: 10, growth: 1.65, max: 12 },
  { id: 'm_items', name: 'Stare kieszenie', desc: 'Na start +25 kartek i gwoździ, +6 sprężyn.', base: 5, growth: 1.45, max: 10 },
  { id: 'm_film', name: 'Zachowana klisza', desc: '+1 klisza na start.', base: 8, growth: 1.8, max: 5 },
  { id: 'm_pass', name: 'Znajome twarze', desc: '+2 pasażerów na start.', base: 6, growth: 1.55, max: 10 },
  { id: 'm_meat', name: 'Zapasy', desc: '+6 mięsa na start.', base: 6, growth: 1.55, max: 8 },
  { id: 'm_pet', name: 'Wierne zwierzę', desc: '+1 poziom w każdej gałęzi na start.', base: 15, growth: 1.85, max: 5 },
  { id: 'm_loyal', name: 'Dobre imię', desc: '+6 początkowej lojalności pracowników.', base: 10, growth: 1.65, max: 6 },
  { id: 'm_lead', name: 'Ołowiana kostka', desc: '−1 do każdego rzutu daniny.', base: 25, growth: 2.4, max: 2 },
  { id: 'm_offline', name: 'Boczny tor', desc: '+2 h limitu nagród offline i +5% ich wartości.', base: 12, growth: 1.65, max: 6 },
  { id: 'm_keep', name: 'Ulubiony portret', desc: 'Najlepszy pracownik przechodzi do kolejnej pętli.', base: 40, growth: 2.5, max: 3 },
  { id: 'm_ticket', name: 'Bilet w zapasie', desc: 'Każda pętla zaczyna się z Drugim biletem.', base: 70, growth: 3, max: 1 },
  { id: 'm_boon', name: 'Szerszy tunel', desc: '+1 dar do wyboru w tunelu.', base: 30, growth: 2.8, max: 2 },
  { id: 'a_loot', name: 'Automat: znaleziska', desc: 'Znaleziska zbierają się same.', base: 25, growth: 1, max: 1, auto: 'loot' },
  { id: 'a_pet', name: 'Automat: zwierzę', desc: 'Więź sama rozdziela się na najtańszą gałąź.', base: 20, growth: 1, max: 1, auto: 'pet' },
  { id: 'a_gear', name: 'Automat: narzędzia', desc: 'Najtańsze dostępne narzędzie kupuje się samo.', base: 35, growth: 1, max: 1, auto: 'gear' },
  { id: 'a_photo', name: 'Automat: zdjęcia', desc: 'Pierwszy fachowiec w wagonie trafia do Albumu sam, jeśli masz kliszę i miejsce.', base: 30, growth: 1, max: 1, auto: 'photo' },
  { id: 'a_tribute', name: 'Automat: danina', desc: 'Danina płaci się sama, najpierw mięsem, potem pasażerami bez fachu.', base: 20, growth: 1, max: 1, auto: 'tribute' },
];
