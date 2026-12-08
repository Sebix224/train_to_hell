# TRAIN TO HELL — projekt i kontrakt modułów

Gra przeglądarkowa bez zależności: vanilla JS (klasyczne skrypty, globalny namespace `TTH`), canvas + DOM, WebAudio.
`python build.py` skleja `src/` w jeden plik HTML. UI i teksty po polsku, identyfikatory w kodzie po angielsku/polsku bez znaków diakrytycznych.

## 1. Pętla gry

klik → stacja → cykl 5 stacji → **Podróż** (ukryta długość, 2–6 cykli, losowy omen) → **Pętla** (jedno podejście, kończy je śmierć) → **Pamięć** (Echa i ulepszenia stałe).

| Pozycja w cyklu | Stacja (zawsze ta kolejność) | id świata | Rodzaj |
|---|---|---|---|
| 1 | Zaułek Mosiężny | `mosiadz` | bezpieczna |
| 2 | Bezimienna | `czern1` | czarna |
| 3 | Szklane Ogrody | `szklo` | bezpieczna |
| 4 | Odwrotna | `czern2` | czarna |
| 5 | Stacja Kości | `kosci` | demon |

Stany (`run.phase`): `travel` → `stop` | `black` | `demon` → (po demonie, jeśli koniec podróży) `tunnel` → `travel`. Numer stacji jest absolutny (5, 10, 15… to demon).

Klik w wagon = rzut na tabelę łupów. Trafienie krytyczne ×5. Na podłodze biegają zwierzęta (klik = obrażenia, śmierć = mięso). Na postojach pojawiają się znaleziska do klikania.

## 2. Zasoby

- Złom: `kartki`, `gwozdzie`, `sprezyny`, `plyty`, `kable`
- Dla pasażerów: `ubrania`, `pieniadze`, `zloto`
- `film` (klisza, koszt zdjęcia), `mieso`, `osobliwosci` (tylko stacje 5, 10, 15…; waluta pomocników)
- Ratunkowe: `proteza`, `organ`, `czesci`, `drugi_bilet`
- Meta: Echa

## 3. Kluczowe systemy

- **Pasażerowie** — na miejscach w wagonie. Danina, bilety, potrzeby. Czarne stacje: znikają i pojawiają się, wygląd lekko się zmienia.
- ~~**Pracownicy**~~ (usunięte w 0.2: pracowników pociągu poza konduktorem nie ma, Albumu nie ma) — zdjęcie (1 klisza) zamyka osobę w Albumie jako małego pracownika. Zawód = umiejętność. Lojalność; utrzymanie; awans za Osobliwości.
- ~~**Zdrada** z Albumu~~ (usunięte w 0.2) — na czarnej stacji pracownik może zostać Podmieńcem (zmienia się mu wygląd względem zdjęcia). Gracz porównuje zdjęcie z obecnym wyglądem i demaskuje. Niezdemaskowany sprzedaje gracza przy demonie. Czujność (zwierzę, strażnik, lampy) obniża szansę.
- **Demon** — 2k6 = liczba pasażerów, od drugiej podróży mnożona przez głód demona (+0,7 za podróż). Czasem przyjmie mięso. Czasem gra zamiast daniny. Stawki: kończyna, element pociągu, wnętrzności, życie. Po przegranej można odratować stratę przedmiotem.
- **Zwierzę** — kot/pies/królik, trzy gałęzie: `collect`, `hunt`, `watch`. Punkty Więzi za głaskanie i karmienie; koszt poziomów rośnie wykładniczo.
- **Ciało** — `prawa_reka`, `lewa_reka`, `prawa_noga`, `lewa_noga`, `zoladek`, `watroba`, `pluco`. Stan: `ok` | `lost` | `proteza`.
- **Wiedza** — pełny temat opowieści demona daje stały perk. Komplet pięciu tematów pozwala zbudować Klucz do Kabiny i zagrać ostatnią grę (koniec części I).
- Dodatkowo: zadania, nagrody dzienne, nagrody offline, automatyzacja, wyzwania, omeny, dary tunelu, ulepszenia Pamięci.

## 4. Wspólne API

```js
TTH.rng.next()            // [0,1)
TTH.rng.int(a,b)          // całkowita, włącznie
TTH.rng.chance(p)         // bool
TTH.rng.pick(arr)
TTH.rng.shuffle(arr)      // zwraca nową tablicę
TTH.rng.weighted(arr, fn) // fn(el) => waga
TTH.bus.on(name, fn); TTH.bus.emit(name, payload)
```

Kolejność ładowania: `core/namespace, core/rng, data/*, core/state, core/systems, art/sprites, art/scene, art/audio, games/minigames, ui/ui, main`. Pliki definiują tylko `TTH.X = ...`, bez efektów ubocznych przy ładowaniu (bez dotykania DOM poza funkcjami `init`).

### Wygląd osoby (`look`)

```js
{ gender:'f'|'m', age:0|1|2 /*młody,dorosły,stary*/, skin:0-4, hair:0-6, hairStyle:0-5,
  top:0-7, topStyle:0-3, pants:0-5, hat:-1|0|1|2|3, glasses:0|1, beard:0|1 }
```

### Grafika — `src/js/art/sprites.js`, `scene.js`, `audio.js`

```js
TTH.Sprites.person(ctx, x, y, look, opts)   // opts: {silhouette, alpha, seated, frame}
TTH.Sprites.portrait(look, {size, faded})   // => <canvas>, popiersie
TTH.Sprites.item(itemId, size)              // => <canvas>; wszystkie id z §2 oraz 'echa'
TTH.Sprites.pet(kind, size, frame)          // 'cat'|'dog'|'rabbit' => <canvas>
TTH.Sprites.demon(size, mood)               // => <canvas>; mood: 'calm'|'grin'|'angry'
TTH.Sprites.body(bodyState, size)           // => <canvas> ludzik z brakami/protezami; bodyState = run.body

TTH.Scene.init(canvasEl, fxLayerEl)         // fxLayerEl: div nad canvasem na floatery DOM
TTH.Scene.frame(dtSec, view)                // rysuje; patrz view niżej
TTH.Scene.pick(cssX, cssY)                  // {type:'vermin'|'loot'|'need', id} | {type:'pet'} | {type:'car'}
TTH.Scene.hover(cssX, cssY)                 // id pasażera | null
TTH.Scene.toLogical(cssX, cssY)             // {x,y}
TTH.Scene.floater(x, y, text, kind)         // kind: 'item'|'crit'|'meat'|'bad'|'good'; x,y logiczne
TTH.Scene.burst(x, y, kind)                 // cząsteczki; kind jak wyżej
TTH.Scene.shake(mag)
TTH.Scene.flash(color, sec)
TTH.Scene.resize()

TTH.Audio.init()                // po pierwszym geście
TTH.Audio.sfx(name)             // click crit loot kill photo coin build levelup bad good dice card thunk demon black whistle door pet
TTH.Audio.ambient(kind)         // 'travel'|'stop'|'black'|'demon'|'tunnel'|'none'
TTH.Audio.setMuted(bool)
```

`view` (budowane przez `TTH.Systems.view()`; scena tylko czyta):

```js
{ phase:'travel'|'stop'|'black'|'demon'|'tunnel', stationKind:'safe'|'black'|'demon',
  worldId:'mosiadz'|'czern1'|'szklo'|'czern2'|'kosci',   // dla travel: świat, do którego jedziemy
  travelT: 0..1, dayT: 0..1 /*bardzo szybki cykl dnia i nocy w oknach*/, 
  blackout: 0..1, demon: 0..1 /*obecność demona*/, tension: 0..1,
  passengers:[{id, look, seat, need:bool, changedAt:number|0}],  // seat: 0..n, scena pokazuje tyle, ile ma miejsc
  vermin:[{id, kind:'szczur'|'gacek'|'wij'|'kruk'|'dzik', u, v, vx, hp, maxHp, hitT}],  // u,v 0..1 = pozycja w obszarze podłogi
  loot:[{id, item, u, v, ttl, maxTtl}],                                                  // u,v 0..1 = obszar wagonu/peronu
  pet:{kind, mood:'idle'|'happy'|'hunt'|'alert'} | null,
  dim:bool /*zepsute lampy*/, reduced:bool /*prefers-reduced-motion*/ }
```

Scena logicznie ma 480×270 px (pixel-art, skalowana CSS-em z `image-rendering: pixelated`). Bohaterem sceny jest przekrój wagonu z oknami, za którymi przesuwa się świat stacji i pędzą dni z nocami.

### Gry z demonem — `src/js/games/minigames.js`, `src/css/minigames.css`

```js
TTH.Minigames.list = [{id, name, desc}]     // id: 'dice','highlow','oczko','koperty','bilety'
TTH.Minigames.play(id, mountEl, ctx)        // => Promise<{win:boolean}>
ctx = { rng:TTH.rng, perks:{rerolls:int, peek:boolean, edge:0..0.4},
        stake:{kind:'limb'|'train'|'innards'|'life', label:'Prawa ręka'},
        say:(text)=>void, sfx:(name)=>void }
```

Cała logika i DOM gry w `mountEl`, klasy CSS z prefiksem `.mg-`. Bez `alert/confirm`. `peek` = gra ujawnia jedną informację. `edge` = uczciwie opisana przewaga (np. +1 do rzutu z prawdopodobieństwem `edge`). Bazowa szansa gracza przy dobrej grze: 42–66%.

### Treści — `src/js/data/story.js`, `events.js`, `people.js`

```js
TTH.Story = {
  intro:{pages:[string]}, loopWake:[string], tunnel:[string],
  topics:[{id, name, perkName, perkDesc}],   // ids: dziecinstwo, ukochana, przeszlosc, powstanie, demon (pięć bazowych), nauka, maszynista
  fragments:[{id, topic, order, gate:{minLoops:0, needTopics:[]}, lines:[string],
              reply:{prompt:string, options:[{text, favor:-1|0|1|2, answer:string}]}}],
  lines:{ greet:[], greetHurt:[], rollLow:[], rollMid:[], rollHigh:[], meatYes:[], meatNo:[], paid:[], shortPaid:[],
          gameInvite:[], win:[], lose:[], stake:{limb:[],train:[],innards:[],life:[]}, traitor:[], rescue:[], finalInvite:[] },
  black:{vanish:[], appear:[], changed:[], traitorHint:[]},
  death:{life:[string], tribute:[string]},
  ending:{pages:[{title, text}], teaser:[string]}
}
TTH.Events = [{ id, title, text, weight, phase:'travel'|'stop'|'black'|'any', minStation, once,
  choices:[{ label, cost:{item:n}?, needsJob:'lekarz'?, outcomes:[{w, text, fx:[{t, ...}]}] }] }]
// fx: {t:'item',id,n} {t:'passengers',n} {t:'loyalty',n} {t:'favor',n} {t:'bond',n} {t:'echoes',n}
//     {t:'limb'} {t:'trainBreak'} {t:'buff',id:'crit'|'loot'|'meat'|'vermin'|'calm',dur,mag}
//     {t:'worker',job} {t:'loseWorker'} {t:'spawnVermin',n}
TTH.Omens = [{id, name, desc, mods:{vanish,board,vermin,loot,leg,gameChance,meatAccept,fare,spoil,crit,blackLoot}}]
TTH.People = { f:[], m:[], surnames:[], otherworld:[], worlds:[{id,name,desc}], quirks:[], needLines:[] }
```

## 5. Tożsamość wizualna

Jeden świat, ciemny: nocny wagon. Panele wyglądają jak kartonikowe bilety kolejowe (jasny karton, tusz, perforacja, stemple) na butelkowozielonej ścianie. Stół demona to wytarte bordowe sukno.

```css
--sciana:#1c322d; --sciana-2:#14241f; --karton:#d8c8a4; --karton-2:#c2ae84; --tusz:#231d15;
--lampa:#f0b04a; --krew:#8e2320; --sukno:#3b1214; --sniedz:#6fae9c; --czern:#0b0d0c;
--font-gotyk:'Grenze Gotisch',Georgia,serif; --font-maszyna:'Courier Prime','Courier New',monospace; --font-dane:'Jersey 10','Courier New',monospace;
```

Paleta sceny pikselowej trzyma się tej samej gamy: zieleń wagonu, sodowy bursztyn lamp, krew. Świat za oknem dostaje własny akcent: mosiądz, zimne szkło, popiół.

## 6. Tajemnica (propozycja do części I)

Maszynista to inna wersja bohatera, z uniwersum, w którym dobę na zewnątrz wypełnia 500 godzin jazdy. W tamtym świecie był ukochaną osobą demona. Demon opowiada swoją historię temu jedynemu pasażerowi, który ma tamtą samą twarz. Część I kończy się otwarciem kabiny i rozpoznaniem. Zniszczenie pętli zostaje na część II.
