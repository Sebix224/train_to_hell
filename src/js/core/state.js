/* Stan gry, generowanie ludzi, zapis. */
TTH.G = { meta: null, run: null, death: null };

TTH.newMeta = function () {
  return {
    version: 1,
    echoes: 0,
    totalEchoes: 0,
    loops: 0,
    bestStation: 0,
    bestJourney: 0,
    upgrades: {},
    story: { seen: {} },
    knowledge: {},
    challengesDone: {},
    challengePerks: {},
    keptWorkers: [],
    daily: { last: '', streak: 0 },
    pending: {},
    part1Done: false,
    auto: {},
    settings: { muted: false },
    stats: { clicks: 0, kills: 0, photos: 0, tribute: 0, gamesWon: 0, gamesLost: 0, demonVisits: 0, stations: 0 },
    tutorial: 0,
    uid: 1,
    seenIntro: false,
    savedAt: 0,
  };
};

TTH.makeLook = function () {
  const r = TTH.rng;
  const gender = r.chance(0.5) ? 'f' : 'm';
  return {
    gender,
    age: r.weighted([0, 1, 2], (a) => [3, 5, 3][a]),
    skin: r.int(0, 4),
    hair: r.int(0, 6),
    hairStyle: r.int(0, 5),
    top: r.int(0, 7),
    topStyle: r.int(0, 3),
    pants: r.int(0, 5),
    hat: r.chance(0.3) ? r.int(0, 3) : -1,
    glasses: r.chance(0.2) ? 1 : 0,
    beard: gender === 'm' && r.chance(0.3) ? 1 : 0,
  };
};

/* Zmienia wygląd. strong = zmiana, którą gracz ma szansę wypatrzyć na zdjęciu */
TTH.mutateLook = function (look, strong) {
  const r = TTH.rng;
  const out = Object.assign({}, look);
  const fields = strong ? ['hat', 'top', 'hairStyle', 'glasses', 'hair', 'age'] : ['hat', 'top', 'topStyle', 'age', 'glasses'];
  const count = strong ? r.int(1, 2) : 1;
  r.shuffle(fields).slice(0, count).forEach((f) => {
    if (f === 'hat') out.hat = out.hat === -1 ? r.int(0, 3) : -1;
    else if (f === 'top') out.top = (out.top + r.int(1, 7)) % 8;
    else if (f === 'topStyle') out.topStyle = (out.topStyle + r.int(1, 3)) % 4;
    else if (f === 'hairStyle') out.hairStyle = (out.hairStyle + r.int(1, 5)) % 6;
    else if (f === 'hair') out.hair = (out.hair + r.int(1, 6)) % 7;
    else if (f === 'glasses') out.glasses = out.glasses ? 0 : 1;
    else if (f === 'age') out.age = out.age === 2 ? 1 : out.age + 1;
  });
  return out;
};

TTH.makeName = function (gender) {
  const P = TTH.People;
  const r = TTH.rng;
  if (r.chance(0.14) && P.otherworld.length) return r.pick(P.otherworld);
  const first = r.pick(gender === 'f' ? P.f : P.m);
  const s = r.pick(P.surnames);
  return first + ' ' + (typeof s === 'string' ? s : s[gender]);
};

TTH.makePassenger = function (forcedJob) {
  const r = TTH.rng;
  const meta = TTH.G.meta;
  const look = TTH.makeLook();
  const jobIds = Object.keys(TTH.Jobs);
  const job = forcedJob || r.weighted(jobIds, (j) => TTH.Jobs[j].weight);
  const ageNum = look.age === 0 ? r.int(17, 29) : look.age === 1 ? r.int(30, 58) : r.int(59, 88);
  return {
    id: meta.uid++,
    name: TTH.makeName(look.gender),
    job,
    age: ageNum,
    world: r.pick(TTH.People.worlds).id,
    quirk: r.pick(TTH.People.quirks),
    look,
    seat: -1,
    need: null,
    changedAt: 0,
  };
};

TTH.newRun = function (opts) {
  const G = TTH.G;
  const meta = G.meta;
  const r = TTH.rng;
  const mu = (id) => meta.upgrades[id] || 0;
  const ch = opts.challengeId ? TTH.Challenges.find((c) => c.id === opts.challengeId) : null;
  const flags = ch ? ch.flags : {};

  const items = {};
  Object.keys(TTH.Items).forEach((k) => (items[k] = 0));
  items.kartki = 15 + 25 * mu('m_items');
  items.gwozdzie = 15 + 25 * mu('m_items');
  items.sprezyny = 6 * mu('m_items');
  items.film = 2 + mu('m_film');
  items.mieso = 8 + 6 * mu('m_meat');
  items.pieniadze = 30;
  if (mu('m_ticket')) items.drugi_bilet = 1;

  Object.keys(meta.pending).forEach((k) => {
    items[k] = (items[k] || 0) + meta.pending[k];
  });
  meta.pending = {};

  let pet = null;
  if (!flags.noPet) {
    const start = mu('m_pet');
    pet = { kind: opts.pet || 'cat', bond: 0, collect: start, hunt: start, watch: start, moodT: 0, bought: 0 };
    pet[TTH.PetSpecies[pet.kind].bonus] += 1;
  }

  const body = {};
  Object.keys(TTH.BodyParts).forEach((k) => (body[k] = 'ok'));
  (flags.startLost || []).forEach((k) => (body[k] = 'lost'));

  const run = {
    station: 0,
    journey: 1,
    cycles: 0,
    journeyCycles: r.int(2, 6),
    omenId: r.pick(TTH.Omens).id,
    phase: 'travel',
    t: 0,
    legDur: 16,
    time: 0,
    stopLeft: 0,
    stopDur: 0,
    blackT: 0,
    blackDur: 5.5,
    blackDone: false,
    items,
    passengers: [],
    workers: [],
    pet,
    body,
    gear: {},
    train: {},
    mods: { clickMul: 1, meatMul: 1, capacity: 0, crit: 0, diceMod: 0, auto: 0 },
    boons: [],
    vermin: [],
    loot: [],
    buffs: [],
    quests: [],
    favor: 0,
    demonVisits: 0,
    demon: null,
    tunnel: null,
    eventId: null,
    eventSeen: {},
    usedHalve: false,
    challengeId: ch ? ch.id : null,
    flags,
    over: false,
    echoBonus: 0,
    timers: { vermin: 3, loot: 8, need: 22, event: r.int(40, 70), trap: 0, auto: 0 },
    autoAcc: 0,
    lootPlan: 0,
    lootGap: 0,
    stats: { clicks: 0, kills: 0, stations: 0, lootTaken: 0, photos: 0, needs: 0, petLevels: 0, builds: 0, gamesWon: 0, gamesLost: 0, meatTributes: 0, exposed: 0, gearBought: 0, demonVisits: 0, tributePaid: 0 },
  };

  // Kto pamięta portret, zaczyna z nim w albumie
  (meta.keptWorkers || []).slice(0, mu('m_keep')).forEach((w) => run.workers.push(Object.assign({}, w, { traitor: false, hinted: false, changedAt: 0, look: Object.assign({}, w.photoLook) })));
  return run;
};

/* Zapis lokalny + opcjonalna kopia w chmurze, gdy gra działa jako opublikowana strona */
TTH.Save = (function () {
  const KEY = 'tth.save.v1';
  let doc = null;
  let lastRemote = 0;

  function serialize() {
    const G = TTH.G;
    G.meta.savedAt = Date.now();
    let run = null;
    if (G.run && !G.run.over) {
      run = Object.assign({}, G.run, { vermin: [], loot: [] });
      if (run.demon && (run.demon.stage === 'game' || run.demon.stage === 'final_game')) {
        run.demon = Object.assign({}, run.demon, { stage: run.demon.stage === 'game' ? 'game_offer' : 'final_between' });
      }
    }
    return JSON.stringify({ meta: G.meta, run });
  }

  function apply(text) {
    const data = JSON.parse(text);
    if (!data || !data.meta || data.meta.version !== 1) return false;
    const blank = TTH.newMeta();
    TTH.G.meta = Object.assign(blank, data.meta);
    TTH.G.run = data.run;
    return true;
  }

  return {
    save() {
      const text = serialize();
      try { localStorage.setItem(KEY, text); } catch (e) { /* tryb prywatny */ }
      if (doc && Date.now() - lastRemote > 45000) {
        lastRemote = Date.now();
        doc.set({ text, savedAt: TTH.G.meta.savedAt }).catch(() => {});
      }
    },
    load() {
      try {
        const text = localStorage.getItem(KEY);
        return text ? apply(text) : false;
      } catch (e) {
        return false;
      }
    },
    wipe() {
      try { localStorage.removeItem(KEY); } catch (e) { /* nic */ }
      if (doc) doc.delete().catch(() => {});
    },
    /* Zwraca tekst nowszego zapisu z chmury albo null */
    async connectRemote() {
      if (!window.claude || !window.claude.use) return null;
      const [db, user] = await Promise.all([window.claude.use('db'), window.claude.use('user')]);
      if (!db || !user) return null;
      const id = await user.id();
      if (!id) return null;
      doc = db.collection('data/users/' + id).doc('save');
      const snap = await doc.get();
      const data = snap && (typeof snap.data === 'function' ? snap.data() : snap.data);
      if (data && data.text && data.savedAt > (TTH.G.meta.savedAt || 0) + 60000) return data.text;
      return null;
    },
    apply,
  };
})();
