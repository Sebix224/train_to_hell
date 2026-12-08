# Rozbudowa „Train to Hell” — kontrakt

Zasada nadrzędna: nic, co już działa, się nie zmienia. Nowe systemy siedzą w nowym autoloadzie `Ext` (`autoload/ext.gd`) i nowych danych (`data/expansion_rules.json`, `data/expansion_content.json`). Do `game.gd` trafiają tylko punktowe haki. Stan nowych systemów leży w `Game.run.x` i `Game.meta.x`; `Ext.ensure()` uzupełnia go także w starych zapisach.

## 1. Decyzje projektowe (rozstrzygnięte niejasności opisu)

- **Ekwipunek** to nowa zakładka. Odblokowuje się na stacji 3 pierwszej pętli albo po 60 kliknięciach i od tej chwili jest dostępny od startu każdej pętli (`meta.x.invSeen`). Ma sloty: każdy rodzaj przedmiotu zajmuje jeden, stos bez limitu. Na start jest 6 slotów, +2 za poziom „Większego bagażu”. Surowce z półki (kartki, gwoździe...) zostają, gdzie były. Łączenie: 6 kartek → notes, 8 notesów → książka, plus inne przepisy z §3.
- **Okno**: każde z 4 okien wagonu klika się w trakcie jazdy, żeby je otworzyć lub zamknąć. Na stacji zamyka się samo. Otwarte wpuszcza ptaki (klik = mięso) i liście (klik = przedmiot). Za oknem co jakiś czas nadciąga zagrożenie, widoczne w świecie za szybą i na wskaźniku w HUD (`threat` 0→1 przez 4–6 s). Gdy dojdzie do 1 przy otwartym oknie, jest atak (porwany pasażer, kradzież z ekwipunku albo zwierzęta w wagonie). Przy zamkniętym tylko łupnie w szybę. Noc i jazda na czarną stację podnoszą częstotliwość.
- **Bilety** to główna czynność: nad głowami pasażerów pojawiają się bilety do skasowania (klik). **Gapowicz** ma nad głową „?”. Klik otwiera jego historię, a gracz wybiera Przepuść albo Wyrzuć. Kłamcy mają w historii niespójność ze światem gry (np. kasa biletowa na czarnym przystanku, stacja, której nie ma na trasie). Po decyzji gra pokazuje prawdę.
- **Życie w wagonie** to incydenty: pijący (klik = zabierasz butelkę), kłótnia dwóch osób (klik = rozdzielasz) i dzieci biegające przejściem (klik w każde = siada). Zlekceważone incydenty eskalują i odbierają szacunek.
- **Szacunek** (0–100, start 30, w ramach pętli) rośnie za kasowanie, uspokajanie, trafne decyzje i rozmowy. Spada za zaniedbania, pomyłki i oddawanie ludzi demonowi. Daje: +bilety (×1+szacunek/200), szepty pasażerów o zdrajcach (od 40), +1 wsiadającego (od 60) i szybsze relacje.
- **Rozmowa**: z każdym pasażerem raz na stację. Pasażer mówi o swoim domu (odkrywa miejsce i jego żywioł w Atlasie), plotkuje, opowiada lore żywiołów albo zdradza zdrajcę. Ukryty zdrajca odpowiada wymijająco i to jest trop.
- **Punkty trasy (PT)** zbierane między wizytami u demona: klik +1, zabicie +2, bilet +5, incydent +8, ptak lub liść +3, rozmowa +4, trafny osąd gapowicza +10. Zerują się po każdym demonie i są mnożnikiem w grze kartami.
- **Brak ludzi przy daninie**: dochodzi opcja „Oddaj część pociągu” (spłaca 2). Gdy demon bierze część ciała (istniejąca opcja), z 25% szansy bierze **serce**. Każda oddana część zostawia **ubytek** z terminem do następnej stacji. Fiolka stazy zamraża ubytek na 6 stacji. Naukowiec (relacja!) buduje zamiennik w 1–2 stacje. Przegapiony termin: kończyna lub organ zostaje „Utracone” (jak dziś, można dać protezę), część pociągu przepada (poziom 0), serce oznacza śmierć (Drugiego biletu w 0.2 nie ma).
- **Nauka** (wersja 0.1; w 0.2 pracowników i Albumu nie ma, uczą sojusznicy): nowy zawód Biolog. Relacja `rel` 0–100 z pracownikami z Albumu rośnie przez rozmowę (raz na stację) i prezenty (notes +8, książka +20, herbata +5). Budowy wymagają progów relacji z biologiem, lekarzem i inżynierem.
- **Zdrajcy**: istniejący Podmieńcy w Albumie plus nowi **ukryci zdrajcy wśród pasażerów** (wpuszczony kłamca albo 10% nowo przybyłych na czarnej stacji). Szkodzą (kradną, wszczynają kłótnie). Oskarżenie trafne łapie zdrajcę, chybione kosztuje 8 szacunku. Złapanego można **związać** (1 sznur albo 3 kable) i trzymać dla demona, gdzie **liczy się za pół pasażera**, wsadzić do **więzienia** (do zbudowania po odblokowaniu w Pamięci; przesłuchania odsłaniają, kim są zdrajcy) albo puścić. Zdrajca nie jest pasażerem. Ukryty zdrajca oddany jako „pasażer” też liczy się za pół.
- **Karty**: każdy pasażer oddany demonowi staje się kartą w talii. Talia jest trwała, w `meta.x.deck`, maks. 40, przy przepełnieniu odpadają najstarsze. Karta ma imię, wygląd, wiek i miejsce pochodzenia, a z niego żywioł (7 frakcji: woda, ogień, ziemia, powietrze, błyskawica, lód, lawa). Frakcje są tylko lore i działają wyłącznie na kartach.
- **Gra kartami**: na etapie daniny, jeśli talia nie jest pusta, przycisk „Zagraj kartami”. Losuje się ręka 5 kart, gracz zagrywa najwyżej 2 (Echo daje dodatkową). Klik w kartę rzuca trzema rodzajami kości:
  - k6 → obrażenia = k6 × PT;
  - k9 → los, wg tabeli w §3 (6 = śmierć karty, 7 = szczęście...);
  - dwie małe kości o ściankach 11–99, czerwona odejmuje i niebieska dodaje wiek, a pierwsza działa ta, która poleciała dalej. Wiek ≤ 0 albo ≥ 120 usuwa kartę.

  Obrażenia zmniejszają głód: pula = danina × WARTOŚĆ, WARTOŚĆ = 1500 × głód demona (1 + 0,7 × (podróż − 1)). Po zagraniu danina = ceil(pozostała pula / WARTOŚĆ).
- **Pamięć (nowe ulepszenia)**: Zbieractwo (+10% łupu za poziom), Większy bagaż (sloty i ekwipunek od startu), Dłuższy postój (+2 s), Zwiedzanie (+2 znaleziska na postoju, +5% siły kliknięcia), Kręte tory (większy rozrzut czasu jazdy), Dźwignia tempa (suwak tempa jazdy: L1 0,8–1,25, L2 0,7–1,35, L3 0,6–1,5) i Więzienie (odblokowuje budowę). Fabuła i Echa przechodzą przez śmierć jak dotąd.
- **Nowe tematy fabuły**: „Wybraniec” (demon i gracz: dlaczego demon zaczął rozmawiać, dlaczego wybrał gracza; tylko aluzje) opowiada demon. „Zdrajcy” (poprzednicy i ludzie z innych światów, dawni sprzedawcy biletów, na których demon się wyżywał) odkrywa się wyłącznie w przesłuchaniach (`source: "prison"`). Bez perków i bez wpływu na finał.

## 2. Pliki i właściciele

| Plik | Właściciel |
|---|---|
| `EXPANSION.md`, `data/expansion_rules.json`, `autoload/ext.gd`, haki w `game.gd`/`data.gd`/`bus.gd`/`save.gd`, `tests/sim.gd`, `project.godot` | główny |
| `data/expansion_content.json` | TREŚĆ |
| `autoload/sprites.gd` (nowe ikony, `card()`), `scenes/train/*` | SCENA |
| `scenes/main.gd`, `scenes/ui/*`, `tests/ui_*` | UI |

Reguły z GODOT.md obowiązują: bez `class_name`, taby, liczby z JSON to float, dzielenie przez `float()`, id porównywane przez `==` albo słownik.

## 3. Dane mechaniczne (`Data.x`, z `expansion_rules.json`)

`Data.x.items[id] = {name, desc}`. Id: `notes, ksiazka, lisc, herbata, szklo, fiolka, plyn, fiolka_stazy, sznur, butelka`.
`Data.x.recipes = [{id, name, in: {id: n}, out: {id: n}, needs: {job, rel}?}]`. `in` może zawierać surowce z półki (`kartki`, `kable`...) i przedmioty ekwipunku.
`Data.x.factions = [{id, name, color}]`: woda, ogien, ziemia, powietrze, blyskawica, lod, lawa.
`Data.x.fate = [{face 1..9, id, name, desc}]`, `Data.x.abilities[faction] = {name, desc}`.
`Data.x.builds = [{id, name, target: limb|innards|heart|train, needs: {job: rel}, cost, stations}]`.
Doklejane do istniejących zbiorów przy wczytaniu: `Data.meta_upgrades` (+7 id `x_*`), `Data.train_parts` (+`wiezienie`, z polem `needsMeta`), `Data.jobs` (+`biolog`), `Data.story.topics` i `fragments` (z treści).

## 4. Treść (`Data.x.c`, z `expansion_content.json`, pisze TREŚĆ)

```
places: [{id, name, type: "wies"|"miasto", faction, where}]        # 140 wsi + 76 miast
factionLore: {faction: [string]}                                    # ≥6 na żywioł
talk: {chatter: [string], home: [string z {place} {where}], rumor: [string z {name}], rumorVague: [string],
       evasive: [string], worker: {biolog|lekarz|inzynier|other: [string]}}
stowaways: [{id, story, honest: bool, truth: string}]               # ≥40, połowa kłamców
incidents: {drunk: [], drunkTaken: [], fight: [], fightStopped: [], kids: [], kidsSat: [], ignored: []}
window: {open: [], bird: [], leaves: [], threat: {świat: [string]}, attack: [], thud: []}
tickets: {punch: [], fare: []}
traitor: {caught: [], accuseWrong: [], interrogate: [string]}       # przesłuchania po kolei
cards: {invite: [], hit: [], death: [], luck: [], end: []}
story: {topics: [{id, name, perkName: "", perkDesc: ""}], fragments: [jak Data.story.fragments; "zdrajcy" z source: "prison"]}
```

## 5. Stan

`run.x`: `respect, inv{id:n}, invOpen, pt, window{open, threat, threatOn, threatWorld, attackT, cool}, flyers[{id, kind: bird|leaf, u, w, vx, vy, ttl}], kids[{id, u, vx, sat, t}], incidents[{id, kind: drunk|fight|kids, pids[], t, maxT}], caught[{id, name, look, from: worker|passenger}], bound[...], prison[{..., asked}], deficits{key: {part, kind: body|heart|train, state: open|stasis, due, until, build{id, left}?}}, heart: ok|deficit|stasis|mech, tempo, cardsPlayed, cardFree, hand[], lastCard, talked{pid: station}`.
Pasażer: `home` (id miejsca), `ticket` (bool), `stow` (id historii albo null), `traitor` (bool, ukryty), `drunk`, `fight` (id incydentu albo 0). Pracownik: `rel`, `talked` (stacja).
`meta.x`: `deck[{cid, name, look, age, home, faction, poison}], places{id: true}, invSeen, asked` (liczba przesłuchań).

## 6. API `Ext` (logika, pisze główny)

```
ensure()                                  # uzupełnia run.x/meta.x; wołane przez Game
inv_unlocked() -> bool, inv_slots() -> int, inv_count(id) -> float, has_slot_for(id) -> bool
recipes() -> Array[{def, ok, why}], combine(rid) -> bool
gift(wid, item) -> bool                    # notes | ksiazka | herbata
use_herbata_on(incident_id) -> bool
toggle_window(i := -1), window() -> {open, threat, warn}
click_flyer(id, x, y), punch(pid, x, y)
stow_story(pid) -> Dictionary, judge(pid, let_pass: bool) -> {honest, truth, text}
click_incident(id, x, y), click_kid(id, x, y)
talk(pid) -> {text, kind, place?, faction?}, talk_worker(wid) -> {text, rel}, can_talk(pid) -> bool
accuse(pid) -> bool
caught() -> Array, decide(id, what: "bind"|"prison"|"free") -> bool, bind_cost_ok() -> bool
prison_cap() -> int, interrogate(id) -> {text, frag?}, bound_count() -> int
deficits() -> Array, stabilize(key) -> bool, builds_for(key) -> Array[{def, ok, why}], start_build(key, bid) -> bool
tempo_range() -> Vector2 (0,0 gdy zablokowane), set_tempo(v)
deck() -> Array, cards_available() -> bool, hand() -> Array, play_card(cid) -> Dictionary (§7), cards_left() -> int
places_known() -> Array, faction_of(place_id) -> String
```
Demon (przez `Game.demon_act`): `tribute:cards` → etap `cards`; `cards:done` → powrót do `tribute` (albo dalej, gdy danina = 0); `tribute:pay` przyjmuje też `{bound: n}`; `shortage:train` oddaje element pociągu.

## 7. Wynik `play_card`

```
{cid, name, faction, ability, d6, d6Raw, d9, fate: {face, id, name, desc}, small: [{color: "red"|"blue", val, dist}],
 first: "red"|"blue", ageBefore, ageAfter, pt, mult, dmg, needBefore, needAfter, died: bool, why: String, extra: bool, lines: [string]}
```

## 8. Widok (dokładane do `Game.view()`)

Pasażer w `view.passengers`: `ticket, stow, drunk, fight` (bool), `traitorHint` (bool, gdy zwierzę warczy).
`view.x = {window: {open, threat, threatWorld, attack}, flyers: [...], kids: [...], respect, pt}`.
`u` to 0..1 w poziomie podłogi/przejścia (jak vermin), `w` to 0..1 w pionie, od górnej krawędzi okien (0) do podłogi (1).

## 9. Kliknięcia sceny (rozszerzenie `StageView.clicked`)

Nowe `hit.type`: `ticket, stow, drunk, fight` (id = pid), `kid` (id), `flyer` (id), `window` (id = numer okna 0..3). Kolejność wyboru: kid, flyer, drunk/fight, ticket, stow, need, vermin, loot, pet, window, car. UI mapuje je na `Ext.*`. Klik w `stow` otwiera nakładkę z historią.

## 10. Sygnał

`Bus.x_event(kind: String, info: Dictionary)`, gdzie kind ∈ `unlock` {what}, `stow` {pid}, `talk` {pid, text}, `caught` {id, name}, `window` {event: open|close|threat|attack|thud|bird|leaves, text}, `deficit` {key, event: new|stasis|built|expired, text}, `card` {wynik §7}, `respect` {delta}, `judge` {honest, text}, `interrogate` {text}, `lore` {topic}.
Floatery dla przedmiotów ekwipunku: `Bus.gain` z `item` ∈ `Data.x.items`. StageView musi brać nazwę z `Data.x.items`, gdy nie ma jej w `Data.items`.
