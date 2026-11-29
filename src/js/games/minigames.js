/* Gry z demonem. Logika (Models) jest oddzielona od DOM, żeby dało się ją sprawdzać symulacją (simulate). */
TTH.Minigames = (function () {
  'use strict';

  /* ------------------------------------------------------------------ */
  /* Karty                                                               */
  /* ------------------------------------------------------------------ */
  const SUITS = [
    { sym: '♠', name: 'pik', red: false },
    { sym: '♥', name: 'kier', red: true },
    { sym: '♦', name: 'karo', red: true },
    { sym: '♣', name: 'trefl', red: false },
  ];
  const RANK_SHORT = { 11: 'W', 12: 'D', 13: 'K', 14: 'A' };
  const RANK_NAME = {
    2: 'dwójka', 3: 'trójka', 4: 'czwórka', 5: 'piątka', 6: 'szóstka', 7: 'siódemka', 8: 'ósemka',
    9: 'dziewiątka', 10: 'dziesiątka', 11: 'walet', 12: 'dama', 13: 'król', 14: 'as',
  };
  const isFigure = (c) => c.r >= 11;
  const rankShort = (c) => RANK_SHORT[c.r] || String(c.r);
  const cardName = (c) => RANK_NAME[c.r] + ' ' + SUITS[c.s].name;

  function makeDeck(rng) {
    const out = [];
    for (let s = 0; s < 4; s++) for (let r = 2; r <= 14; r++) out.push({ r, s });
    return rng.shuffle(out);
  }

  function cardValue(c) {
    if (c.r === 14) return 11;
    return c.r >= 11 ? 10 : c.r;
  }

  function handInfo(hand) {
    let total = 0;
    let aces = 0;
    for (const c of hand) {
      total += cardValue(c);
      if (c.r === 14) aces++;
    }
    while (total > 21 && aces > 0) {
      total -= 10;
      aces--;
    }
    return { total, soft: aces > 0 };
  }
  const handTotal = (hand) => handInfo(hand).total;

  /* ------------------------------------------------------------------ */
  /* Logika gier                                                         */
  /* ------------------------------------------------------------------ */
  const Models = {
    dice(rng, perks) {
      const d6 = () => rng.int(1, 6);
      const m = {
        rerolls: perks.rerolls,
        round: 0,
        me: [1, 1],
        demon: [1, 1],
        bonus: 0,
        rollMe() {
          m.me = [d6(), d6()];
          m.bonus = rng.chance(perks.edge) ? 1 : 0;
        },
        throwAll() {
          m.round++;
          m.demon = [d6(), d6()];
          m.rollMe();
        },
        reroll() {
          m.rerolls--;
          m.rollMe();
        },
        meSum: () => m.me[0] + m.me[1] + m.bonus,
        demonSum: () => m.demon[0] + m.demon[1],
        outcome() {
          const a = m.meSum();
          const b = m.demonSum();
          if (a === b) return 'tie';
          return a > b ? 'win' : 'lose';
        },
      };
      return m;
    },

    highlow(rng, perks) {
      const deck = makeDeck(rng);
      const m = {
        deck,
        need: 3,
        streak: 0,
        saved: false,
        peekLeft: perks.peek ? 1 : 0,
        peekInfo: null,
        /* Cztery karty do wyboru: bez tego najlepsza strategia daje tylko ok. 39%. */
        offer: [deck.pop(), deck.pop(), deck.pop(), deck.pop()],
        current: null,
        choose(i) {
          m.current = m.offer[i];
        },
        usePeek() {
          m.peekLeft--;
          const next = deck[deck.length - 1];
          m.peekInfo = { figure: isFigure(next), red: SUITS[next.s].red };
          return m.peekInfo;
        },
        guess(dir) {
          const prev = m.current;
          const next = deck.pop();
          const tie = next.r === prev.r;
          const correct = dir === 'up' ? next.r > prev.r : next.r < prev.r;
          let res;
          if (correct || (tie && perks.edge > 0)) {
            res = 'ok';
            m.streak++;
          } else if (!m.saved && rng.chance(perks.edge)) {
            m.saved = true;
            res = 'saved';
          } else {
            res = 'bad';
          }
          m.current = next;
          m.peekInfo = null;
          return { res, prev, next, tie, win: m.streak >= m.need, done: res === 'bad' || m.streak >= m.need };
        },
      };
      return m;
    },

    oczko(rng, perks) {
      const deck = makeDeck(rng);
      const m = {
        me: [deck.pop(), deck.pop()],
        demon: [deck.pop(), deck.pop()],
        rerolls: perks.rerolls,
        drew: 0,
        hit() {
          const card = deck.pop();
          m.me.push(card);
          m.drew++;
          if (handTotal(m.me) > 21) {
            if (rng.chance(perks.edge)) {
              m.me.pop();
              m.drew--;
              return { card, undone: true };
            }
            return { card, bust: true };
          }
          return { card };
        },
        canHit: () => deck.length > 0,
        canDiscard: () => m.rerolls > 0 && m.drew > 0,
        discard() {
          m.rerolls--;
          m.drew--;
          return m.me.pop();
        },
        demonDraw() {
          if (handTotal(m.demon) >= 17 || deck.length === 0) return null;
          const c = deck.pop();
          m.demon.push(c);
          return c;
        },
        win() {
          const a = handTotal(m.me);
          const b = handTotal(m.demon);
          if (a > 21) return false;
          if (b > 21) return true;
          return a > b;
        },
      };
      return m;
    },

    koperty(rng, perks) {
      const fatal = rng.int(0, 5);
      const safeOptions = [0, 1, 2, 3, 4, 5].filter((i) => i !== fatal);
      const m = {
        fatal,
        opened: [false, false, false, false, false, false],
        passes: 1 + perks.rerolls,
        edgeUsed: false,
        safe: perks.peek ? rng.pick(safeOptions) : -1,
        unopened() {
          return m.opened.map((o, i) => (o ? -1 : i)).filter((i) => i >= 0);
        },
        open(i, who) {
          m.opened[i] = true;
          if (i !== m.fatal) return 'empty';
          const rest = m.unopened();
          if (who === 'me' && !m.edgeUsed) {
            m.edgeUsed = true;
            if (rest.length > 0 && rng.chance(perks.edge)) {
              m.fatal = rng.pick(rest);
              return 'dodged';
            }
          }
          return 'fatal';
        },
        demonPick() {
          return rng.pick(m.unopened());
        },
      };
      return m;
    },

    bilety(rng, perks) {
      const all = [0, 1, 2];
      const winning = rng.int(0, 2);
      const m = {
        winning,
        picked: -1,
        shown: -1,
        final: -1,
        peeked: perks.peek ? rng.pick(all.filter((i) => i !== winning)) : -1,
        pick(i) {
          m.picked = i;
          /* Znany pusty bilet demon odsłania zawsze jako pierwszy, żeby wybór odsłony nic nie zdradzał. */
          if (m.peeked >= 0 && m.peeked !== i) {
            m.shown = m.peeked;
          } else {
            m.shown = rng.pick(all.filter((x) => x !== i && x !== winning));
          }
        },
        finish(swap) {
          m.final = swap ? all.find((x) => x !== m.picked && x !== m.shown) : m.picked;
          const hit = m.final === winning;
          if (!hit && rng.chance(perks.edge)) return { win: true, flipped: true };
          return { win: hit, flipped: false };
        },
      };
      return m;
    },
  };

  /* ------------------------------------------------------------------ */
  /* Boty do symulacji szans                                             */
  /* ------------------------------------------------------------------ */
  const Bots = {
    dice(rng, perks) {
      const m = Models.dice(rng, perks);
      for (;;) {
        m.throwAll();
        while (m.outcome() === 'lose' && m.rerolls > 0) m.reroll();
        const o = m.outcome();
        if (o !== 'tie') return o === 'win';
      }
    },

    highlow(rng, perks) {
      const m = Models.highlow(rng, perks);
      const odds = (cur, deck) => {
        let up = 0;
        let down = 0;
        for (const c of deck) {
          if (c.r > cur.r) up++;
          else if (c.r < cur.r) down++;
        }
        return { up, down };
      };
      const scores = m.offer.map((c) => {
        const o = odds(c, m.deck);
        return Math.max(o.up, o.down);
      });
      m.choose(scores.indexOf(Math.max.apply(null, scores)));
      for (;;) {
        let deck = m.deck;
        let o = odds(m.current, deck);
        if (m.peekLeft > 0 && Math.min(o.up, o.down) / deck.length > 0.25) {
          const info = m.usePeek();
          deck = deck.filter((c) => isFigure(c) === info.figure);
          o = odds(m.current, deck);
        }
        const r = m.guess(o.up >= o.down ? 'up' : 'down');
        if (r.done) return r.win;
      }
    },

    oczko(rng, perks) {
      const m = Models.oczko(rng, perks);
      const up = cardValue(m.demon[0]);
      const shouldHit = () => {
        const info = handInfo(m.me);
        if (perks.peek) {
          const d = handTotal(m.demon);
          if (d >= 17) return info.total <= d;
        }
        if (info.soft) return info.total < 18 || (info.total === 18 && up >= 9);
        if (info.total <= 11) return true;
        if (info.total === 12) return up < 4 || up >= 7;
        if (info.total <= 16) return up >= 7;
        return false;
      };
      while (shouldHit()) {
        const r = m.hit();
        if (r.bust) {
          if (m.canDiscard()) m.discard();
          else return false;
          break;
        }
      }
      while (m.demonDraw());
      return m.win();
    },

    koperty(rng, perks) {
      const m = Models.koperty(rng, perks);
      const demonOpen = () => m.open(m.demonPick(), 'demon') === 'fatal';
      for (;;) {
        if (m.passes > 0) {
          m.passes--;
          if (demonOpen() || demonOpen()) return true;
          continue;
        }
        const free = m.unopened();
        const choice = m.safe >= 0 && free.includes(m.safe) ? m.safe : rng.pick(free);
        if (m.open(choice, 'me') === 'fatal') return false;
        if (demonOpen()) return true;
      }
    },

    bilety(rng, perks) {
      const m = Models.bilety(rng, perks);
      m.pick(m.peeked >= 0 ? m.peeked : 0);
      return m.finish(true).win;
    },
  };

  function normPerks(p) {
    p = p || {};
    return { rerolls: p.rerolls | 0, peek: !!p.peek, edge: +p.edge || 0 };
  }

  function simulate(id, n, perks, rng) {
    const r = rng || TTH.rng;
    const p = normPerks(perks);
    let wins = 0;
    for (let i = 0; i < n; i++) if (Bots[id](r, p)) wins++;
    return wins / n;
  }

  /* ------------------------------------------------------------------ */
  /* Opisy gier                                                          */
  /* ------------------------------------------------------------------ */
  const pct = (x) => Math.round(x * 100) + '%';

  const META = {
    dice: {
      name: 'Pojedynek kości',
      desc: 'Dwie kości na głowę. Wyższa suma zabiera wszystko.',
      rule: () => 'Każdy rzuca dwiema kośćmi, wyższa suma wygrywa, remis to dogrywka.',
      perks: (p) => [
        p.rerolls > 0 && 'Przerzuty: ' + p.rerolls + '. Możesz przerzucić swoje kości po zobaczeniu wyniku.',
        p.edge > 0 && 'Przewaga ' + pct(p.edge) + ': tyle wynosi szansa na +1 do twojej sumy przy każdym rzucie.',
      ],
    },
    highlow: {
      name: 'Wyżej, niżej',
      desc: 'Trzy trafienia z rzędu przeciw talii.',
      rule: (p) =>
        'Zgadnij, czy następna karta będzie wyższa, trzy trafienia z rzędu wygrywają, as jest najwyższy, ' +
        (p.edge > 0 ? 'a równa wartość liczy się na twoją korzyść.' : 'a równa wartość oznacza przegraną.'),
      perks: (p) => [
        p.peek && 'Podgląd: raz sprawdzisz, czy następna karta jest figurą, i poznasz jej kolor.',
        p.edge > 0 && 'Przewaga ' + pct(p.edge) + ': tyle wynosi szansa, że jedna błędna odpowiedź w partii ci się upiecze.',
      ],
    },
    oczko: {
      name: 'Oczko',
      desc: 'Dobierasz do dwudziestu jeden. Remis należy do demona.',
      rule: () => 'Zbliż się do 21 i nie przekrocz, as to 1 lub 11, demon dobiera do 17, a remis należy do niego.',
      perks: (p) => [
        p.peek && 'Podgląd: widzisz zakrytą kartę demona.',
        p.rerolls > 0 && 'Odrzucenia: ' + p.rerolls + '. Możesz wyrzucić ostatnio dobraną kartę.',
        p.edge > 0 && 'Przewaga ' + pct(p.edge) + ': tyle wynosi szansa, że przy przebiciu ostatnia karta się cofnie.',
      ],
    },
    koperty: {
      name: 'Sześć kopert',
      desc: 'W jednej jest twoje imię. Otwieracie na zmianę.',
      rule: () => 'Otwieracie koperty na zmianę, a kto otworzy tę z twoim imieniem, przegrywa.',
      perks: (p) => [
        p.rerolls > 0 && 'Dodatkowe przekazania ruchu: ' + p.rerolls + '.',
        p.peek && 'Podgląd: jedna koperta jest oznaczona jako bezpieczna.',
        p.edge > 0 && 'Przewaga ' + pct(p.edge) + ': tyle wynosi szansa, że twoja pierwsza fatalna koperta okaże się pusta.',
      ],
    },
    bilety: {
      name: 'Trzy bilety',
      desc: 'Dwa puste, jeden ważny. Demon proponuje zamianę.',
      rule: () => 'Wybierz bilet, demon odsłoni pusty i zaproponuje zamianę, a wygrywa tylko bilet ważny.',
      perks: (p) => [
        p.peek && 'Podgląd: przed wyborem wiesz, który jeden bilet jest pusty.',
        p.edge > 0 && 'Przewaga ' + pct(p.edge) + ': tyle wynosi szansa, że przegrany bilet jednak wygra.',
      ],
    },
  };

  /* ------------------------------------------------------------------ */
  /* Pomocnicze DOM                                                      */
  /* ------------------------------------------------------------------ */
  const reduced = () =>
    !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  const wait = (ms) => new Promise((r) => setTimeout(r, reduced() ? Math.min(ms, 120) : ms));

  function h(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
  }

  function normCtx(raw) {
    raw = raw || {};
    const noop = function () {};
    return {
      rng: raw.rng || TTH.rng,
      perks: normPerks(raw.perks),
      stake: raw.stake || { kind: 'limb', label: 'Nieznana' },
      say: raw.say || noop,
      sfx: raw.sfx || noop,
    };
  }

  function makeShell(mount, ctx, id, done) {
    const def = META[id];
    mount.textContent = '';

    const root = h('section', 'mg-root mg-g-' + id);
    root.setAttribute('aria-label', def.name);

    const head = h('header', 'mg-head');
    head.append(h('h3', 'mg-title', def.name));
    const stake = h('div', 'mg-stake');
    stake.dataset.kind = ctx.stake.kind;
    stake.append(h('span', 'mg-stake-cap', 'Stawka'), h('strong', 'mg-stake-val', ctx.stake.label));
    head.append(stake);

    const rule = h('p', 'mg-rule', def.rule(ctx.perks));
    root.append(head, rule);

    const notes = def.perks(ctx.perks).filter(Boolean);
    if (notes.length) {
      const list = h('ul', 'mg-perks');
      notes.forEach((t) => list.append(h('li', null, t)));
      root.append(list);
    }

    const table = h('div', 'mg-table');
    const status = h('p', 'mg-status');
    status.setAttribute('aria-live', 'polite');
    const actions = h('div', 'mg-actions');
    root.append(table, status, actions);
    mount.append(root);

    const ui = {
      root,
      table,
      setStatus(text) {
        status.textContent = text || '';
      },
      setActions(list) {
        actions.textContent = '';
        let first = null;
        (list || []).forEach((a) => {
          const b = h('button', 'mg-btn' + (a.ghost ? ' mg-btn--ghost' : ''), a.label);
          b.type = 'button';
          b.addEventListener('click', () => {
            actions.textContent = '';
            a.fn();
          });
          actions.append(b);
          if (!first) first = b;
        });
        if (first) first.focus({ preventScroll: true });
      },
      end(win, detail) {
        const box = h('div', 'mg-result ' + (win ? 'is-win' : 'is-lose'));
        box.append(
          h('strong', 'mg-result-head', win ? 'Wygrana' : 'Przegrana'),
          h('span', 'mg-result-text', (win ? 'Stawka zostaje przy tobie: ' : 'Demon zabiera stawkę: ') + ctx.stake.label + '.')
        );
        if (detail) box.append(h('span', 'mg-result-detail', detail));
        root.insertBefore(box, actions);
        status.textContent = '';
        ctx.sfx(win ? 'good' : 'bad');
        ui.setActions([{ label: 'Dalej', fn: () => done({ win }) }]);
      },
    };
    return ui;
  }

  /* --- karta --- */
  function cardEl(card, opts) {
    opts = opts || {};
    const wrap = h('div', 'mg-card' + (opts.down ? ' is-down' : '') + (opts.deal === false ? '' : ' is-dealt'));
    wrap.setAttribute('role', 'img');
    const inner = h('div', 'mg-card-inner');
    const face = h('div', 'mg-card-face');
    const back = h('div', 'mg-card-back');
    inner.append(face, back);
    wrap.append(inner);

    let current = null;

    function paint(c) {
      current = c;
      face.textContent = '';
      if (!c) return;
      const suit = SUITS[c.s];
      face.classList.toggle('is-red', suit.red);
      const corner = (cls) => {
        const k = h('span', 'mg-card-corner ' + cls);
        k.append(h('b', null, rankShort(c)), h('i', null, suit.sym));
        return k;
      };
      face.append(corner('tl'));
      if (isFigure(c)) {
        const mid = h('span', 'mg-card-figure');
        mid.append(h('b', null, rankShort(c)), h('i', null, suit.sym));
        face.append(mid);
      } else {
        face.append(h('span', 'mg-card-suit', suit.sym));
      }
      face.append(corner('br'));
    }

    function label() {
      wrap.setAttribute(
        'aria-label',
        wrap.classList.contains('is-down') || !current ? 'Zakryta karta' : cardName(current)
      );
    }

    paint(card);
    label();

    return {
      el: wrap,
      set(c) {
        paint(c);
        label();
      },
      reveal() {
        wrap.classList.remove('is-down');
        label();
      },
    };
  }

  /* --- kość --- */
  const PIPS = { 1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8] };

  function dieEl(isDemon) {
    const d = h('div', 'mg-die' + (isDemon ? ' is-demon' : ''));
    d.setAttribute('role', 'img');
    for (let i = 0; i < 9; i++) d.append(h('span', 'mg-pip'));
    setDie(d, 1);
    d.setAttribute('aria-label', 'Kość przed rzutem');
    return d;
  }

  function setDie(d, v) {
    const on = PIPS[v];
    Array.from(d.children).forEach((p, i) => p.classList.toggle('on', on.includes(i)));
    d.setAttribute('aria-label', 'Kość: ' + v);
  }

  function tumble(d, finalValue, ms) {
    if (reduced()) {
      setDie(d, finalValue);
      return Promise.resolve();
    }
    d.classList.add('is-rolling');
    const start = performance.now();
    return new Promise((resolve) => {
      (function step() {
        if (performance.now() - start >= ms) {
          setDie(d, finalValue);
          d.classList.remove('is-rolling');
          resolve();
          return;
        }
        /* Same migające ścianki, wynik jest już ustalony przez ctx.rng. */
        setDie(d, 1 + Math.floor(Math.random() * 6));
        setTimeout(step, 75);
      })();
    });
  }

  const pickLine = (arr) => arr[Math.floor(Math.random() * arr.length)];

  /* ------------------------------------------------------------------ */
  /* Pojedynek kości                                                     */
  /* ------------------------------------------------------------------ */
  function gameDice(ui, ctx) {
    const m = Models.dice(ctx.rng, ctx.perks);
    const board = h('div', 'mg-duel');

    function side(label, isDemon) {
      const row = h('div', 'mg-side');
      const dice = h('div', 'mg-dice');
      const a = dieEl(isDemon);
      const b = dieEl(isDemon);
      dice.append(a, b);
      const sum = h('span', 'mg-sum', '–');
      sum.setAttribute('aria-label', 'Suma');
      row.append(h('span', 'mg-side-name', label), dice, sum);
      return { row, a, b, sum };
    }

    const demon = side('Demon', true);
    const me = side('Ty', false);
    board.append(demon.row, me.row);
    ui.table.append(board);

    function showMySum() {
      me.sum.textContent = m.meSum() + (m.bonus ? '*' : '');
      me.sum.classList.toggle('has-bonus', !!m.bonus);
      me.sum.title = m.bonus ? 'Zawiera +1 z przewagi' : '';
    }

    async function throwRound() {
      ctx.sfx('dice');
      ui.setStatus('Kości w powietrzu.');
      m.throwAll();
      demon.sum.textContent = '–';
      me.sum.textContent = '–';
      await Promise.all([tumble(demon.a, m.demon[0], 620), tumble(demon.b, m.demon[1], 700)]);
      demon.sum.textContent = String(m.demonSum());
      ctx.sfx('thunk');
      await Promise.all([tumble(me.a, m.me[0], 620), tumble(me.b, m.me[1], 700)]);
      showMySum();
      ctx.sfx('thunk');
      decide();
    }

    async function reroll() {
      ctx.sfx('dice');
      ctx.say('Przerzucasz. Myślisz, że kość pamięta poprzedni rzut?');
      m.reroll();
      me.sum.textContent = '–';
      await Promise.all([tumble(me.a, m.me[0], 620), tumble(me.b, m.me[1], 700)]);
      showMySum();
      ctx.sfx('thunk');
      decide();
    }

    function describe() {
      const o = m.outcome();
      const bonus = m.bonus ? ' (z przewagą +1)' : '';
      const score = m.meSum() + bonus + ' kontra ' + m.demonSum();
      if (o === 'tie') return 'Remis: ' + score + '.';
      return (o === 'win' ? 'Prowadzisz: ' : 'Przegrywasz: ') + score + '.';
    }

    function decide() {
      ui.setStatus(describe());
      if (m.rerolls > 0) {
        const o = m.outcome();
        ui.setActions([
          { label: o === 'tie' ? 'Dogrywka' : 'Zostaw wynik', fn: settle },
          { label: 'Przerzuć swoje (' + m.rerolls + ')', fn: reroll, ghost: true },
        ]);
      } else {
        settle();
      }
    }

    function settle() {
      const o = m.outcome();
      if (o === 'tie') {
        ctx.say('Remis. Los nie umie się zdecydować, więc zapytamy go jeszcze raz.');
        ui.setStatus(describe() + ' Dogrywka.');
        ui.setActions([{ label: 'Rzuć jeszcze raz', fn: throwRound }]);
        return;
      }
      const score = m.meSum() + ' kontra ' + m.demonSum() + '.';
      ctx.say(
        o === 'win'
          ? 'Kości mówią, że dziś nie jesteś mój. Kości czasem kłamią.'
          : 'Wyższa suma. Prosta arytmetyka, a boli jak nóż.'
      );
      ui.end(o === 'win', 'Wynik: ' + score);
    }

    ctx.say('Dwie kości dla ciebie, dwie dla mnie. Uczciwiej nie będzie.');
    ui.setStatus('Rzucacie jednocześnie.');
    ui.setActions([{ label: 'Rzuć kośćmi', fn: throwRound }]);
  }

  /* ------------------------------------------------------------------ */
  /* Wyżej, niżej                                                        */
  /* ------------------------------------------------------------------ */
  function gameHighLow(ui, ctx) {
    const m = Models.highlow(ctx.rng, ctx.perks);
    const streak = h('div', 'mg-streak');
    streak.setAttribute('role', 'img');
    const pips = [];
    for (let i = 0; i < m.need; i++) {
      const p = h('span', 'mg-streak-pip');
      pips.push(p);
      streak.append(p);
    }
    const row = h('div', 'mg-row');
    const note = h('p', 'mg-note');
    ui.table.append(streak, row, note);

    function paintStreak() {
      pips.forEach((p, i) => p.classList.toggle('on', i < m.streak));
      streak.setAttribute('aria-label', 'Trafienia: ' + m.streak + ' z ' + m.need);
    }
    paintStreak();

    let nextCard = null;

    function startPick() {
      ctx.say('Wybierz kartę, od której zaczniemy. Tyle wolności ci daję.');
      ui.setStatus('Wybierz kartę startową.');
      m.offer.forEach((c, i) => {
        const b = h('button', 'mg-card-btn');
        b.type = 'button';
        b.setAttribute('aria-label', 'Zacznij od karty: ' + cardName(c));
        b.append(cardEl(c).el);
        b.addEventListener('click', () => {
          m.choose(i);
          ctx.sfx('card');
          layTurn();
        });
        row.append(b);
        if (i === 0) setTimeout(() => b.focus({ preventScroll: true }), 0);
      });
    }

    function layTurn() {
      row.textContent = '';
      note.textContent = '';
      const cur = cardEl(m.current, { deal: false });
      cur.el.classList.add('is-current');
      nextCard = cardEl(null, { down: true });
      row.append(cur.el, h('span', 'mg-row-sep', '→'), nextCard.el);
      askGuess();
    }

    function askGuess() {
      ui.setStatus('Następna karta będzie wyższa czy niższa od: ' + cardName(m.current) + '?');
      const list = [
        { label: 'Wyżej', fn: () => guess('up') },
        { label: 'Niżej', fn: () => guess('down') },
      ];
      if (m.peekLeft > 0) list.push({ label: 'Podejrzyj następną', fn: peek, ghost: true });
      ui.setActions(list);
    }

    function peek() {
      const info = m.usePeek();
      const text = (info.figure ? 'Figura' : 'Nie figura') + ', kolor ' + (info.red ? 'czerwony' : 'czarny') + '.';
      note.textContent = 'Podgląd: ' + text;
      ctx.say('Podglądasz. Nie gniewam się. Lubię, gdy się starasz.');
      askGuess();
    }

    async function guess(dir) {
      const r = m.guess(dir);
      ctx.sfx('card');
      nextCard.set(r.next);
      nextCard.reveal();
      note.textContent = '';
      await wait(560);
      paintStreak();
      if (r.done) {
        const line = 'Wypadła karta: ' + cardName(r.next) + '.';
        if (r.win) {
          ctx.say('Trzy razy z rzędu. Talia cię lubi. Talia jest głupia.');
          ui.end(true, line);
        } else {
          ctx.say(r.tie ? 'Równa wartość. To u mnie znaczy: moje.' : 'Błąd. Wystarczy jeden.');
          ui.end(false, line);
        }
        return;
      }
      ctx.sfx('thunk');
      if (r.res === 'saved') {
        ctx.say('Zła odpowiedź, a ja nie mogę jej zaliczyć. Ktoś tu majstruje przy moim losie.');
      } else {
        ctx.say(m.streak === m.need - 1 ? 'Jeszcze jedna i pójdziesz wolno. Na razie.' : 'Trafione. Zdarza się.');
      }
      await wait(320);
      layTurn();
    }

    startPick();
  }

  /* ------------------------------------------------------------------ */
  /* Oczko                                                               */
  /* ------------------------------------------------------------------ */
  function gameOczko(ui, ctx) {
    const m = Models.oczko(ctx.rng, ctx.perks);
    const handRow = (label) => {
      const wrap = h('div', 'mg-hand-row');
      const top = h('div', 'mg-hand-head');
      const total = h('span', 'mg-sum mg-sum--small', '–');
      top.append(h('span', 'mg-side-name', label), total);
      const hand = h('div', 'mg-hand');
      wrap.append(top, hand);
      return { wrap, total, hand };
    };
    const demon = handRow('Demon');
    const me = handRow('Ty');
    ui.table.append(demon.wrap, me.wrap);

    const myCards = [];
    let hole = null;

    function paintTotals(holeOpen) {
      me.total.textContent = String(handTotal(m.me));
      demon.total.textContent = holeOpen ? String(handTotal(m.demon)) : cardValue(m.demon[0]) + ' + ?';
    }

    function addMine(c) {
      const card = cardEl(c);
      myCards.push(card);
      me.hand.append(card.el);
    }

    async function deal() {
      ctx.say('Oczko. Ludzie wymyślili je, żeby liczyć do dwudziestu jeden i przegrywać.');
      ui.setStatus('Rozdanie.');
      addMine(m.me[0]);
      ctx.sfx('card');
      await wait(190);
      demon.hand.append(cardEl(m.demon[0]).el);
      ctx.sfx('card');
      await wait(190);
      addMine(m.me[1]);
      ctx.sfx('card');
      await wait(190);
      hole = cardEl(m.demon[1], { down: !ctx.perks.peek });
      if (ctx.perks.peek) hole.el.classList.add('is-peeked');
      demon.hand.append(hole.el);
      ctx.sfx('card');
      await wait(220);
      paintTotals(ctx.perks.peek);
      if (handTotal(m.me) === 21) {
        ui.setStatus('Dwadzieścia jeden od razu.');
        await wait(420);
        demonTurn();
        return;
      }
      turn();
    }

    function turn() {
      ui.setStatus('Masz ' + handTotal(m.me) + '. Dobierasz czy pasujesz?');
      const list = [{ label: 'Pas', fn: stand }];
      if (m.canHit()) list.unshift({ label: 'Dobierz', fn: hit });
      if (m.canDiscard()) list.push({ label: 'Odrzuć ostatnią (' + m.rerolls + ')', fn: discard, ghost: true });
      ui.setActions(list);
    }

    function removeLast() {
      const c = myCards.pop();
      c.el.classList.add('is-gone');
      setTimeout(() => c.el.remove(), reduced() ? 0 : 240);
    }

    function discard() {
      const c = m.discard();
      ctx.say('Wyrzucasz kartę, jakby to była decyzja. Niech ci będzie.');
      ui.setStatus('Odrzucono: ' + cardName(c) + '.');
      removeLast();
      paintTotals(ctx.perks.peek);
      setTimeout(turn, reduced() ? 0 : 280);
    }

    async function hit() {
      const r = m.hit();
      addMine(r.card);
      ctx.sfx('card');
      /* Przy cofnięciu karty suma z modelu już jej nie zawiera, więc pokazujemy ją dopiero po animacji. */
      if (!r.undone) paintTotals(ctx.perks.peek);
      await wait(320);
      if (r.undone) {
        ctx.say('Karta cofnęła się sama. Nie podoba mi się to.');
        ui.setStatus('Przebicie cofnięte: ' + cardName(r.card) + ' wraca do talii losu.');
        removeLast();
        paintTotals(ctx.perks.peek);
        await wait(280);
        turn();
        return;
      }
      if (r.bust) {
        if (m.canDiscard()) {
          ui.setStatus('Przebicie: ' + handTotal(m.me) + '. Możesz jeszcze wyrzucić ostatnią kartę.');
          ui.setActions([
            { label: 'Odrzuć ostatnią (' + m.rerolls + ')', fn: discard },
            { label: 'Przyjmij przebicie', fn: lostBust, ghost: true },
          ]);
          return;
        }
        lostBust();
        return;
      }
      if (handTotal(m.me) === 21) {
        ui.setStatus('Dwadzieścia jeden.');
        await wait(360);
        demonTurn();
        return;
      }
      ctx.say(pickLine(['Jeszcze jedna?', 'Odwaga czy rachunek? U was to wygląda tak samo.', 'Karty ciężkie, prawda?']));
      turn();
    }

    function lostBust() {
      ctx.say('Za dużo. Zawsze chcecie za dużo.');
      ui.end(false, 'Przebicie: ' + handTotal(m.me) + '.');
    }

    function stand() {
      ctx.say('Pas. Moja kolej.');
      demonTurn();
    }

    async function demonTurn() {
      ui.setActions([]);
      hole.reveal();
      hole.el.classList.remove('is-peeked');
      ctx.sfx('card');
      paintTotals(true);
      ui.setStatus('Demon odkrywa kartę.');
      await wait(520);
      for (;;) {
        const c = m.demonDraw();
        if (!c) break;
        demon.hand.append(cardEl(c).el);
        ctx.sfx('card');
        paintTotals(true);
        ui.setStatus('Demon dobiera.');
        await wait(520);
      }
      const a = handTotal(m.me);
      const b = handTotal(m.demon);
      const win = m.win();
      if (b > 21) ctx.say('Przebiłem. To się zdarza nawet mnie. Rzadziej niż myślisz.');
      else if (a === b) ctx.say('Remis należy do mnie. Takie są zasady, a zasady są moje.');
      else ctx.say(win ? 'Masz więcej. Zapamiętam to.' : 'Mam więcej. Zawsze miałem więcej.');
      ui.end(win, 'Ty ' + a + ', demon ' + b + (b > 21 ? ' (przebicie)' : '') + '.');
    }

    deal();
  }

  /* ------------------------------------------------------------------ */
  /* Sześć kopert                                                        */
  /* ------------------------------------------------------------------ */
  function gameKoperty(ui, ctx) {
    const m = Models.koperty(ctx.rng, ctx.perks);
    const grid = h('div', 'mg-envs');
    const envs = [];

    for (let i = 0; i < 6; i++) {
      const b = h('button', 'mg-env');
      b.type = 'button';
      b.disabled = true;
      b.setAttribute('aria-label', 'Koperta ' + (i + 1) + ', zamknięta');
      const inside = h('span', 'mg-env-text');
      const who = h('span', 'mg-env-who');
      b.append(inside, who);
      if (i === m.safe) b.append(h('span', 'mg-env-mark', 'bezpieczna'));
      b.addEventListener('click', () => myOpen(i));
      envs.push({ b, inside, who });
      grid.append(b);
    }
    ui.table.append(grid);

    function lockAll() {
      envs.forEach((e) => (e.b.disabled = true));
    }

    function paintOpen(i, result, whoLabel) {
      const e = envs[i];
      e.b.classList.add('is-open');
      e.who.textContent = whoLabel;
      if (result === 'fatal') {
        e.b.classList.add('is-fatal');
        e.inside.textContent = 'Twoje imię';
        e.b.setAttribute('aria-label', 'Koperta ' + (i + 1) + ': twoje imię, otworzył ' + whoLabel);
      } else {
        e.inside.textContent = 'pusta';
        e.b.setAttribute('aria-label', 'Koperta ' + (i + 1) + ': pusta, otworzył ' + whoLabel);
      }
      e.b.disabled = true;
      ctx.sfx('card');
    }

    function myTurn() {
      m.unopened().forEach((i) => (envs[i].b.disabled = false));
      ui.setStatus('Twój ruch. Zostało kopert: ' + m.unopened().length + '.');
      if (m.passes > 0) {
        ui.setActions([{ label: 'Przekaż ruch demonowi (' + m.passes + ')', fn: pass, ghost: true }]);
      } else {
        ui.setActions([]);
        const first = envs[m.unopened()[0]];
        if (first) first.b.focus({ preventScroll: true });
      }
    }

    async function myOpen(i) {
      lockAll();
      ui.setActions([]);
      const res = m.open(i, 'me');
      await wait(120);
      if (res === 'fatal') {
        paintOpen(i, 'fatal', 'ty');
        ctx.say('Twoje imię, twoja ręka. Nie mogło być piękniej.');
        ui.end(false, 'Otwarto kopertę z twoim imieniem.');
        return;
      }
      paintOpen(i, 'empty', 'ty');
      if (res === 'dodged') {
        ctx.say('Była twoja. Już nie jest. Ktoś tu oszukuje i tym razem to nie ja.');
        ui.setStatus('Imię zniknęło z koperty. Przewędrowało do innej.');
        ctx.sfx('good');
      } else {
        ctx.say(pickLine(['Pusta. Moja kolej.', 'Jeszcze żyjesz. Moja kolej.', 'Papier i powietrze.']));
      }
      await wait(620);
      demonTurn(1);
    }

    function pass() {
      lockAll();
      m.passes--;
      ctx.say('Oddajesz mi swój ruch? Dobrze. Otworzę za ciebie, a potem za siebie.');
      demonTurn(2);
    }

    async function demonTurn(count) {
      lockAll();
      ui.setActions([]);
      for (let n = 0; n < count; n++) {
        ui.setStatus('Demon wybiera kopertę.');
        const i = m.demonPick();
        envs[i].b.classList.add('is-chosen');
        await wait(560);
        envs[i].b.classList.remove('is-chosen');
        const res = m.open(i, 'demon');
        if (res === 'fatal') {
          paintOpen(i, 'fatal', 'demon');
          ctx.say('Twoje imię w mojej ręce. Według zasad przegrałem. Nienawidzę zasad.');
          ui.end(true, 'Demon otworzył kopertę z twoim imieniem.');
          return;
        }
        paintOpen(i, 'empty', 'demon');
        await wait(460);
      }
      myTurn();
    }

    ctx.say('W jednej jest twoje imię. Znam je lepiej niż ty.');
    myTurn();
    const firstOpen = envs[0];
    firstOpen.b.focus({ preventScroll: true });
  }

  /* ------------------------------------------------------------------ */
  /* Trzy bilety                                                         */
  /* ------------------------------------------------------------------ */
  function gameBilety(ui, ctx) {
    const m = Models.bilety(ctx.rng, ctx.perks);
    const row = h('div', 'mg-tickets');
    const tickets = [];

    for (let i = 0; i < 3; i++) {
      const b = h('button', 'mg-ticket');
      b.type = 'button';
      b.setAttribute('aria-label', 'Bilet ' + (i + 1) + ', zakryty');
      const top = h('span', 'mg-ticket-top', 'Bilet');
      const no = h('span', 'mg-ticket-no', 'Nr ' + String(ctx.rng.int(1000, 9999)));
      const stamp = h('span', 'mg-ticket-stamp');
      const cls = h('span', 'mg-ticket-cls', 'Kl. ' + (i + 1));
      b.append(top, no, stamp, cls);
      b.addEventListener('click', () => choose(i));
      tickets.push({ b, stamp });
      row.append(b);
    }
    ui.table.append(row);

    function lockAll() {
      tickets.forEach((t) => (t.b.disabled = true));
    }

    function paint(i) {
      const t = tickets[i];
      const valid = i === m.winning;
      t.b.classList.add('is-open', valid ? 'is-valid' : 'is-empty');
      t.stamp.textContent = valid ? 'Ważny' : 'Pusty';
      t.b.setAttribute('aria-label', 'Bilet ' + (i + 1) + (valid ? ': ważny' : ': pusty'));
      ctx.sfx('card');
    }

    if (m.peeked >= 0) {
      paint(m.peeked);
      ctx.say('Jeden jest pusty i już o tym wiesz. Ciekawe, co z tą wiedzą zrobisz.');
      /* Odsłonięty bilet nadal można wybrać: to jedna z dróg do rachunku. */
    } else {
      ctx.say('Trzy bilety, jeden ważny. Wybieraj.');
    }
    ui.setStatus('Wybierz bilet.');
    tickets[0].b.focus({ preventScroll: true });

    async function choose(i) {
      lockAll();
      m.pick(i);
      tickets[i].b.classList.add('is-picked');
      ctx.sfx('thunk');
      ui.setStatus('Demon odsłania bilet.');
      await wait(640);
      paint(m.shown);
      ctx.say(
        'Ten był pusty. Chcesz się zamienić? Ludzie policzyli to na kartce, narysowali tabelki, a potem i tak się kłócili.'
      );
      ui.setStatus('Zostajesz przy swoim czy bierzesz drugi zakryty?');
      ui.setActions([
        { label: 'Zamieniam', fn: () => settle(true) },
        { label: 'Zostaję przy swoim', fn: () => settle(false) },
      ]);
    }

    async function settle(swap) {
      const r = m.finish(swap);
      if (swap) {
        tickets[m.picked].b.classList.remove('is-picked');
        tickets[m.final].b.classList.add('is-picked');
        ctx.say('Zamieniasz. Ktoś cię nauczył liczyć.');
      } else {
        ctx.say('Wierność. Rachunek prawdopodobieństwa was za to nie lubi.');
      }
      ui.setStatus('Demon odwraca wszystkie.');
      await wait(620);
      for (let i = 0; i < 3; i++) if (!tickets[i].b.classList.contains('is-open')) paint(i);
      await wait(360);
      if (r.flipped) {
        ctx.say('Bilet był pusty. Teraz nie jest. Nie patrz tak na mnie, to nie moja sprawka.');
        tickets[m.final].b.classList.remove('is-empty');
        tickets[m.final].b.classList.add('is-valid');
        tickets[m.final].stamp.textContent = 'Ważny';
        ui.end(true, 'Pusty bilet przepisał się w ostatniej chwili.');
        return;
      }
      if (r.win) ctx.say('Ważny. Powinienem był spalić ten podręcznik.');
      else ctx.say(swap ? 'Dwa na trzy to nie jest pewność. Nikt wam tego nie powiedział?' : 'Pusty. Mówiłem, że rachunek was nie lubi.');
      ui.end(r.win, swap ? 'Bilet po zamianie.' : 'Twój pierwszy wybór.');
    }
  }

  /* ------------------------------------------------------------------ */
  /* API                                                                 */
  /* ------------------------------------------------------------------ */
  const GAMES = { dice: gameDice, highlow: gameHighLow, oczko: gameOczko, koperty: gameKoperty, bilety: gameBilety };

  const list = Object.keys(GAMES).map((id) => ({ id, name: META[id].name, desc: META[id].desc }));

  function play(id, mountEl, rawCtx) {
    if (!GAMES[id]) return Promise.reject(new Error('Nieznana gra: ' + id));
    const ctx = normCtx(rawCtx);
    return new Promise((resolve) => {
      const ui = makeShell(mountEl, ctx, id, resolve);
      GAMES[id](ui, ctx);
    });
  }

  return { list, play, simulate };
})();
