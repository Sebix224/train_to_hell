/* Logika gry. Bez DOM: UI i symulacja korzystają z tego samego API. */
TTH.Systems = (function () {
  const G = TTH.G;
  const rng = TTH.rng;
  const bus = TTH.bus;
  const clamp = TTH.clamp;

  const BASE_TOPICS = ['dziecinstwo', 'ukochana', 'przeszlosc', 'powstanie', 'demon'];
  const ODD_NAMES = ['Zamarznięta minuta', 'Cień bez właściciela', 'Ząb z innego nieba', 'Bilet na wczoraj', 'Szkło, które pamięta', 'Łuska czasu', 'Imię bez osoby', 'Gwizd w słoiku', 'Kość niczyja', 'Klucz do niczego', 'Oddech z tunelu', 'Moneta z dwiema reszkami'];
  const CRIT_MULT = 5;
  const MAX_VERMIN = 5;

  let S = null;

  /* ---------- pomocnicze ---------- */

  const mu = (id) => G.meta.upgrades[id] || 0;
  const gear = (id) => G.run.gear[id] || 0;
  const partL = (id) => {
    const p = G.run.train[id];
    return p && !p.broken ? p.level : 0;
  };
  const known = (t) => !!G.meta.knowledge[t];
  const omen = () => (G.run && TTH.Omens.find((o) => o.id === G.run.omenId)) || { mods: {} };
  const buff = (id) => G.run.buffs.filter((b) => b.id === id).reduce((a, b) => a + b.mag, 0);
  const bodyV = (part, ok, proteza, lost) => {
    const s = G.run.body[part];
    return s === 'ok' ? ok : s === 'proteza' ? proteza : lost;
  };
  const workerLevels = (job) => G.run.workers.filter((w) => w.job === job).reduce((a, w) => a + w.level, 0);
  const hasJob = (job) => G.run.workers.some((w) => w.job === job);
  const log = (text, kind) => bus.emit('log', { text, kind: kind || 'info' });
  const autoOn = (key) => {
    const def = TTH.MetaUpgrades.find((u) => u.auto === key);
    return !!(def && mu(def.id) > 0 && G.meta.auto[key] !== false);
  };

  function add(id, n) {
    const r = G.run;
    r.items[id] = Math.max(0, (r.items[id] || 0) + n);
  }
  function has(cost) {
    return Object.keys(cost).every((k) => (G.run.items[k] || 0) >= cost[k]);
  }
  function spend(cost) {
    Object.keys(cost).forEach((k) => add(k, -cost[k]));
  }
  function scaled(def, level, discount) {
    const out = {};
    Object.keys(def.base).forEach((k) => {
      out[k] = Math.ceil(def.base[k] * Math.pow(def.growth, level) * (discount || 1));
    });
    return out;
  }
  function rewardText(rw) {
    return Object.keys(rw).map((k) => (k === 'echoes' ? 'Echa' : TTH.Items[k].name) + ' +' + TTH.fmt(rw[k])).join(', ');
  }
  function giveReward(rw, mul) {
    Object.keys(rw).forEach((k) => {
      if (k === 'echoes') G.meta.echoes += rw[k];
      else add(k, rw[k] * (mul && k !== 'film' && k !== 'zloto' && k !== 'osobliwosci' ? mul : 1));
    });
  }

  /* ---------- statystyki pochodne ---------- */

  function calc() {
    const r = G.run;
    const m = r.mods;
    const om = omen().mods || {};
    const cp = G.meta.challengePerks;
    const pet = r.pet || { collect: 0, hunt: 0, watch: 0 };

    const click = (1 + gear('rekawice')) * (1 + 0.15 * mu('m_click') + (cp.click || 0)) * m.clickMul * bodyV('prawa_reka', 1, 0.8, 0.5) * bodyV('lewa_reka', 1, 0.9, 0.75);
    const crit = clamp((0.05 + 0.015 * gear('lom') + 0.01 * mu('m_crit') + (cp.crit || 0) + (om.crit || 0) + m.crit + buff('crit')) * bodyV('lewa_reka', 1, 0.85, 0.5), 0, 0.6);
    const qty = (1 + 0.12 * gear('worek')) * (1 + 0.03 * pet.collect) * (om.loot || 1) * (1 + buff('loot')) * bodyV('watroba', 1, 0.92, 0.8) * (1 + (cp.loot || 0));
    let auto = pet.collect * 0.2 + m.auto;
    r.workers.forEach((w) => {
      const j = TTH.Jobs[w.job];
      if (j.auto) auto += j.auto * Math.pow(1.6, w.level - 1) * loyalFactor(w);
    });
    const vigilPts = pet.watch * 5 + workerLevels('straznik') * 10 + partL('lampy') * 6 + (cp.vigil || 0);
    S = {
      click,
      crit,
      critMult: CRIT_MULT,
      qty,
      rare: 1 + 0.15 * gear('latarka'),
      auto,
      autoPower: Math.max(1, click * 0.4),
      dmg: 1 + gear('wnyki') + Math.sqrt(click) * 0.5,
      petDps: pet.hunt * 0.6,
      meatMul: (1 + 0.04 * pet.hunt) * (1 + 0.15 * workerLevels('rzeznik')) * m.meatMul * (1 + buff('meat')) * (1 + (cp.meat || 0)),
      vigilPts,
      vigil: Math.min(0.85, 1 - Math.exp(-vigilPts / 40)),
      capacity: 24 + 3 * partL('siedzenia') + m.capacity,
      albumCap: 3 + gear('album'),
      stopDur: (10 + 2 * partL('hamulce')) * bodyV('prawa_noga', 1, 0.92, 0.75) * bodyV('lewa_noga', 1, 0.92, 0.75),
      legMul: (om.leg || 1) * (1 - 0.05 * partL('sprzegi')) * bodyV('pluco', 1, 1.05, 1.12),
      spoil: 0.12 * (om.spoil || 1) * Math.pow(0.7, partL('chlodnia')) * (1 - Math.min(0.8, 0.2 * workerLevels('kucharz'))) * bodyV('zoladek', 1, 1.3, 2),
      fareMul: (om.fare || 1) * (1 + 0.25 * workerLevels('konduktor')) * (1 + 0.4 * partL('automat')),
      verminMul: (om.vermin || 1) * (1 + buff('vermin')),
      echoMul: 1 + 0.1 * workerLevels('uczony') + (cp.echo || 0),
      buildDiscount: Math.max(0.5, 1 - 0.05 * workerLevels('inzynier')),
      medDiscount: Math.max(0.4, 1 - 0.15 * workerLevels('lekarz')),
    };
    return S;
  }

  function loyalFactor(w) {
    return 0.5 + w.loyalty / 200;
  }

  /* ---------- ludzie ---------- */

  function freeSeat() {
    const used = new Set(G.run.passengers.map((p) => p.seat));
    let i = 0;
    while (used.has(i)) i++;
    return i;
  }

  function addPassengers(n, forcedJob) {
    const r = G.run;
    let added = 0;
    for (let i = 0; i < n && r.passengers.length < S.capacity; i++) {
      const p = TTH.makePassenger(forcedJob);
      p.seat = freeSeat();
      r.passengers.push(p);
      added++;
    }
    return added;
  }

  function removeRandomPassengers(n) {
    const r = G.run;
    let removed = 0;
    for (let i = 0; i < n && r.passengers.length; i++) {
      r.passengers.splice(rng.int(0, r.passengers.length - 1), 1);
      removed++;
    }
    return removed;
  }

  /* ---------- łupy ---------- */

  function rollEntry(tableId) {
    const t = TTH.LootTables[tableId];
    return rng.weighted(t, (e) => e.w * (TTH.Items[e.id].rare ? S.rare : 1));
  }

  function rollLoot(tableId, power) {
    const e = rollEntry(tableId);
    const om = omen().mods || {};
    const black = tableId === 'czern' ? om.blackLoot || 1 : 1;
    const base = rng.int(e.min, e.max);
    const n = TTH.Items[e.id].flat ? base : base * power * S.qty * black;
    add(e.id, n);
    return { id: e.id, n };
  }

  function currentTable() {
    const r = G.run;
    if (r.phase === 'stop') return TTH.stationAt(r.station).table || 'car';
    if (r.phase === 'black') return 'czern';
    return 'car';
  }

  function spawnLoot(table) {
    const r = G.run;
    const e = rollEntry(table);
    const om = omen().mods || {};
    const black = table === 'czern' ? om.blackLoot || 1 : 1;
    const base = rng.int(e.min, e.max);
    const qty = TTH.Items[e.id].flat ? base : base * 5 * Math.pow(S.click, 0.8) * S.qty * black;
    r.loot.push({ id: G.meta.uid++, item: e.id, qty, u: rng.next(), v: rng.next(), ttl: 8, maxTtl: 8 });
  }

  function collectLoot(l, x, y) {
    add(l.item, l.qty);
    G.run.stats.lootTaken++;
    bus.emit('gain', { item: l.item, n: l.qty, x, y, kind: 'item', u: l.u, v: l.v, source: 'loot' });
  }

  /* ---------- kliknięcia ---------- */

  function clickable() {
    const r = G.run;
    return r && !r.over && !r.eventId && (r.phase === 'travel' || r.phase === 'stop' || r.phase === 'black');
  }

  function clickCar(x, y) {
    if (!clickable()) return;
    const r = G.run;
    const crit = rng.chance(S.crit);
    const res = rollLoot(currentTable(), S.click * (crit ? S.critMult : 1));
    r.stats.clicks++;
    G.meta.stats.clicks++;
    bus.emit('gain', { item: res.id, n: res.n, x, y, kind: crit ? 'crit' : 'item', crit, source: 'click' });
  }

  function clickLoot(id, x, y) {
    if (!clickable()) return;
    const r = G.run;
    const i = r.loot.findIndex((l) => l.id === id);
    if (i < 0) return;
    const l = r.loot[i];
    r.loot.splice(i, 1);
    collectLoot(l, x, y);
  }

  function hurtVermin(v, dmg, x, y, byPlayer) {
    v.hp -= dmg;
    v.hitT = 0.25;
    if (v.hp > 0) return;
    killVermin(v, x, y, byPlayer);
  }

  function killVermin(v, x, y, byPlayer) {
    const r = G.run;
    const i = r.vermin.indexOf(v);
    if (i >= 0) r.vermin.splice(i, 1);
    const def = TTH.Vermin[v.kind];
    const n = rng.int(def.meat[0], def.meat[1]) * S.meatMul;
    add('mieso', n);
    r.stats.kills++;
    G.meta.stats.kills++;
    bus.emit('gain', { item: 'mieso', n, x, y, kind: 'meat', u: v.u, v: v.v, source: 'kill', byPlayer });
  }

  function clickVermin(id, x, y) {
    if (!clickable()) return;
    const v = G.run.vermin.find((a) => a.id === id);
    if (!v) return;
    hurtVermin(v, S.dmg, x, y, true);
    bus.emit('hit', { x, y });
  }

  function clickPet() {
    const r = G.run;
    if (!r || !r.pet || r.over) return;
    r.pet.bond += 1 + (r.pet.collect + r.pet.hunt + r.pet.watch) * 0.06;
    r.pet.moodT = 1.2;
    bus.emit('petted', {});
  }

  /* ---------- pasażerowie: prośby, zdjęcia ---------- */

  function clickNeed(id) {
    giveNeed(id);
  }

  function giveNeed(id) {
    const r = G.run;
    const p = r.passengers.find((a) => a.id === id);
    if (!p || !p.need) return false;
    const c = {};
    c[p.need.item] = p.need.n;
    if (!has(c)) {
      log(`${p.name} prosi o: ${TTH.Items[p.need.item].name} ×${p.need.n}. Nie masz tyle.`, 'bad');
      bus.emit('sfx', 'bad');
      return false;
    }
    spend(c);
    p.need = null;
    r.stats.needs++;
    const roll = rng.next();
    let rw;
    if (roll < 0.03) rw = { osobliwosci: 1 };
    else if (roll < 0.28) rw = { film: 1 };
    else if (roll < 0.55) rw = { sprezyny: 10, plyty: 5 };
    else if (roll < 0.8) rw = { kable: 8, kartki: 20 };
    else rw = { mieso: 8 };
    giveReward(rw, 1 + r.station / 15);
    log(`${p.name} odwdzięcza się: ${rewardText(rw)}.`, 'good');
    bus.emit('sfx', 'good');
    return true;
  }

  function photo(pid) {
    const r = G.run;
    if (r.flags.noPhotos) { log('To wyzwanie zabrania robienia zdjęć.', 'bad'); return false; }
    if (r.workers.length >= S.albumCap) { log('Album jest pełny. Dorób strony w Warsztacie.', 'bad'); return false; }
    const free = rng.chance(Math.min(0.8, workerLevels('fotograf') * 0.2));
    if (!free && r.items.film < 1) { log('Nie masz kliszy.', 'bad'); bus.emit('sfx', 'bad'); return false; }
    const i = r.passengers.findIndex((p) => p.id === pid);
    if (i < 0) return false;
    const p = r.passengers.splice(i, 1)[0];
    if (!free) add('film', -1);
    r.workers.push({
      id: p.id, name: p.name, job: p.job, age: p.age, world: p.world, quirk: p.quirk,
      level: 1, loyalty: Math.min(100, 55 + 6 * mu('m_loyal')),
      photoLook: Object.assign({}, p.look), look: Object.assign({}, p.look),
      traitor: false, hinted: false, changedAt: 0,
    });
    r.stats.photos++;
    G.meta.stats.photos++;
    calc();
    log(`Błysk. ${p.name} jest teraz mały i mieszka w Albumie.`, 'good');
    bus.emit('sfx', 'photo');
    return true;
  }

  function expose(wid) {
    const r = G.run;
    const i = r.workers.findIndex((w) => w.id === wid);
    if (i < 0) return;
    const w = r.workers[i];
    if (w.traitor) {
      r.workers.splice(i, 1);
      r.stats.exposed++;
      add('osobliwosci', 1);
      add('film', 1);
      r.workers.forEach((o) => (o.loyalty = Math.min(100, o.loyalty + 6)));
      calc();
      log(`To nie był ${w.name}. Ze zdjęcia wypada Osobliwość i czysta klisza.`, 'good');
      bus.emit('sfx', 'good');
      bus.emit('exposed', { ok: true, name: w.name });
    } else {
      w.loyalty = Math.max(0, w.loyalty - 25);
      log(`${w.name} patrzy na ciebie ze zdjęcia. Lojalność spada.`, 'bad');
      bus.emit('sfx', 'bad');
      bus.emit('exposed', { ok: false, name: w.name });
    }
  }

  function levelCost(w) {
    return { osobliwosci: w.level, pieniadze: 25 * w.level };
  }

  function levelWorker(wid) {
    const w = G.run.workers.find((a) => a.id === wid);
    if (!w) return;
    const c = levelCost(w);
    if (!has(c)) return;
    spend(c);
    w.level++;
    w.loyalty = Math.min(100, w.loyalty + 15);
    calc();
    log(`${w.name} awansuje na poziom ${w.level}.`, 'good');
    bus.emit('sfx', 'levelup');
  }

  function giftWorker(wid, item) {
    const w = G.run.workers.find((a) => a.id === wid);
    if (!w) return;
    const c = item === 'zloto' ? { zloto: 1 } : { ubrania: 3 };
    if (!has(c)) return;
    spend(c);
    w.loyalty = Math.min(100, w.loyalty + (item === 'zloto' ? 30 : 12));
    calc();
    bus.emit('sfx', 'coin');
  }

  /* ---------- Warsztat ---------- */

  function gearCost(def) {
    return scaled(def, gear(def.id));
  }

  function buyGear(id) {
    const r = G.run;
    const def = TTH.Gear.find((g) => g.id === id);
    if (!def || gear(id) >= def.max) return false;
    const c = gearCost(def);
    if (!has(c)) return false;
    spend(c);
    r.gear[id] = gear(id) + 1;
    r.stats.gearBought++;
    calc();
    bus.emit('sfx', 'build');
    return true;
  }

  function partCost(def) {
    const lvl = (G.run.train[def.id] || { level: 0 }).level;
    return scaled(def, lvl, def.final ? 1 : S.buildDiscount);
  }

  function partBlock(def) {
    if (!hasJob('inzynier')) return 'Potrzebny inżynier w Albumie';
    if (def.final) {
      if (!BASE_TOPICS.every(known)) return 'Musisz poznać pięć opowieści demona';
      if (!G.run.workers.some((w) => w.job === 'inzynier' && w.level >= 2)) return 'Inżynier musi mieć poziom 2';
    }
    return '';
  }

  function buyPart(id) {
    const r = G.run;
    const def = TTH.TrainParts.find((p) => p.id === id);
    if (!def || partBlock(def)) return false;
    const cur = r.train[id] || { level: 0, broken: false };
    if (cur.level >= def.max) return false;
    const c = partCost(def);
    if (!has(c)) return false;
    spend(c);
    r.train[id] = { level: cur.level + 1, broken: cur.broken };
    r.stats.builds++;
    calc();
    bus.emit('sfx', 'build');
    log(`Zbudowano: ${def.name} (poziom ${r.train[id].level}).`, 'good');
    if (def.final) log('Klucz pasuje do drzwi kabiny. Demon już o tym wie.', 'good');
    return true;
  }

  function repairPart(id) {
    const r = G.run;
    const p = r.train[id];
    if (!p || !p.broken || r.items.czesci < 1) return false;
    add('czesci', -1);
    p.broken = false;
    calc();
    bus.emit('sfx', 'build');
    return true;
  }

  function craftCost(def) {
    const out = {};
    Object.keys(def.cost).forEach((k) => (out[k] = Math.ceil(def.cost[k] * (def.medical ? S.medDiscount : 1))));
    return out;
  }

  function craft(id) {
    const def = TTH.Crafts.find((c) => c.id === id);
    if (!def) return false;
    const c = craftCost(def);
    if (!has(c)) return false;
    spend(c);
    add(id, 1);
    bus.emit('sfx', 'build');
    return true;
  }

  function fitBody(part) {
    const r = G.run;
    const def = TTH.BodyParts[part];
    const item = def.kind === 'limb' ? 'proteza' : 'organ';
    if (r.body[part] !== 'lost' || r.items[item] < 1) return false;
    add(item, -1);
    r.body[part] = 'proteza';
    calc();
    bus.emit('sfx', 'build');
    return true;
  }

  function healBody(part) {
    const r = G.run;
    if (r.body[part] !== 'proteza' || !hasJob('lekarz') || r.items.osobliwosci < 1) return false;
    add('osobliwosci', -1);
    r.body[part] = 'ok';
    calc();
    bus.emit('sfx', 'good');
    return true;
  }

  /* ---------- zwierzę ---------- */

  function petCost(branch) {
    return Math.floor(12 * Math.pow(1.38, G.run.pet[branch]));
  }

  function petBuy(branch) {
    const r = G.run;
    if (!r.pet) return false;
    const c = petCost(branch);
    if (r.pet.bond < c) return false;
    r.pet.bond -= c;
    r.pet[branch]++;
    r.pet.bought++;
    r.stats.petLevels++;
    calc();
    bus.emit('sfx', 'levelup');
    return true;
  }

  function petFeed(n) {
    const r = G.run;
    if (!r.pet) return false;
    const amount = Math.min(n, Math.floor(r.items.mieso));
    if (amount < 1) return false;
    add('mieso', -amount);
    r.pet.bond += amount * 6;
    r.pet.moodT = 2;
    bus.emit('petted', {});
    return true;
  }

  /* ---------- automatyzacja i produkcja ---------- */

  function production(dt) {
    const r = G.run;
    const rate = productionRates();
    Object.keys(rate).forEach((k) => add(k, rate[k] * dt));
    r.autoAcc += S.auto * dt;
    while (r.autoAcc >= 1) {
      r.autoAcc -= 1;
      rollLoot(currentTable(), S.autoPower);
    }
    if (r.pet) r.pet.bond += 0.25 * dt;
  }

  function productionRates() {
    const out = {};
    G.run.workers.forEach((w) => {
      const prod = TTH.Jobs[w.job].prod;
      if (!prod) return;
      const m = Math.pow(1.6, w.level - 1) * loyalFactor(w);
      Object.keys(prod).forEach((k) => (out[k] = (out[k] || 0) + prod[k] * m));
    });
    return out;
  }

  function automation(dt) {
    const r = G.run;
    r.timers.auto -= dt;
    if (r.timers.auto > 0) return;
    r.timers.auto = 1;
    if (autoOn('pet') && r.pet) {
      const branch = ['collect', 'hunt', 'watch'].sort((a, b) => petCost(a) - petCost(b))[0];
      petBuy(branch);
    }
    if (autoOn('gear')) {
      const options = TTH.Gear.filter((g) => g.id !== 'album' && gear(g.id) < g.max && has(gearCost(g)));
      if (options.length) {
        const total = (g) => Object.values(gearCost(g)).reduce((a, b) => a + b, 0);
        options.sort((a, b) => total(a) - total(b));
        buyGear(options[0].id);
      }
    }
    if (autoOn('photo') && !r.flags.noPhotos && r.items.film >= 1 && r.workers.length < S.albumCap) {
      const p = r.passengers.find((a) => a.job !== 'pomocnik');
      if (p) photo(p.id);
    }
  }

  /* ---------- zwierzęta na podłodze ---------- */

  function spawnVermin() {
    const r = G.run;
    if (r.vermin.length >= MAX_VERMIN) return;
    const kinds = Object.keys(TTH.Vermin);
    const kind = rng.weighted(kinds, (k) => TTH.Vermin[k].weight * (k === 'dzik' ? r.journey : 1));
    const def = TTH.Vermin[kind];
    const hp = def.hp * (1 + 0.25 * (r.journey - 1)) * (1 + r.station / 60);
    const fromLeft = rng.chance(0.5);
    r.vermin.push({ id: G.meta.uid++, kind, u: fromLeft ? 0 : 1, v: rng.next(), vx: def.speed * (fromLeft ? 1 : -1), hp, maxHp: hp, hitT: 0, age: 0 });
  }

  function updateVermin(dt) {
    const r = G.run;
    if (r.pet && S.petDps > 0 && r.vermin.length) {
      hurtVermin(r.vermin[0], S.petDps * dt, null, null, false);
    }
    for (let i = r.vermin.length - 1; i >= 0; i--) {
      const v = r.vermin[i];
      v.u += v.vx * dt;
      v.age += dt;
      if (v.hitT > 0) v.hitT -= dt;
      if (v.u < 0) { v.u = 0; v.vx = Math.abs(v.vx); }
      if (v.u > 1) { v.u = 1; v.vx = -Math.abs(v.vx); }
      if (v.age > 16) {
        r.vermin.splice(i, 1);
        add('kartki', -rng.int(1, 3));
        bus.emit('escaped', { u: v.u, v: v.v });
      }
    }
    if (partL('pulapki') > 0) {
      r.timers.trap -= dt * partL('pulapki');
      if (r.timers.trap <= 0 && r.vermin.length) {
        r.timers.trap = 20;
        killVermin(r.vermin[r.vermin.length - 1], null, null, false);
      }
    }
  }

  function updateLoot(dt) {
    const r = G.run;
    for (let i = r.loot.length - 1; i >= 0; i--) {
      const l = r.loot[i];
      l.ttl -= dt;
      if (autoOn('loot') && l.ttl < l.maxTtl - 0.6) {
        r.loot.splice(i, 1);
        collectLoot(l, null, null);
      } else if (l.ttl <= 0) {
        r.loot.splice(i, 1);
      }
    }
  }

  function updateNeeds(dt) {
    const r = G.run;
    r.timers.need -= dt;
    if (r.timers.need <= 0) {
      r.timers.need = rng.int(18, 36);
      const free = r.passengers.filter((p) => !p.need && p.seat < 14);
      if (free.length) {
        const p = rng.pick(free);
        const roll = rng.next();
        if (roll < 0.5) p.need = { item: 'pieniadze', n: rng.int(10, 24), t: 40 };
        else if (roll < 0.88) p.need = { item: 'ubrania', n: rng.int(2, 4), t: 40 };
        else p.need = { item: 'zloto', n: 1, t: 40 };
        p.needLine = rng.pick(TTH.People.needLines);
        log(`${p.name}: ${p.needLine}`, 'info');
      }
    }
    r.passengers.forEach((p) => {
      if (p.need) {
        p.need.t -= dt;
        if (p.need.t <= 0) p.need = null;
      }
    });
  }

  /* ---------- zadania ---------- */

  function refillQuests() {
    const r = G.run;
    const m = G.meta;
    if (m.tutorial < TTH.TutorialQuests.length) {
      if (!r.quests.length) {
        const t = TTH.TutorialQuests[m.tutorial];
        r.quests.push({ tutorial: true, stat: t.stat, target: t.n, base: r.stats[t.stat] || 0, text: t.text, reward: t.reward });
      }
      return;
    }
    while (r.quests.length < 3) {
      const q = rng.weighted(TTH.QuestPool, (x) => x.weight);
      if (r.quests.some((a) => a.stat === q.stat)) continue;
      const n = rng.int(q.n[0], q.n[1]);
      r.quests.push({ stat: q.stat, target: n, base: r.stats[q.stat] || 0, text: q.text.replace('{n}', n), reward: rng.pick(TTH.QuestRewards) });
    }
  }

  function questProgress(q) {
    return Math.min(q.target, (G.run.stats[q.stat] || 0) - q.base);
  }

  function claimQuest(i) {
    const r = G.run;
    const q = r.quests[i];
    if (!q || questProgress(q) < q.target) return;
    giveReward(q.reward, q.tutorial ? 1 : 1 + r.station / 12 + (r.journey - 1) * 0.5);
    if (q.tutorial) G.meta.tutorial++;
    r.quests.splice(i, 1);
    refillQuests();
    log(`Zadanie wykonane: ${rewardText(q.reward)}.`, 'good');
    bus.emit('sfx', 'coin');
  }

  /* ---------- wydarzenia losowe ---------- */

  function applyFx(fx) {
    const r = G.run;
    (fx || []).forEach((f) => {
      switch (f.t) {
        case 'item': add(f.id, f.n); break;
        case 'passengers':
          if (f.n > 0) addPassengers(f.n);
          else removeRandomPassengers(-f.n);
          break;
        case 'loyalty': r.workers.forEach((w) => (w.loyalty = clamp(w.loyalty + f.n, 0, 100))); break;
        case 'favor': r.favor = clamp(r.favor + f.n, -5, 5); break;
        case 'bond': if (r.pet) r.pet.bond += f.n; break;
        case 'echoes': G.meta.echoes += f.n; G.meta.totalEchoes += f.n; break;
        case 'limb': {
          const parts = Object.keys(r.body).filter((k) => r.body[k] !== 'lost');
          if (parts.length) {
            const p = rng.pick(parts);
            r.body[p] = 'lost';
            log(`Tracisz: ${TTH.BodyParts[p].name}.`, 'bad');
          }
          break;
        }
        case 'trainBreak': {
          const parts = builtParts();
          if (parts.length) {
            const p = rng.pick(parts);
            r.train[p].broken = true;
            log(`Uszkodzone: ${TTH.TrainParts.find((d) => d.id === p).name}.`, 'bad');
          }
          break;
        }
        case 'buff': r.buffs.push({ id: f.id, t: f.dur, mag: f.mag }); break;
        case 'worker': {
          const p = TTH.makePassenger(f.job);
          if (r.workers.length < S.albumCap) {
            p.seat = -1;
            r.passengers.push(p);
            photoFree(p.id);
          } else {
            p.seat = freeSeat();
            r.passengers.push(p);
          }
          break;
        }
        case 'loseWorker':
          if (r.workers.length) r.workers.splice(rng.int(0, r.workers.length - 1), 1);
          break;
        case 'spawnVermin':
          for (let i = 0; i < f.n; i++) spawnVermin();
          break;
        default: break;
      }
    });
    calc();
  }

  function photoFree(pid) {
    const r = G.run;
    const i = r.passengers.findIndex((p) => p.id === pid);
    if (i < 0) return;
    const p = r.passengers.splice(i, 1)[0];
    r.workers.push({
      id: p.id, name: p.name, job: p.job, age: p.age, world: p.world, quirk: p.quirk,
      level: 1, loyalty: Math.min(100, 55 + 6 * mu('m_loyal')),
      photoLook: Object.assign({}, p.look), look: Object.assign({}, p.look),
      traitor: false, hinted: false, changedAt: 0,
    });
  }

  function maybeEvent(dt) {
    const r = G.run;
    r.timers.event -= dt;
    if (r.timers.event > 0) return;
    r.timers.event = rng.int(50, 100);
    const eligible = TTH.Events.filter((e) => (e.phase === 'any' || e.phase === r.phase) && r.station >= (e.minStation || 0) && !(e.once && r.eventSeen[e.id]));
    if (!eligible.length) return;
    const ev = rng.weighted(eligible, (e) => e.weight || 1);
    r.eventId = ev.id;
    r.eventSeen[ev.id] = true;
    bus.emit('event', ev);
    bus.emit('sfx', 'door');
  }

  function canChoose(choice) {
    if (choice.cost && !has(choice.cost)) return false;
    if (choice.needsJob && !hasJob(choice.needsJob)) return false;
    return true;
  }

  function eventChoice(index) {
    const r = G.run;
    const ev = TTH.Events.find((e) => e.id === r.eventId);
    if (!ev) return null;
    const ch = ev.choices[index];
    if (!ch || !canChoose(ch)) return null;
    if (ch.cost) spend(ch.cost);
    const out = rng.weighted(ch.outcomes, (o) => o.w || 1);
    applyFx(out.fx);
    r.eventId = null;
    return out;
  }

  /* ---------- przebieg podróży ---------- */

  function kindOf(st) {
    return G.run.flags.allBlack && st.kind === 'safe' ? 'black' : st.kind;
  }

  function legDuration() {
    return rng.int(22, 34) * S.legMul;
  }

  function depart() {
    const r = G.run;
    r.phase = 'travel';
    r.t = 0;
    r.legDur = legDuration();
    r.loot.length = 0;
    r.lootPlan = 0;
    bus.emit('depart', { station: r.station });
    bus.emit('sfx', 'whistle');
    TTH.Save.save();
  }

  function departNow() {
    if (G.run && G.run.phase === 'stop' && !G.run.eventId) depart();
  }

  function arrive() {
    const r = G.run;
    r.station++;
    r.stats.stations++;
    G.meta.stats.stations++;
    G.meta.bestStation = Math.max(G.meta.bestStation, r.station);
    r.vermin.length = 0;
    r.loot.length = 0;
    const st = TTH.stationAt(r.station);
    const kind = kindOf(st);
    if (kind === 'safe') enterStop();
    else if (kind === 'black') enterBlack();
    else enterDemon();
    bus.emit('arrive', { station: r.station, st, kind });
    checkChallenge();
  }

  function enterStop() {
    const r = G.run;
    r.phase = 'stop';
    r.stopDur = r.stopLeft = S.stopDur;
    const off = removeRandomPassengers(rng.int(0, 2));
    const om = omen().mods || {};
    const on = addPassengers(Math.max(0, rng.int(1, 4) + Math.floor(partL('ogrzewanie') * 0.34) + Math.floor(workerLevels('konduktor') * 0.5) + Math.round(om.board || 0)));
    const fare = r.passengers.length * 0.6 * S.fareMul;
    add('pieniadze', fare);

    let unpaid = 0;
    r.workers.forEach((w) => {
      const c = { pieniadze: 2 * w.level };
      if (has(c)) {
        spend(c);
        if (w.loyalty < 85) w.loyalty += 2;
      } else {
        w.loyalty = Math.max(0, w.loyalty - 10);
        unpaid++;
      }
    });
    if (unpaid) log(`Nie stać cię na utrzymanie ${unpaid} pracowników. Lojalność spada.`, 'bad');

    if (hasJob('mechanik') && r.items.czesci >= 1) {
      const broken = Object.keys(r.train).filter((k) => r.train[k].broken);
      if (broken.length) {
        repairPart(broken[0]);
        log(`Mechanik naprawił: ${TTH.TrainParts.find((d) => d.id === broken[0]).name}.`, 'good');
      }
    }
    r.lootPlan = 6 + gear('siatka');
    r.lootGap = 0.2;
    log(`Wysiada ${off}, wsiada ${on}. Bilety: +${TTH.fmt(fare)}.`, 'info');
  }

  function enterBlack() {
    const r = G.run;
    r.phase = 'black';
    r.blackT = 0;
    r.blackDone = false;
    r.blackDur = 5.5;
    r.lootPlan = 3;
    r.lootGap = 1.6;
  }

  function applyBlack() {
    const r = G.run;
    const om = omen().mods || {};
    const base = rng.weighted([0, 1, 2, 3, 4, 5, 6, 7], (n) => [1, 3, 5, 5, 3, 2, 1, 1][n]);
    const calm = buff('calm');
    const vanishN = Math.max(0, Math.round((base + (om.vanish || 0) + (r.journey - 1) * 0.8 - partL('lampy') * 0.4) * (1 - Math.min(0.9, calm))));
    const appearN = rng.weighted([0, 1, 2, 3, 4, 5], (n) => [2, 4, 5, 4, 2, 1][n]);
    const gone = removeRandomPassengers(vanishN);
    const came = addPassengers(appearN);

    let changed = 0;
    r.passengers.forEach((p) => {
      if (rng.chance(0.28)) {
        p.look = TTH.mutateLook(p.look, false);
        p.changedAt = r.station;
        changed++;
      }
    });

    let traitors = 0;
    r.workers.forEach((w) => {
      if (w.traitor) return;
      const mult = TTH.Jobs[w.job].betray || 1;
      const p = 0.25 * Math.max(0.15, 1 - w.loyalty / 100) * mult * (1 - S.vigil);
      if (rng.chance(p)) {
        w.traitor = true;
        w.look = TTH.mutateLook(w.look, true);
        w.changedAt = r.station;
        w.hinted = rng.chance(S.vigil);
        traitors++;
        if (w.hinted) log(`Twoje zwierzę warczy na portret: ${w.name}.`, 'bad');
      }
    });

    const rot = r.items.mieso * S.spoil;
    add('mieso', -rot);

    bus.emit('blackSummary', { gone, came, changed, traitors, rot });
    log(`Czarny przystanek. Zniknęło ${gone}, pojawiło się ${came}, ${changed} wygląda inaczej.`, 'bad');
  }

  /* ---------- demon ---------- */

  function meatPrice() {
    const r = G.run;
    return Math.max(2, 4 + 2 * (r.journey - 1) + Math.floor(r.station / 15) - (known('powstanie') ? 1 : 0) - Math.floor(workerLevels('kucharz') / 2));
  }

  function meatChance() {
    const r = G.run;
    if (r.flags.noMeat) return 0;
    const om = omen().mods || {};
    return clamp(0.55 + r.favor * 0.05 + (known('przeszlosc') ? 0.15 : 0) + (om.meatAccept || 0), 0.1, 0.95);
  }

  function gameChance() {
    const r = G.run;
    const om = omen().mods || {};
    return clamp(0.28 + 0.07 * (r.journey - 1) + (om.gameChance || 0) - r.favor * 0.02, 0.15, 0.7);
  }

  function builtParts() {
    const r = G.run;
    return Object.keys(r.train).filter((k) => r.train[k].level > 0 && !r.train[k].broken && k !== 'klucz');
  }

  function pickStake() {
    const r = G.run;
    const alive = (kind) => Object.keys(r.body).filter((k) => TTH.BodyParts[k].kind === kind && r.body[k] !== 'lost');
    const opts = [];
    if (alive('limb').length) opts.push({ kind: 'limb', w: 40 });
    if (builtParts().length) opts.push({ kind: 'train', w: 30 });
    if (alive('innards').length) opts.push({ kind: 'innards', w: 20 });
    if (r.demonVisits >= 3) opts.push({ kind: 'life', w: 8 + r.journey * 5 });
    const o = opts.length ? rng.weighted(opts, (x) => x.w) : { kind: 'life' };
    if (o.kind === 'life') return { kind: 'life', label: 'Życie' };
    if (o.kind === 'train') {
      const id = rng.pick(builtParts());
      return { kind: 'train', id, label: TTH.TrainParts.find((d) => d.id === id).name };
    }
    const id = rng.pick(alive(o.kind));
    return { kind: o.kind, id, label: TTH.BodyParts[id].name };
  }

  function say(listName) {
    const l = TTH.Story.lines[listName];
    return l && l.length ? rng.pick(l) : '';
  }

  function enterDemon() {
    const r = G.run;
    r.phase = 'demon';
    r.demonVisits++;
    r.stats.demonVisits++;
    G.meta.stats.demonVisits++;
    const hurt = Object.values(r.body).some((s) => s === 'lost');
    const canFinal = r.train.klucz && r.train.klucz.level > 0 && BASE_TOPICS.every(known);
    r.demon = { stage: 'greet', line: say(hurt ? 'greetHurt' : 'greet'), dice: null, need: 0, mode: null, meat: null, stake: null, gameId: null, story: null, short: 0, rescue: null, reward: null, traitors: [], final: null, canFinal: !!canFinal };
  }

  function gamePerks() {
    const r = G.run;
    return {
      rerolls: (known('dziecinstwo') ? 1 : 0) + (hasJob('hazardzista') ? 1 : 0),
      peek: known('przeszlosc'),
      edge: clamp((known('demon') ? 0.1 : 0) + workerLevels('hazardzista') * 0.03 + Math.max(0, r.favor - 1) * 0.02, 0, 0.4),
      showOdds: known('nauka'),
    };
  }

  function rollDice() {
    const r = G.run;
    const d = r.demon;
    const count = r.flags.dice || 2;
    d.dice = [];
    for (let i = 0; i < count; i++) d.dice.push(rng.int(1, 6));
    const sum = d.dice.reduce((a, b) => a + b, 0);
    d.sum = sum;
    d.hunger = 1 + 0.7 * (r.journey - 1);
    d.need = Math.max(2, Math.round((sum + r.mods.diceMod - mu('m_lead')) * d.hunger) + d.traitors.length * 2);

    const firstLoop = G.meta.loops === 0;
    if (firstLoop && r.demonVisits === 1) d.mode = 'tribute';
    else if (firstLoop && r.demonVisits === 2) d.mode = 'game';
    else d.mode = rng.chance(gameChance()) ? 'game' : 'tribute';

    if (d.mode === 'tribute') {
      const accepted = firstLoop && r.demonVisits === 1 ? true : rng.chance(meatChance());
      d.meat = { accepted: accepted && !r.flags.noMeat, per: meatPrice() };
    } else {
      d.stake = pickStake();
      d.gameId = rng.pick(TTH.Minigames.list).id;
    }
    d.line = say(sum <= 5 ? 'rollLow' : sum <= 9 ? 'rollMid' : 'rollHigh');
    d.stage = 'rolled';
    bus.emit('sfx', 'dice');
  }

  function fillTribute(ids, meatCount) {
    const r = G.run;
    const d = r.demon;
    let need = d.need;
    let meatUsed = 0;
    if (d.meat && d.meat.accepted && meatCount > 0) {
      const maxMeat = Math.floor(r.items.mieso / d.meat.per);
      meatUsed = clamp(meatCount, 0, Math.min(need, maxMeat));
      add('mieso', -meatUsed * d.meat.per);
      need -= meatUsed;
      if (meatUsed) r.stats.meatTributes++;
    }
    const chosen = ids.slice(0, need);
    r.passengers = r.passengers.filter((p) => !chosen.includes(p.id));
    need -= chosen.length;
    if (need > 0) need -= removeRandomPassengers(need);
    r.stats.tributePaid += d.need - need;
    G.meta.stats.tribute += d.need - need;
    d.short = need;
    d.line = say(need > 0 ? 'shortPaid' : meatUsed === d.need ? 'meatYes' : 'paid');
    if (need > 0) {
      resolveShortage();
    } else {
      toStory();
    }
  }

  function autoPay() {
    const r = G.run;
    const d = r.demon;
    let meat = 0;
    if (d.meat && d.meat.accepted) meat = Math.min(d.need, Math.floor(r.items.mieso / d.meat.per));
    const order = r.passengers.slice().sort((a, b) => (a.job === 'pomocnik' ? 0 : 1) - (b.job === 'pomocnik' ? 0 : 1));
    fillTribute(order.slice(0, d.need - meat).map((p) => p.id), meat);
  }

  function bodyLeft() {
    const r = G.run;
    return Object.keys(r.body).filter((k) => r.body[k] !== 'lost');
  }

  function resolveShortage() {
    const r = G.run;
    const d = r.demon;
    if (d.short <= 0) return toStory();
    if (!r.workers.length && r.items.osobliwosci < 1 && !bodyLeft().length) return die('tribute');
    d.stage = 'shortage';
  }

  function applyStakeLoss() {
    const r = G.run;
    const d = r.demon;
    const s = d.stake;
    if (s.kind === 'life') {
      if (r.items.drugi_bilet >= 1) {
        d.rescue = { item: 'drugi_bilet', stake: s };
        d.stage = 'rescue';
      } else {
        die('life');
      }
      return;
    }
    if (s.kind === 'train') {
      r.train[s.id].broken = true;
      if (r.items.czesci >= 1) { d.rescue = { item: 'czesci', stake: s }; d.stage = 'rescue'; } else d.stage = 'game_lost';
    } else {
      r.body[s.id] = 'lost';
      const item = s.kind === 'limb' ? 'proteza' : 'organ';
      if (r.items[item] >= 1) { d.rescue = { item, stake: s }; d.stage = 'rescue'; } else d.stage = 'game_lost';
    }
    calc();
  }

  function nextFragment() {
    const Story = TTH.Story;
    const seen = G.meta.story.seen;
    const eligible = Story.fragments.filter((f) => {
      if (seen[f.id]) return false;
      const gate = f.gate || {};
      if ((gate.minLoops || 0) * 2 > G.meta.loops) return false;
      if ((gate.needTopics || []).some((t) => !known(t))) return false;
      return !Story.fragments.some((o) => o.topic === f.topic && o.order < f.order && !seen[o.id]);
    });
    if (!eligible.length) return null;
    const minOrder = Math.min(...eligible.map((f) => f.order));
    return rng.pick(eligible.filter((f) => f.order === minOrder));
  }

  function toStory() {
    const d = G.run.demon;
    if (!d) return;
    const f = nextFragment();
    if (!f) return toReward();
    d.story = f.id;
    d.stage = 'story';
  }

  function finishFragment(optIndex) {
    const r = G.run;
    const d = r.demon;
    const f = TTH.Story.fragments.find((x) => x.id === d.story);
    if (!f) return toReward();
    G.meta.story.seen[f.id] = true;
    const opt = f.reply.options[optIndex] || f.reply.options[0];
    r.favor = clamp(r.favor + (opt.favor || 0) + (hasJob('uczony') ? 1 : 0), -5, 5);
    const all = TTH.Story.fragments.filter((x) => x.topic === f.topic);
    if (all.every((x) => G.meta.story.seen[x.id]) && !known(f.topic)) {
      G.meta.knowledge[f.topic] = true;
      bus.emit('knowledge', TTH.Story.topics.find((t) => t.id === f.topic));
    }
    calc();
    d.line = opt.answer;
    d.stage = 'story_answer';
  }

  function toReward() {
    const r = G.run;
    const d = r.demon;
    const n = 1 + (r.station % 15 === 0 ? 1 : 0) + (rng.chance(0.25) ? 1 : 0);
    add('osobliwosci', n);
    d.reward = { n, names: Array.from({ length: n }, () => rng.pick(ODD_NAMES)) };
    d.stage = 'reward';
  }

  function leaveDemon() {
    const r = G.run;
    r.demon = null;
    r.cycles++;
    if (r.cycles >= r.journeyCycles) enterTunnel();
    else depart();
  }

  function enterTunnel() {
    const r = G.run;
    r.phase = 'tunnel';
    const count = 3 + mu('m_boon');
    r.tunnel = { choices: rng.shuffle(TTH.Boons).slice(0, count).map((b) => b.id), line: TTH.rng.pick(TTH.Story.tunnel) };
    r.echoBonus += 10 + r.journey * 4;
    G.meta.bestJourney = Math.max(G.meta.bestJourney, r.journey);
    bus.emit('tunnel', r.tunnel);
  }

  function chooseBoon(id) {
    const r = G.run;
    if (r.phase !== 'tunnel') return;
    const b = TTH.Boons.find((x) => x.id === id);
    if (!b || !r.tunnel.choices.includes(id)) return;
    r.boons.push(id);
    if (b.mods) {
      Object.keys(b.mods).forEach((k) => {
        if (k === 'clickMul' || k === 'meatMul') r.mods[k] *= b.mods[k];
        else r.mods[k] += b.mods[k];
      });
    }
    calc();
    applyFx(b.fx);
    r.journey++;
    r.cycles = 0;
    r.journeyCycles = rng.int(2, 6);
    const others = TTH.Omens.filter((o) => o.id !== r.omenId);
    r.omenId = rng.pick(others).id;
    r.usedHalve = false;
    r.tunnel = null;
    calc();
    log(`Podróż ${r.journey}. Omen: ${omen().name}.`, 'info');
    depart();
  }

  function die(reason) {
    const r = G.run;
    if (!r || r.over) return;
    r.over = true;
    const m = G.meta;
    const raw = r.station * 0.8 + (r.journey - 1) * 12 + r.demonVisits * 2 + r.stats.gamesWon * 4 + r.stats.photos * 1.5 + r.echoBonus;
    const gain = Math.max(1, Math.round(raw * S.echoMul));
    m.echoes += gain;
    m.totalEchoes += gain;
    m.loops++;
    m.keptWorkers = r.workers.filter((w) => !w.traitor).sort((a, b) => b.level - a.level).slice(0, mu('m_keep')).map((w) => Object.assign({}, w, { loyalty: Math.max(60, w.loyalty) }));
    G.death = {
      reason,
      gain,
      station: r.station,
      journey: r.journey,
      kills: r.stats.kills,
      photos: r.stats.photos,
      tribute: r.stats.tributePaid,
      line: rng.pick(TTH.Story.death[reason === 'life' ? 'life' : 'tribute']),
    };
    r.demon = null;
    TTH.Save.save();
    bus.emit('death', G.death);
  }

  function checkChallenge() {
    const r = G.run;
    if (!r.challengeId || G.meta.challengesDone[r.challengeId]) return;
    const c = TTH.Challenges.find((x) => x.id === r.challengeId);
    if (r.station < c.goal) return;
    const m = G.meta;
    m.challengesDone[c.id] = true;
    m.echoes += c.echoes;
    m.totalEchoes += c.echoes;
    Object.keys(c.perk).forEach((k) => (m.challengePerks[k] = (m.challengePerks[k] || 0) + c.perk[k]));
    calc();
    log(`Wyzwanie ukończone: ${c.name}. ${c.perkText}.`, 'good');
    bus.emit('challengeDone', c);
    bus.emit('sfx', 'levelup');
  }

  function nextFinalGame() {
    const d = G.run.demon;
    const used = d.final.used;
    const left = TTH.Minigames.list.filter((g) => !used.includes(g.id));
    d.gameId = rng.pick(left.length ? left : TTH.Minigames.list).id;
    used.push(d.gameId);
    d.stage = 'final_game';
  }

  function demonAct(action, p) {
    const r = G.run;
    const d = r && r.demon;
    if (!d) return;
    p = p || {};
    switch (d.stage + ':' + action) {
      case 'greet:continue':
        d.traitors = r.workers.filter((w) => w.traitor).map((w) => w.id);
        if (d.traitors.length) {
          d.loot = betray(d.traitors);
          d.line = say('traitor');
          d.stage = 'betrayal';
        } else {
          d.stage = 'roll';
        }
        break;
      case 'greet:final':
        d.line = say('finalInvite');
        d.stage = 'final_offer';
        break;
      case 'final_offer:accept':
        d.final = { wins: 0, losses: 0, used: [] };
        d.stake = { kind: 'life', label: 'Życie' };
        nextFinalGame();
        break;
      case 'final_offer:decline':
        d.stage = 'roll';
        break;
      case 'betrayal:continue':
        d.stage = 'roll';
        break;
      case 'roll:roll':
        rollDice();
        break;
      case 'rolled:continue':
        if (d.mode === 'tribute') {
          if (!r.passengers.length && !(d.meat && d.meat.accepted && r.items.mieso >= d.meat.per)) {
            d.short = d.need;
            d.line = say('shortPaid');
            resolveShortage();
          } else if (autoOn('tribute')) {
            autoPay();
          } else {
            d.line = say(d.meat && d.meat.accepted ? 'meatYes' : 'meatNo');
            d.stage = 'tribute';
          }
        } else {
          d.line = say('gameInvite');
          d.stage = 'game_offer';
        }
        break;
      case 'tribute:halve':
        if (known('ukochana') && !r.usedHalve) {
          r.usedHalve = true;
          d.need = Math.ceil(d.need / 2);
          d.halved = true;
        }
        break;
      case 'tribute:pay':
        fillTribute(p.ids || [], p.meat || 0);
        break;
      case 'shortage:worker': {
        const i = r.workers.findIndex((w) => w.id === p.id);
        if (i >= 0) { r.workers.splice(i, 1); d.short--; calc(); resolveShortage(); }
        break;
      }
      case 'shortage:osobliwosc':
        if (r.items.osobliwosci >= 1) { add('osobliwosci', -1); d.short--; resolveShortage(); }
        break;
      case 'shortage:body': {
        const left = bodyLeft();
        if (left.length) {
          const part = rng.pick(left);
          r.body[part] = 'lost';
          d.short = Math.max(0, d.short - 3);
          log(`Demon bierze: ${TTH.BodyParts[part].name}.`, 'bad');
          calc();
          bus.emit('sfx', 'thunk');
          resolveShortage();
        }
        break;
      }
      case 'game_offer:continue':
        d.stage = 'game';
        break;
      case 'game:result':
        if (p.win) {
          r.stats.gamesWon++;
          G.meta.stats.gamesWon++;
          add('osobliwosci', 1);
          d.line = say('win');
          d.stage = 'game_win';
        } else {
          r.stats.gamesLost++;
          G.meta.stats.gamesLost++;
          d.line = say('lose');
          applyStakeLoss();
        }
        break;
      case 'game_win:continue':
      case 'game_lost:continue':
        toStory();
        break;
      case 'rescue:use': {
        const res = d.rescue;
        add(res.item, -1);
        if (res.stake.kind === 'train') r.train[res.stake.id].broken = false;
        else if (res.stake.kind !== 'life') r.body[res.stake.id] = 'ok';
        d.line = say('rescue');
        calc();
        if (d.final) {
          d.final.losses = Math.max(0, d.final.losses - 1);
          d.stage = 'final_between';
        } else {
          d.stage = 'game_lost';
        }
        bus.emit('sfx', 'good');
        break;
      }
      case 'rescue:decline':
        if (d.rescue.stake.kind === 'life') die('life');
        else d.stage = 'game_lost';
        break;
      case 'story:reply':
        finishFragment(p.i || 0);
        break;
      case 'story_answer:continue':
        toReward();
        break;
      case 'reward:continue':
        leaveDemon();
        break;
      case 'final_game:result':
        if (p.win) d.final.wins++;
        else d.final.losses++;
        if (d.final.wins >= 2) {
          G.meta.part1Done = true;
          d.stage = 'victory';
          TTH.Save.save();
          bus.emit('ending', {});
        } else if (d.final.losses >= 2) {
          if (r.items.drugi_bilet >= 1) {
            d.rescue = { item: 'drugi_bilet', stake: d.stake };
            d.stage = 'rescue';
          } else {
            die('life');
          }
        } else {
          d.line = p.win ? say('win') : say('lose');
          d.stage = 'final_between';
        }
        break;
      case 'final_between:continue':
        nextFinalGame();
        break;
      case 'victory:continue':
        leaveDemon();
        break;
      default:
        break;
    }
    bus.emit('demon', d);
  }

  function betray(ids) {
    const r = G.run;
    const stolen = {};
    ids.forEach((id) => {
      const i = r.workers.findIndex((w) => w.id === id);
      if (i < 0) return;
      r.workers.splice(i, 1);
      ['pieniadze', 'kartki', 'gwozdzie', 'sprezyny', 'plyty', 'kable', 'mieso'].forEach((k) => {
        const n = r.items[k] * rng.next() * 0.3;
        add(k, -n);
        stolen[k] = (stolen[k] || 0) + n;
      });
    });
    r.favor = clamp(r.favor - ids.length, -5, 5);
    calc();
    return stolen;
  }

  /* ---------- nagrody dzienne i offline ---------- */

  function dateStr(d) {
    return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
  }

  function dailyStatus() {
    const m = G.meta;
    const today = dateStr(new Date());
    const y = new Date();
    y.setDate(y.getDate() - 1);
    const can = m.daily.last !== today;
    const continues = m.daily.last === dateStr(y);
    const streak = can ? (continues ? m.daily.streak : 0) : m.daily.streak - 1;
    return { can, day: ((streak % 7) + 7) % 7, streak };
  }

  function claimDaily() {
    const m = G.meta;
    const st = dailyStatus();
    if (!st.can) return null;
    const rw = TTH.DailyRewards[st.day];
    Object.keys(rw).forEach((k) => {
      if (k === 'echoes') {
        m.echoes += rw[k];
        m.totalEchoes += rw[k];
      } else if (G.run && !G.run.over) add(k, rw[k]);
      else m.pending[k] = (m.pending[k] || 0) + rw[k];
    });
    m.daily.last = dateStr(new Date());
    m.daily.streak = st.streak + 1;
    TTH.Save.save();
    return rw;
  }

  function computeOffline() {
    const m = G.meta;
    const r = G.run;
    if (!r || r.over || !m.savedAt) return null;
    const elapsed = (Date.now() - m.savedAt) / 1000;
    if (elapsed < 120) return null;
    calc();
    const cap = (8 + 2 * mu('m_offline')) * 3600;
    const sec = Math.min(elapsed, cap);
    const mult = 0.5 * (1 + 0.05 * mu('m_offline'));
    const gains = {};
    const rates = productionRates();
    Object.keys(rates).forEach((k) => (gains[k] = rates[k] * sec * mult));
    const rolls = S.auto * sec * mult;
    const table = TTH.LootTables.car;
    const totalW = table.reduce((a, e) => a + e.w, 0);
    table.forEach((e) => {
      const scale = TTH.Items[e.id].flat ? 1 : S.autoPower * S.qty;
      gains[e.id] = (gains[e.id] || 0) + rolls * (e.w / totalW) * ((e.min + e.max) / 2) * scale;
    });
    Object.keys(gains).forEach((k) => {
      if (gains[k] < 0.5) delete gains[k];
    });
    if (!Object.keys(gains).length) return { sec, gains: null };
    return { sec, gains };
  }

  function applyOffline(res) {
    if (res && res.gains) Object.keys(res.gains).forEach((k) => add(k, res.gains[k]));
  }

  /* ---------- Pamięć ---------- */

  function metaCost(def) {
    return Math.ceil(def.base * Math.pow(def.growth, mu(def.id)));
  }

  function buyMeta(id) {
    const def = TTH.MetaUpgrades.find((u) => u.id === id);
    if (!def || mu(id) >= def.max) return false;
    const c = metaCost(def);
    if (G.meta.echoes < c) return false;
    G.meta.echoes -= c;
    G.meta.upgrades[id] = mu(id) + 1;
    if (G.run && !G.run.over) calc();
    TTH.Save.save();
    bus.emit('sfx', 'levelup');
    return true;
  }

  function toggleAuto(key) {
    G.meta.auto[key] = G.meta.auto[key] === false;
  }

  /* ---------- główna pętla ---------- */

  function startRun(opts) {
    G.run = TTH.newRun(opts || {});
    G.death = null;
    calc();
    addPassengers(16 + 2 * mu('m_pass'));
    const pool = G.run.passengers;
    if (!pool.some((p) => p.job === 'inzynier')) pool[0].job = 'inzynier';
    if (!pool.some((p) => p.job === 'zlomiarz')) pool[1].job = 'zlomiarz';
    refillQuests();
    calc();
    log(`Omen tej podróży: ${omen().name}.`, 'info');
    TTH.Save.save();
  }

  function resume() {
    calc();
    refillQuests();
  }

  function tick(dt) {
    const r = G.run;
    if (!r || r.over) return;
    calc();
    if (r.eventId) return;
    if (r.phase === 'demon' || r.phase === 'tunnel') return;

    r.time += dt;
    for (let i = r.buffs.length - 1; i >= 0; i--) {
      r.buffs[i].t -= dt;
      if (r.buffs[i].t <= 0) r.buffs.splice(i, 1);
    }
    if (r.pet && r.pet.moodT > 0) r.pet.moodT -= dt;
    production(dt);
    automation(dt);
    updateLoot(dt);
    refillQuests();

    if (r.lootPlan > 0) {
      r.lootGap -= dt;
      if (r.lootGap <= 0) {
        r.lootPlan--;
        r.lootGap = r.phase === 'stop' ? 1.1 : 1.3;
        spawnLoot(currentTable());
      }
    }

    if (r.phase === 'travel') {
      r.t += dt;
      r.timers.vermin -= dt * S.verminMul;
      if (r.timers.vermin <= 0) {
        r.timers.vermin = 2.5 + rng.next() * 3;
        spawnVermin();
      }
      r.timers.loot -= dt;
      if (r.timers.loot <= 0) {
        r.timers.loot = rng.int(9, 16);
        spawnLoot('car');
      }
      updateVermin(dt);
      updateNeeds(dt);
      maybeEvent(dt);
      if (r.t >= r.legDur) arrive();
    } else if (r.phase === 'stop') {
      r.stopLeft -= dt;
      updateNeeds(dt);
      maybeEvent(dt * 0.4);
      if (r.stopLeft <= 0) depart();
    } else if (r.phase === 'black') {
      r.blackT += dt;
      if (!r.blackDone && r.blackT >= 1.4) {
        r.blackDone = true;
        applyBlack();
      }
      if (r.blackT >= r.blackDur) depart();
    }
  }

  function view() {
    const r = G.run;
    if (!r) return null;
    const st = TTH.stationAt(r.phase === 'travel' ? r.station + 1 : Math.max(1, r.station));
    const kind = kindOf(st);
    let blackout = 0;
    if (r.phase === 'black') {
      const t = r.blackT;
      const end = r.blackDur - t;
      blackout = clamp(Math.min(t / 0.7, end / 0.7), 0, 1);
    }
    const travelT = r.phase === 'travel' ? clamp(r.t / r.legDur, 0, 1) : 0;
    let mood = 'idle';
    if (r.pet) {
      if (r.pet.moodT > 0) mood = 'happy';
      else if (r.vermin.length && r.pet.hunt > 0) mood = 'hunt';
      else if (r.workers.some((w) => w.traitor && w.hinted)) mood = 'alert';
    }
    return {
      phase: r.phase,
      stationKind: kind,
      worldId: st.world,
      travelT,
      dayT: (r.time / 18) % 1,
      blackout,
      demon: r.phase === 'demon' ? 1 : 0,
      tension: r.phase === 'travel' && kind === 'demon' ? travelT : r.phase === 'black' ? 0.6 : 0,
      passengers: r.passengers.map((p) => ({ id: p.id, look: p.look, seat: p.seat, need: !!p.need, changedAt: p.changedAt })),
      vermin: r.vermin,
      loot: r.loot,
      pet: r.pet ? { kind: r.pet.kind, mood } : null,
      dim: !!(r.train.lampy && r.train.lampy.broken),
      reduced: !!TTH.reducedMotion,
    };
  }

  function odds() {
    const r = G.run;
    return [
      { name: 'Trafienie krytyczne', value: S.crit, fmt: 'pct' },
      { name: 'Demon przyjmie mięso', value: meatChance(), fmt: 'pct' },
      { name: 'Demon zażąda gry', value: gameChance(), fmt: 'pct' },
      { name: 'Czujność', value: S.vigil, fmt: 'pct' },
      { name: 'Cena mięsa za pasażera', value: meatPrice(), fmt: 'num' },
      { name: 'Psucie mięsa na czarnej stacji', value: S.spoil, fmt: 'pct' },
      { name: 'Znikający na czarnej stacji (średnio)', value: Math.max(0, 2.9 + (omen().mods.vanish || 0) + (r.journey - 1) * 0.8 - partL('lampy') * 0.4), fmt: 'num1' },
      { name: 'Przychylność demona', value: r.favor, fmt: 'num' },
    ];
  }

  return {
    startRun, resume, tick, view, odds, omen, calc, die, S: () => S,
    clickCar, clickVermin, clickLoot, clickPet, clickNeed, giveNeed, departNow,
    photo, expose, levelWorker, giftWorker, levelCost,
    buyGear, gearCost, buyPart, partCost, partBlock, repairPart, craft, craftCost, fitBody, healBody,
    petBuy, petCost, petFeed,
    questProgress, claimQuest,
    canChoose, eventChoice, chooseBoon,
    demonAct, gamePerks, autoOn, bodyLeft, hasJob, has, rewardText, known, BASE_TOPICS,
    dailyStatus, claimDaily, computeOffline, applyOffline,
    metaCost, buyMeta, toggleAuto,
  };
})();
