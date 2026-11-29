/* Zadania, dary tunelu, wyzwania, nagrody dzienne. */

/* Samouczek prowadzi przez pierwszą pętlę, potem losowane są zadania z puli. */
TTH.TutorialQuests = [
  { stat: 'clicks', n: 25, text: 'Kliknij wagon 25 razy i przeszukaj go', reward: { kartki: 25, gwozdzie: 25 } },
  { stat: 'kills', n: 3, text: 'Zabij 3 zwierzęta biegające po podłodze', reward: { mieso: 8 } },
  { stat: 'gearBought', n: 1, text: 'Kup narzędzie w Warsztacie', reward: { sprezyny: 12, kable: 6 } },
  { stat: 'photos', n: 1, text: 'Zrób zdjęcie pasażerowi z fachem (Wagon)', reward: { film: 1, pieniadze: 30 } },
  { stat: 'petLevels', n: 2, text: 'Rozwiń zwierzę o 2 poziomy', reward: { mieso: 12, kartki: 30 } },
  { stat: 'demonVisits', n: 1, text: 'Przeżyj spotkanie z demonem', reward: { film: 1, zloto: 2 } },
  { stat: 'builds', n: 1, text: 'Zbuduj element pociągu z inżynierem', reward: { plyty: 15, kable: 15 } },
];

TTH.QuestPool = [
  { stat: 'clicks', n: [60, 160], text: 'Przeszukaj wagon {n} razy', weight: 3 },
  { stat: 'kills', n: [8, 24], text: 'Zabij {n} zwierząt', weight: 3 },
  { stat: 'stations', n: [4, 9], text: 'Przejedź {n} stacji', weight: 3 },
  { stat: 'lootTaken', n: [6, 18], text: 'Zbierz {n} znalezisk', weight: 2 },
  { stat: 'photos', n: [1, 2], text: 'Zrób {n} zdjęcia', weight: 1 },
  { stat: 'needs', n: [1, 3], text: 'Spełnij {n} próśb pasażerów', weight: 2 },
  { stat: 'petLevels', n: [2, 5], text: 'Rozwiń zwierzę o {n} poziomy', weight: 2 },
  { stat: 'builds', n: [1, 2], text: 'Zbuduj {n} rzeczy w Warsztacie', weight: 1 },
  { stat: 'gamesWon', n: [1, 1], text: 'Wygraj grę z demonem', weight: 1 },
  { stat: 'meatTributes', n: [1, 1], text: 'Spłać daninę mięsem', weight: 1 },
  { stat: 'exposed', n: [1, 1], text: 'Zdemaskuj Podmieńca', weight: 0.5 },
];

TTH.QuestRewards = [
  { kartki: 40, gwozdzie: 40 },
  { sprezyny: 22, plyty: 10 },
  { kable: 18, plyty: 10 },
  { pieniadze: 60, ubrania: 6 },
  { mieso: 16 },
  { film: 1, kartki: 25 },
  { zloto: 2, pieniadze: 30 },
];

/* Dary wybierane w tunelu, działają do końca pętli */
TTH.Boons = [
  { id: 'b_click', name: 'Pewna ręka', desc: '+40% siły kliknięcia.', mods: { clickMul: 1.4 } },
  { id: 'b_meat', name: 'Głodny tunel', desc: '+30% mięsa.', mods: { meatMul: 1.3 } },
  { id: 'b_cap', name: 'Rozsunięty wagon', desc: '+8 miejsc dla pasażerów.', mods: { capacity: 8 } },
  { id: 'b_crit', name: 'Krzywe światło', desc: '+6 pkt proc. szansy na krytyk.', mods: { crit: 0.06 } },
  { id: 'b_dice', name: 'Krzywa kostka', desc: '−1 do każdego rzutu daniny.', mods: { diceMod: -1 } },
  { id: 'b_auto', name: 'Ręce z tunelu', desc: '+1 samoczynne szperanie na sekundę.', mods: { auto: 1 } },
  { id: 'b_osob', name: 'Rzecz z dna', desc: '+3 Osobliwości teraz.', fx: [{ t: 'item', id: 'osobliwosci', n: 3 }] },
  { id: 'b_film', name: 'Rolka klisz', desc: '+4 klisze teraz.', fx: [{ t: 'item', id: 'film', n: 4 }] },
  { id: 'b_rescue', name: 'Skrzynia sanitarna', desc: '+1 proteza, +1 organ, +2 części.', fx: [{ t: 'item', id: 'proteza', n: 1 }, { t: 'item', id: 'organ', n: 1 }, { t: 'item', id: 'czesci', n: 2 }] },
  { id: 'b_loyal', name: 'Wspólna trauma', desc: '+30 lojalności wszystkich pracowników.', fx: [{ t: 'loyalty', n: 30 }] },
  { id: 'b_pass', name: 'Nowa fala', desc: '+10 pasażerów teraz.', fx: [{ t: 'passengers', n: 10 }] },
  { id: 'b_bond', name: 'Bliskość', desc: '+60 Więzi teraz.', fx: [{ t: 'bond', n: 60 }] },
];

TTH.Challenges = [
  { id: 'c_nopet', name: 'Sam w wagonie', desc: 'Zaczynasz bez zwierzęcia.', goal: 20, flags: { noPet: true }, echoes: 60, perk: { click: 0.1 }, perkText: '+10% siły kliknięcia na stałe' },
  { id: 'c_3dice', name: 'Trzy kości', desc: 'Demon rzuca trzema kośćmi.', goal: 20, flags: { dice: 3 }, echoes: 70, perk: { echo: 0.1 }, perkText: '+10% Ech na stałe' },
  { id: 'c_post', name: 'Post', desc: 'Demon nigdy nie przyjmie mięsa.', goal: 20, flags: { noMeat: true }, echoes: 60, perk: { meat: 0.15 }, perkText: '+15% mięsa na stałe' },
  { id: 'c_reka', name: 'Jedna ręka', desc: 'Zaczynasz bez prawej ręki.', goal: 15, flags: { startLost: ['prawa_reka'] }, echoes: 50, perk: { crit: 0.02 }, perkText: '+2 pkt proc. krytyka na stałe' },
  { id: 'c_foto', name: 'Bez portretów', desc: 'Nie wolno robić zdjęć.', goal: 20, flags: { noPhotos: true }, echoes: 70, perk: { loot: 0.1 }, perkText: '+10% łupu na stałe' },
  { id: 'c_czern', name: 'Ciemna linia', desc: 'Każda bezpieczna stacja staje się czarna.', goal: 15, flags: { allBlack: true }, echoes: 80, perk: { vigil: 10 }, perkText: '+10 czujności na stałe' },
];

TTH.DailyRewards = [
  { kartki: 40, gwozdzie: 40 },
  { film: 1, pieniadze: 40 },
  { mieso: 14, sprezyny: 12 },
  { echoes: 6 },
  { film: 2, plyty: 12 },
  { osobliwosci: 1, zloto: 2 },
  { echoes: 18, proteza: 1 },
];
