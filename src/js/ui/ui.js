/* Interfejs DOM: panele, nakładki, stół demona. */
TTH.UI = (function () {
  const G = TTH.G;
  const bus = TTH.bus;
  const fmt = TTH.fmt;
  const Sys = TTH.Systems;
  const $ = (s) => document.querySelector(s);
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  const TABS = [
    ['wagon', 'Wagon'],
    ['album', 'Album'],
    ['pet', 'Zwierzę'],
    ['work', 'Warsztat'],
    ['body', 'Ciało'],
    ['quest', 'Zadania'],
    ['log', 'Dziennik'],
    ['mem', 'Pamięć'],
  ];
  const KIND_LABEL = { safe: 'stacja bezpieczna', black: 'czarny przystanek', demon: 'tu czeka demon' };

  let tab = 'wagon';
  let lastBody = '';
  let lastTabs = '';
  let tribute = { sel: new Set(), meat: 0 };
  let storyPage = 0;
  let demonVisible = false;
  let endingPage = 0;

  /* ---------- obrazki ---------- */

  const portraits = new Map();
  function portraitURL(look, faded) {
    const key = JSON.stringify(look) + (faded ? 'f' : '');
    let u = portraits.get(key);
    if (!u) {
      u = TTH.Sprites.portrait(look, { size: 64, faded }).toDataURL();
      if (portraits.size > 600) portraits.clear();
      portraits.set(key, u);
    }
    return u;
  }
  const icons = {};
  function icon(id, size) {
    if (!icons[id]) icons[id] = TTH.Sprites.item(id, 32).toDataURL();
    const s = size || 18;
    return `<img class="ico" src="${icons[id]}" width="${s}" height="${s}" alt="">`;
  }
  const pets = {};
  function petURL(kind, frame) {
    const k = kind + (frame || 0);
    if (!pets[k]) pets[k] = TTH.Sprites.pet(kind, 96, frame || 0).toDataURL();
    return pets[k];
  }
  const demons = {};
  function demonURL(mood) {
    if (!demons[mood]) demons[mood] = TTH.Sprites.demon(264, mood).toDataURL();
    return demons[mood];
  }
  function costHtml(cost) {
    const items = G.run.items;
    return `<span class="costs">${Object.keys(cost).map((k) => `<span class="cost ${(items[k] || 0) >= cost[k] ? '' : 'short'}" title="${TTH.Items[k].name}">${icon(k, 16)}${fmt(cost[k])}</span>`).join('')}</span>`;
  }
  function rewardHtml(rw) {
    return `<span class="costs">${Object.keys(rw).map((k) => `<span class="cost" title="${k === 'echoes' ? 'Echa' : TTH.Items[k].name}">${icon(k === 'echoes' ? 'echa' : k, 16)}${fmt(rw[k])}</span>`).join('')}</span>`;
  }
  const worldName = (id) => (TTH.People.worlds.find((w) => w.id === id) || { name: '' }).name;

  /* ---------- panele ---------- */

  function panelWagon() {
    const r = G.run;
    const S = Sys.S();
    const canPhoto = r.items.film >= 1 && r.workers.length < S.albumCap && !r.flags.noPhotos;
    const list = r.passengers.slice().sort((a, b) => (b.need ? 1 : 0) - (a.need ? 1 : 0) || (a.job === 'pomocnik' ? 1 : 0) - (b.job === 'pomocnik' ? 1 : 0) || a.id - b.id);
    const rows = list.map((p) => {
      const job = TTH.Jobs[p.job];
      const need = p.need ? `<div class="desc"><span class="tag warn">Prosi</span> ${icon(p.need.item, 14)} ×${p.need.n} ${esc(p.needLine || '')}</div>` : '';
      return `<div class="ticket row">
        <img class="portrait" src="${portraitURL(p.look)}" alt="">
        <div class="grow">
          <h3>${esc(p.name)}</h3>
          <div class="desc"><span class="tag ${p.job === 'pomocnik' ? '' : 'job'}" title="${esc(job.desc)}">${job.name}</span> ${p.age} l. · ${esc(worldName(p.world))}</div>
          <div class="desc">${esc(p.quirk)}</div>${need}
        </div>
        <div class="btns">
          ${p.need ? `<button class="btn lamp" data-a="need" data-id="${p.id}">Daj</button>` : ''}
          <button class="btn" data-a="photo" data-id="${p.id}" ${canPhoto ? '' : 'disabled'}>Zdjęcie</button>
        </div>
      </div>`;
    }).join('');
    return `<div class="note">W wagonie ${r.passengers.length} z ${S.capacity} osób. Zdjęcie kosztuje kliszę i zamyka człowieka w Albumie jako małego pracownika, który nie zniknie na czarnej stacji. Klisz: ${fmt(r.items.film)}. Album: ${r.workers.length}/${S.albumCap}.</div>${rows || '<div class="note">Wagon jest pusty. Demon tego nie doceni.</div>'}`;
  }

  function panelAlbum() {
    const r = G.run;
    const S = Sys.S();
    if (!r.workers.length) return '<div class="note">Album jest pusty. Zrób komuś zdjęcie w zakładce Wagon. Najpierw szukaj inżyniera.</div>';
    const rows = r.workers.map((w) => {
      const job = TTH.Jobs[w.job];
      const c = Sys.levelCost(w);
      return `<div class="ticket">
        <div class="row">
          <div class="pair">
            <figure><img class="portrait" src="${portraitURL(w.photoLook, true)}" alt="">zdjęcie</figure>
            <figure><img class="portrait" src="${portraitURL(w.look)}" alt="">teraz</figure>
          </div>
          <div class="grow">
            <div class="spread"><h3>${esc(w.name)}</h3><span class="lvl">poz. ${w.level}</span></div>
            <div class="desc"><span class="tag job">${job.name}</span> ${w.hinted ? '<span class="stamp">Zwierzę warczy</span>' : ''}</div>
            <div class="desc">${job.desc}</div>
            <div class="meter loyal ${w.loyalty < 35 ? 'low' : ''}"><span style="width:${w.loyalty}%"></span></div>
          </div>
        </div>
        <div class="spread" style="margin-top:6px">
          <div class="btns">
            <button class="btn" data-a="lvl" data-id="${w.id}" ${Sys.has(c) ? '' : 'disabled'}>Awans</button>
            <button class="btn ghost" data-a="gift" data-id="${w.id}" data-n="ubrania" ${r.items.ubrania >= 3 ? '' : 'disabled'} title="+12 lojalności">3 ubrania</button>
            <button class="btn ghost" data-a="gift" data-id="${w.id}" data-n="zloto" ${r.items.zloto >= 1 ? '' : 'disabled'} title="+30 lojalności">1 złoto</button>
            <button class="btn ghost" data-a="expose" data-id="${w.id}" title="Trafna demaskacja daje nagrodę, błędna kosztuje lojalność">Zdemaskuj</button>
          </div>
          ${costHtml(c)}
        </div>
      </div>`;
    }).join('');
    return `<div class="note">Porównaj zdjęcie z obecnym wyglądem. Po czarnej stacji pracownik może być Podmieńcem i sprzeda cię przy demonie. Czujność: ${Math.round(S.vigil * 100)}%.</div>${rows}`;
  }

  function panelPet() {
    const r = G.run;
    if (!r.pet) return '<div class="note">W tym wyzwaniu jesteś sam.</div>';
    const p = r.pet;
    const sp = TTH.PetSpecies[p.kind];
    const branches = Object.keys(TTH.PetBranches).map((b) => {
      const d = TTH.PetBranches[b];
      const c = Sys.petCost(b);
      return `<div class="ticket row">
        <div class="grow"><div class="spread"><h3>${d.name}</h3><span class="lvl">poz. ${p[b]}</span></div><div class="desc">${d.desc}</div></div>
        <button class="btn" data-a="petbuy" data-id="${b}" ${p.bond >= c ? '' : 'disabled'}>${fmt(c)} więzi</button>
      </div>`;
    }).join('');
    return `<div class="pet-box">
        <button data-a="pet" aria-label="Pogłaszcz"><img src="${petURL(p.kind)}" alt="${sp.name}"></button>
        <div><div class="sect-title">${sp.name}</div><div class="note">Klikaj, żeby głaskać. Więź: <b style="color:var(--lampa)">${fmt(p.bond)}</b></div>
        <div class="btns" style="margin-top:6px">
          <button class="btn lamp" data-a="feed" data-n="1" ${r.items.mieso >= 1 ? '' : 'disabled'}>Nakarm 1</button>
          <button class="btn lamp" data-a="feed" data-n="5" ${r.items.mieso >= 5 ? '' : 'disabled'}>5</button>
          <button class="btn lamp" data-a="feed" data-n="25" ${r.items.mieso >= 25 ? '' : 'disabled'}>25</button>
        </div>
        <div class="note" style="margin-top:4px">1 mięso = 6 więzi. Mięso przyda się też demonowi.</div></div>
      </div>${branches}`;
  }

  function upgradeRow(name, lvl, max, desc, costH, btn, extra) {
    return `<div class="ticket row">
      <div class="grow">
        <div class="spread"><h3>${name}</h3><span class="lvl">${max === 1 ? '' : lvl + '/' + max}</span></div>
        <div class="desc">${desc}</div>${costH || ''}${extra || ''}
      </div>${btn}
    </div>`;
  }

  function panelWork() {
    const r = G.run;
    const gear = TTH.Gear.map((d) => {
      const lvl = r.gear[d.id] || 0;
      const atMax = lvl >= d.max;
      const c = Sys.gearCost(d);
      return upgradeRow(d.name, lvl, d.max, d.desc, atMax ? '' : costHtml(c), `<button class="btn" data-a="gear" data-id="${d.id}" ${!atMax && Sys.has(c) ? '' : 'disabled'}>${atMax ? 'Maks.' : 'Kup'}</button>`);
    }).join('');
    const parts = TTH.TrainParts.map((d) => {
      const cur = r.train[d.id] || { level: 0, broken: false };
      const atMax = cur.level >= d.max;
      const c = Sys.partCost(d);
      const block = Sys.partBlock(d);
      const broken = cur.broken ? '<div class="desc"><span class="stamp">Uszkodzone</span></div>' : '';
      const btn = cur.broken
        ? `<button class="btn lamp" data-a="repair" data-id="${d.id}" ${r.items.czesci >= 1 ? '' : 'disabled'}>Napraw</button>`
        : `<button class="btn" data-a="part" data-id="${d.id}" ${!atMax && !block && Sys.has(c) ? '' : 'disabled'}>${atMax ? 'Maks.' : 'Zbuduj'}</button>`;
      return upgradeRow(d.name, cur.level, d.max, d.desc, atMax ? '' : costHtml(c), btn, (block && !atMax ? `<div class="desc" style="color:var(--krew)">${block}</div>` : '') + broken);
    }).join('');
    const crafts = TTH.Crafts.map((d) => {
      const c = Sys.craftCost(d);
      return upgradeRow(`${icon(d.id, 16)} ${d.name}`, 0, 1, `Masz: ${fmt(r.items[d.id])}. ${TTH.Items[d.id].desc}`, costHtml(c), `<button class="btn" data-a="craft" data-id="${d.id}" ${Sys.has(c) ? '' : 'disabled'}>Zrób</button>`);
    }).join('');
    return `<div class="sect-title">Narzędzia</div>${gear}<div class="sect-title">Pociąg</div>${parts}<div class="sect-title">Rzemiosło</div>${crafts}`;
  }

  const bodyCache = {};
  function panelBody() {
    const r = G.run;
    const key = JSON.stringify(r.body);
    if (!bodyCache[key]) bodyCache[key] = TTH.Sprites.body(r.body, 260).toDataURL();
    const STATE = { ok: 'Sprawne', proteza: 'Proteza', lost: 'Utracone' };
    const rows = Object.keys(TTH.BodyParts).map((k) => {
      const d = TTH.BodyParts[k];
      const st = r.body[k];
      const item = d.kind === 'limb' ? 'proteza' : 'organ';
      let btn = '';
      if (st === 'lost') btn = `<button class="btn lamp" data-a="fit" data-id="${k}" ${r.items[item] >= 1 ? '' : 'disabled'}>Zamontuj</button>`;
      if (st === 'proteza') btn = `<button class="btn ghost" data-a="heal" data-id="${k}" ${Sys.hasJob('lekarz') && r.items.osobliwosci >= 1 ? '' : 'disabled'} title="Wymaga lekarza i Osobliwości">Przywróć</button>`;
      return `<div class="ticket row"><div class="grow"><div class="spread"><h3>${d.name}</h3>${st === 'ok' ? '<span class="desc">Sprawne</span>' : `<span class="stamp">${STATE[st]}</span>`}</div><div class="desc">Wpływa na: ${d.effect}</div></div>${btn}</div>`;
    }).join('');
    return `<div class="row"><img class="body-doll" src="${bodyCache[key]}" alt="Stan ciała"><div class="note grow">Demon lubi stawiać na kończyny i wnętrzności. Protezę i organ zrobisz w Warsztacie. Użyte tuż po przegranej ratują to, co straciłeś. Później tylko zastępują.<br><br>Protezy: ${fmt(r.items.proteza)}<br>Organy: ${fmt(r.items.organ)}<br>Drugie bilety: ${fmt(r.items.drugi_bilet)}</div></div>${rows}`;
  }

  function panelQuest() {
    const r = G.run;
    const quests = r.quests.map((q, i) => {
      const p = Sys.questProgress(q);
      const done = p >= q.target;
      return `<div class="ticket"><div class="spread"><h3>${esc(q.text)}</h3><button class="btn ${done ? 'lamp' : ''}" data-a="quest" data-id="${i}" ${done ? '' : 'disabled'}>Odbierz</button></div>
      <div class="spread"><span class="desc">${fmt(p)} / ${q.target}</span>${rewardHtml(q.reward)}</div>
      <div class="meter"><span style="width:${(p / q.target) * 100}%"></span></div></div>`;
    }).join('');
    const st = Sys.dailyStatus();
    const days = TTH.DailyRewards.map((rw, i) => {
      const now = i === st.day;
      return `<div class="row" style="${now ? 'font-weight:700' : 'opacity:.75'}"><span style="width:48px">Dzień ${i + 1}</span>${rewardHtml(rw)}</div>`;
    }).join('');
    const challenge = r.challengeId ? TTH.Challenges.find((c) => c.id === r.challengeId) : null;
    return `<div class="sect-title">Zadania</div>${quests}
      <div class="sect-title">Kartka z kalendarza</div>
      <div class="ticket"><div class="spread"><h3>Seria: ${Math.max(0, st.streak + (st.can ? 0 : 1))} dni</h3><button class="btn ${st.can ? 'lamp' : ''}" data-a="daily" ${st.can ? '' : 'disabled'}>${st.can ? 'Odbierz' : 'Odebrano'}</button></div>${days}</div>
      ${challenge ? `<div class="sect-title">Wyzwanie</div><div class="ticket"><h3>${challenge.name}</h3><div class="desc">${challenge.desc} Cel: stacja ${challenge.goal}. Nagroda: ${challenge.perkText}.</div></div>` : ''}`;
  }

  function panelLog() {
    const r = G.run;
    const seen = G.meta.story.seen;
    const om = Sys.omen();
    const topics = TTH.Story.topics.map((t) => {
      const frs = TTH.Story.fragments.filter((f) => f.topic === t.id).sort((a, b) => a.order - b.order);
      const got = frs.filter((f) => seen[f.id]);
      const body = got.map((f) => `<div class="fragment" style="margin-top:6px">${f.lines.map((l) => `<p>${esc(l)}</p>`).join('')}</div>`).join('<hr style="border:0;border-top:1px dashed var(--tusz-2);margin:6px 0">');
      const known = Sys.known(t.id);
      const locked = got.length === 0;
      return `<details class="ticket"><summary class="spread"><h3 style="display:inline">${locked ? '???' : t.name}</h3><span class="lvl">${got.length}/${frs.length}</span></summary>
        ${t.perkName && !locked ? `<div class="desc" style="margin-top:4px">${known ? '<span class="stamp">Wiedza</span>' : 'Po poznaniu całości:'} ${esc(t.perkName)}. ${esc(t.perkDesc)}</div>` : ''}${body}</details>`;
    }).join('');
    const odds = Sys.odds().map((o) => {
      const v = o.fmt === 'pct' ? Math.round(o.value * 100) + '%' : o.fmt === 'num1' ? o.value.toFixed(1).replace('.', ',') : String(o.value);
      return `<div class="spread"><span class="desc">${o.name}</span><span class="lvl">${v}</span></div>`;
    }).join('');
    const S = Sys.S();
    return `<div class="ticket alt"><h3>Omen: ${esc(om.name || '')}</h3><div class="desc">${esc(om.desc || '')}</div></div>
      <div class="sect-title">Co opowiedział demon</div>${topics}
      <div class="sect-title">Rachunek losu</div>
      <div class="ticket">${odds}<div class="spread"><span class="desc">Siła kliknięcia</span><span class="lvl">${fmt(S.click)}</span></div><div class="spread"><span class="desc">Samoczynne szperanie na sekundę</span><span class="lvl">${fmt(S.auto)}</span></div></div>
      <div class="sect-title">Ta pętla</div>
      <div class="ticket"><div class="spread"><span class="desc">Zabite zwierzęta</span><span class="lvl">${r.stats.kills}</span></div><div class="spread"><span class="desc">Oddani demonowi</span><span class="lvl">${r.stats.tributePaid}</span></div><div class="spread"><span class="desc">Wygrane gry</span><span class="lvl">${r.stats.gamesWon}</span></div></div>`;
  }

  function memoryList() {
    const m = G.meta;
    const rows = TTH.MetaUpgrades.map((d) => {
      const lvl = m.upgrades[d.id] || 0;
      const atMax = lvl >= d.max;
      const c = Sys.metaCost(d);
      const toggle = d.auto && lvl > 0 ? `<button class="btn ghost" data-a="auto" data-id="${d.auto}">${m.auto[d.auto] === false ? 'Wyłączone' : 'Włączone'}</button>` : '';
      const buy = atMax ? (toggle || '') : `<button class="btn" data-a="meta" data-id="${d.id}" ${m.echoes >= c ? '' : 'disabled'}>${fmt(c)} Ech</button>`;
      return upgradeRow(d.name, lvl, d.max, d.desc, '', buy);
    }).join('');
    return rows;
  }

  function panelMem() {
    const m = G.meta;
    return `<div class="ticket alt"><div class="spread"><h3>Echa</h3><span class="lvl" style="font-size:28px">${fmt(m.echoes)}</span></div>
      <div class="desc">To, co zostaje po każdej pętli. Pętle: ${m.loops}. Najdalsza stacja: ${m.bestStation}.</div></div>
      ${memoryList()}
      <div class="sect-title">Zakończ pętlę</div>
      <div class="ticket row"><div class="grow"><div class="desc">Możesz sam wysiąść tam, gdzie nie ma wyjścia. Echa dostaniesz jak po śmierci.</div></div><button class="btn ghost" data-a="abandon">Zakończ</button></div>`;
  }

  const PANELS = { wagon: panelWagon, album: panelAlbum, pet: panelPet, work: panelWork, body: panelBody, quest: panelQuest, log: panelLog, mem: panelMem };

  function badge(id) {
    const r = G.run;
    if (id === 'quest') {
      const n = r.quests.filter((q) => Sys.questProgress(q) >= q.target).length + (Sys.dailyStatus().can ? 1 : 0);
      return n;
    }
    if (id === 'wagon') return r.passengers.filter((p) => p.need).length;
    if (id === 'album') return r.workers.filter((w) => w.hinted && w.traitor).length;
    if (id === 'body') return Object.values(r.body).filter((s) => s === 'lost').length;
    if (id === 'pet' && r.pet) return ['collect', 'hunt', 'watch'].some((b) => r.pet.bond >= Sys.petCost(b)) ? 1 : 0;
    return 0;
  }

  function renderTabs() {
    const html = TABS.map(([id, name]) => {
      const n = badge(id);
      return `<button data-a="tab" data-id="${id}" class="${id === tab ? 'on' : ''}">${name}${n ? `<span class="dot">${n}</span>` : ''}</button>`;
    }).join('');
    if (html !== lastTabs) {
      lastTabs = html;
      $('#tabs').innerHTML = html;
    }
  }

  function renderPanel() {
    if (!G.run || G.run.over) return;
    renderTabs();
    const html = PANELS[tab]();
    if (html !== lastBody) {
      lastBody = html;
      const body = $('#tab-body');
      const open = Array.from(body.querySelectorAll('details')).map((d) => d.open);
      body.innerHTML = html;
      Array.from(body.querySelectorAll('details')).forEach((d, i) => { d.open = !!open[i]; });
    }
  }

  /* ---------- pasek górny, półka, karta odcinka ---------- */

  function buildStatic() {
    $('#route').innerHTML = TTH.Stations.map((s) => `<li class="${s.kind}"><i></i>${s.name}</li>`).join('') + '<div id="train-mark"></div>';
    $('#shelf').innerHTML = TTH.ResourceBar.map((id) => `<div class="res ${id === 'osobliwosci' ? 'special' : ''}" title="${TTH.Items[id].name}: ${esc(TTH.Items[id].desc)}">${icon(id, 20)}<b id="res-${id}">0</b></div>`).join('');
  }

  function renderHud() {
    const r = G.run;
    if (!r) return;
    const S = Sys.S();
    const pos = r.phase === 'travel' ? r.station : r.station - 1;
    const travelT = r.phase === 'travel' ? Math.min(1, r.t / r.legDur) : 0;
    const p = ((pos - (r.phase === 'travel' ? 1 : 0) + 0.5 + travelT) % 5 + 5) % 5;
    $('#train-mark').style.left = (p / 5) * 100 + '%';
    const nodes = document.querySelectorAll('#route li');
    const here = r.phase === 'travel' ? -1 : (r.station - 1) % 5;
    nodes.forEach((n, i) => n.classList.toggle('here', i === here));

    const stats = `<div><b>${r.station}</b>stacja</div><div><b>${r.journey}</b>podróż</div><div><b>${r.passengers.length}/${S.capacity}</b>w wagonie</div>`;
    if ($('#hud-stats').dataset.v !== stats) {
      $('#hud-stats').dataset.v = stats;
      $('#hud-stats').innerHTML = stats;
    }
    TTH.ResourceBar.forEach((id) => {
      const el = document.getElementById('res-' + id);
      const v = fmt(Math.floor(r.items[id] || 0));
      if (el.textContent !== v) el.textContent = v;
    });

    const st = TTH.stationAt(r.phase === 'travel' ? r.station + 1 : Math.max(1, r.station));
    const kind = r.flags.allBlack && st.kind === 'safe' ? 'black' : st.kind;
    const card = $('#leg-card');
    let frac = 0;
    let label = '';
    if (r.phase === 'travel') { frac = travelT; label = 'Następna stacja'; }
    else if (r.phase === 'stop') { frac = 1 - r.stopLeft / r.stopDur; label = 'Postój'; }
    else if (r.phase === 'black') { frac = r.blackT / r.blackDur; label = 'Postój'; }
    else if (r.phase === 'demon') { frac = 1; label = 'Postój'; }
    else { frac = 1; label = 'Między światami'; }
    const name = r.phase === 'tunnel' ? 'Tunel' : st.name;
    card.className = kind === 'safe' || r.phase === 'tunnel' ? '' : kind;
    const key = label + name + kind;
    if (card.dataset.k !== key) {
      card.dataset.k = key;
      card.innerHTML = `${label}<b>${name}</b>${r.phase === 'tunnel' ? '' : KIND_LABEL[kind]}<div class="bar"><span></span></div>`;
    }
    card.querySelector('.bar span').style.width = Math.min(100, frac * 100) + '%';

    $('#btn-depart').hidden = r.phase !== 'stop';

    const q = r.quests[0];
    const tip = q && q.tutorial && Sys.questProgress(q) < q.target ? q.text + ` (${Math.floor(Sys.questProgress(q))}/${q.target})` : q && q.tutorial ? 'Zadanie wykonane. Odbierz nagrodę w Zadaniach.' : '';
    if ($('#tip').textContent !== tip) $('#tip').textContent = tip;
  }

  function addLog(e) {
    const t = $('#ticker');
    const d = document.createElement('div');
    d.className = e.kind;
    d.textContent = e.text;
    t.appendChild(d);
    while (t.children.length > 5) t.removeChild(t.firstChild);
  }

  function toast(text) {
    const d = document.createElement('div');
    d.className = 'toast';
    d.textContent = text;
    const box = $('#toasts');
    box.appendChild(d);
    while (box.children.length > 3) box.removeChild(box.firstChild);
    setTimeout(() => d.remove(), 5000);
  }

  function banner(title, sub) {
    const b = $('#banner');
    b.innerHTML = `<b>${esc(title)}</b><span>${esc(sub)}</span>`;
    b.classList.remove('show');
    void b.offsetWidth;
    b.classList.add('show');
  }

  /* ---------- nakładki ---------- */

  function showOverlay(html) {
    const o = $('#overlay');
    o.innerHTML = html;
    o.hidden = false;
    o.scrollTop = 0;
  }
  function hideOverlay() {
    const o = $('#overlay');
    o.hidden = true;
    o.innerHTML = '';
  }

  function showTitle() {
    const hasRun = G.run && !G.run.over;
    showOverlay(`<div id="title-screen">
      <h1>Train to Hell</h1>
      <p>Ten pociąg nie ma pierwszej ani ostatniej stacji. Co pięć przystanków demon rzuca kośćmi i liczy pasażerów.</p>
      <div class="btns">
        ${hasRun ? '<button class="btn lamp big" data-a="continue">Wróć do wagonu</button>' : `<button class="btn lamp big" data-a="begin">${G.meta.loops ? 'Obudź się' : 'Wsiądź'}</button>`}
        ${G.meta.loops || hasRun ? '<button class="btn ghost big" data-a="wipeAsk" style="color:var(--karton-2)">Usuń zapis</button>' : ''}
      </div>
    </div>`);
  }

  let introI = 0;
  function showIntro() {
    const pages = TTH.Story.intro.pages;
    showOverlay(`<div class="sheet dark"><p>${esc(pages[introI])}</p><div class="btns"><button class="btn lamp" data-a="introNext">${introI < pages.length - 1 ? 'Dalej' : 'Rozejrzyj się'}</button></div></div>`);
  }

  let pickPet = 'cat';
  let pickChallenge = '';
  function showLoopSheet() {
    const m = G.meta;
    const wake = m.loops ? `<p>${esc(TTH.rng.pick(TTH.Story.loopWake))}</p>` : '<p>Coś ociera się o twoją nogę. Nie wiesz, czyje to zwierzę. Teraz jest twoje.</p>';
    const ch = TTH.Challenges.filter(() => m.loops >= 1).map((c) => {
      const done = m.challengesDone[c.id];
      return `<button class="choice ${pickChallenge === c.id ? 'on' : ''}" data-a="pickCh" data-id="${c.id}" style="${pickChallenge === c.id ? 'outline:2px solid var(--tusz)' : ''}">${c.name} ${done ? '<span class="tag">ukończone</span>' : ''}<small>${c.desc} Cel: stacja ${c.goal}. Nagroda: ${c.perkText}, ${c.echoes} Ech.</small></button>`;
    }).join('');
    const flags = pickChallenge ? TTH.Challenges.find((c) => c.id === pickChallenge).flags : {};
    const petsHtml = flags.noPet ? '<p>To wyzwanie odbiera ci towarzysza.</p>' : `<div class="pet-pick">${Object.keys(TTH.PetSpecies).map((k) => `<button class="${pickPet === k ? 'on' : ''}" data-a="pickPet" data-id="${k}"><img src="${petURL(k)}" alt=""><b>${TTH.PetSpecies[k].name}</b><small>${TTH.PetSpecies[k].desc}</small></button>`).join('')}</div>`;
    showOverlay(`<div class="sheet"><h2>${m.loops ? 'Kolejna pętla' : 'Pierwsza podróż'}</h2>${wake}${petsHtml}
      ${ch ? `<div class="sect-title" style="color:var(--tusz);margin-top:14px">Wyzwanie (opcjonalne)</div><div class="choices">${ch}</div>` : ''}
      <div class="btns"><button class="btn lamp big" data-a="startRun">Rusz</button></div></div>`);
  }

  function showEvent(ev) {
    const choices = ev.choices.map((c, i) => {
      const ok = Sys.canChoose(c);
      const req = c.needsJob ? `<small>Wymaga: ${TTH.Jobs[c.needsJob].name}</small>` : '';
      const cost = c.cost ? `<small>Koszt: ${Sys.rewardText(c.cost).replace(/\+/g, '')}</small>` : '';
      return `<button class="choice" data-a="evChoice" data-id="${i}" ${ok ? '' : 'disabled'}>${esc(c.label)}${cost}${req}</button>`;
    }).join('');
    showOverlay(`<div class="sheet"><h2>${esc(ev.title)}</h2><p>${esc(ev.text)}</p><div class="choices">${choices}</div></div>`);
  }

  function showOutcome(text) {
    showOverlay(`<div class="sheet"><p>${esc(text)}</p><div class="btns"><button class="btn lamp" data-a="closeOverlay">Dalej</button></div></div>`);
  }

  function showTunnel() {
    const r = G.run;
    const items = r.tunnel.choices.map((id) => {
      const b = TTH.Boons.find((x) => x.id === id);
      return `<button class="choice" data-a="boon" data-id="${id}"><b>${b.name}</b><small>${b.desc}</small></button>`;
    }).join('');
    showOverlay(`<div class="sheet dark"><h2>Tunel</h2><p>${esc(r.tunnel.line)}</p><p>Podróż ${r.journey} dobiegła końca. Pociąg nie. Weź jedną rzecz, zanim światy znów się zejdą.</p><div class="choices">${items}</div></div>`);
  }

  function showDeath() {
    const d = G.death;
    const m = G.meta;
    showOverlay(`<div class="sheet dark"><h2>Pętla się domyka</h2><p>${esc(d.line)}</p>
      <div class="ticket" style="margin-top:12px">
        <div class="spread"><span class="desc">Dojechano do stacji</span><span class="lvl">${d.station}</span></div>
        <div class="spread"><span class="desc">Podróże</span><span class="lvl">${d.journey}</span></div>
        <div class="spread"><span class="desc">Oddani demonowi</span><span class="lvl">${d.tribute}</span></div>
        <div class="spread"><h3>Echa zdobyte</h3><span class="lvl" style="font-size:28px">+${fmt(d.gain)}</span></div>
      </div>
      <div class="sect-title" style="margin-top:14px">Pamięć · ${fmt(m.echoes)} Ech</div>
      <div style="display:grid;gap:6px;margin-top:6px;max-height:42vh;overflow-y:auto">${memoryList()}</div>
      <div class="btns"><button class="btn lamp big" data-a="begin">Obudź się</button></div></div>`);
  }

  function showEnding() {
    const E = TTH.Story.ending;
    const all = E.pages.concat(E.teaser.map((t, i) => ({ title: i === 0 ? 'Część II' : '', text: t })));
    const p = all[endingPage];
    showOverlay(`<div class="sheet dark">${p.title ? `<h2>${esc(p.title)}</h2>` : ''}<p>${esc(p.text)}</p><div class="btns"><button class="btn lamp" data-a="endingNext">${endingPage < all.length - 1 ? 'Dalej' : 'Wróć do pociągu'}</button></div></div>`);
  }

  /* ---------- stół demona ---------- */

  function showDemon() {
    demonVisible = true;
    $('#demon').hidden = false;
    renderDemon();
  }
  function hideDemon() {
    demonVisible = false;
    $('#demon').hidden = true;
    $('#demon').innerHTML = '';
  }

  function setSay(text) {
    const el = $('#d-say');
    if (el) el.textContent = text;
  }

  const PIPS = { 1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8] };
  function dieHtml(v, roll) {
    let spans = '';
    for (let i = 0; i < 9; i++) spans += `<span class="${PIPS[v].includes(i) ? 'on' : ''}"></span>`;
    return `<div class="die ${roll ? 'roll' : ''}">${spans}</div>`;
  }
  function btn(act, label, cls) {
    return `<button class="btn ${cls || 'lamp'} big" data-a="${act}">${label}</button>`;
  }

  function renderDemon() {
    const r = G.run;
    if (!r || r.over || !r.demon) return;
    const d = r.demon;
    let body = '';
    let actions = '';
    let mood = 'calm';
    let say = d.line || '';

    switch (d.stage) {
      case 'greet':
        actions = btn('dContinue', 'Usiądź') + (d.canFinal ? btn('dFinal', 'Pokaż klucz', 'ghost') : '');
        break;
      case 'betrayal': {
        const lost = Object.keys(d.loot || {}).filter((k) => d.loot[k] >= 1).map((k) => `${icon(k, 18)} −${fmt(d.loot[k])}`).join(' &nbsp; ');
        mood = 'grin';
        body = `<div class="d-box"><p>Podmieniec zniknął z Albumu i zabrał ze sobą część zapasów. Rzut demona urośnie o ${d.traitors.length * 2}.</p><p style="margin-top:6px">${lost}</p></div>`;
        actions = btn('dContinue', 'Dalej');
        break;
      }
      case 'roll':
        say = 'Kości nie kłamią. Kłamią tylko ci, którzy je rzucają.';
        actions = btn('dRoll', 'Rzuć kośćmi');
        break;
      case 'rolled':
        body = `<div class="d-dice">${d.dice.map((v) => dieHtml(v, true)).join('')}</div><div class="d-total">${d.need}</div>${d.hunger > 1 ? `<p style="text-align:center;color:var(--karton-2)">Oczka: ${d.sum}. Głód demona: ×${String(d.hunger).replace('.', ',')}</p>` : ''}
          <p style="text-align:center">${d.mode === 'game' ? 'Dziś daniną nie będą ludzie. Dziś zagrasz.' : 'Tylu pasażerów chce demon.'}</p>`;
        mood = d.need >= 9 ? 'grin' : 'calm';
        actions = btn('dContinue', 'Dalej');
        break;
      case 'tribute': {
        const maxMeat = d.meat.accepted ? Math.min(d.need, Math.floor(r.items.mieso / d.meat.per)) : 0;
        tribute.meat = Math.min(tribute.meat, maxMeat);
        const needP = d.need - tribute.meat;
        while (tribute.sel.size > needP) tribute.sel.delete(Array.from(tribute.sel).pop());
        const list = r.passengers.slice().sort((a, b) => (a.job === 'pomocnik' ? 0 : 1) - (b.job === 'pomocnik' ? 0 : 1));
        const grid = list.map((p) => `<button class="d-person ${tribute.sel.has(p.id) ? 'on' : ''}" data-a="dToggle" data-id="${p.id}" aria-pressed="${tribute.sel.has(p.id)}"><img src="${portraitURL(p.look)}" alt="">${esc(p.name)}<br><b>${TTH.Jobs[p.job].name}</b></button>`).join('');
        const meatUI = d.meat.accepted
          ? `<div class="d-box spread"><span>Dziś przyjmie mięso. Cena: ${d.meat.per} za pasażera. Masz ${fmt(Math.floor(r.items.mieso))}.</span>
              <span class="stepper"><button data-a="dMeat" data-n="-1" aria-label="Mniej">−</button><b>${tribute.meat}</b><button data-a="dMeat" data-n="1" aria-label="Więcej">+</button></span></div>`
          : '<div class="d-box">Dziś demon nie chce mięsa.</div>';
        const halve = Sys.known('ukochana') && !r.usedHalve ? `<div class="d-box spread"><span>Możesz wypowiedzieć jej imię. Raz na podróż danina spada o połowę.</span><button class="btn lamp" data-a="dHalve">Wypowiedz</button></div>` : '';
        body = `<div class="d-total">${d.need}</div>${meatUI}${halve}
          <div class="spread"><span>Wybrani: ${tribute.sel.size} z ${needP}. Brakujących wylosuje demon.</span><button class="btn ghost" data-a="dAutoSel">Wybierz za mnie</button></div>
          <div class="d-grid">${grid}</div>`;
        actions = btn('dPay', 'Oddaj');
        break;
      }
      case 'shortage': {
        mood = 'grin';
        const workers = r.workers.map((w) => `<button class="d-person" data-a="dGiveWorker" data-id="${w.id}"><img src="${portraitURL(w.look)}" alt="">${esc(w.name)}<br><b>${TTH.Jobs[w.job].name}</b></button>`).join('');
        body = `<div class="d-total">−${d.short}</div><p style="text-align:center">Brakuje ludzi. Demon przyjmie to, co masz.</p>
          ${workers ? `<div class="d-box"><p>Pracownik z Albumu spłaca 1.</p><div class="d-grid" style="margin-top:6px">${workers}</div></div>` : ''}`;
        actions = `${r.items.osobliwosci >= 1 ? btn('dGiveOdd', `Oddaj Osobliwość, spłaca 1 (masz ${fmt(r.items.osobliwosci)})`, 'ghost') : ''}${Sys.bodyLeft().length ? btn('dGiveBody', 'Oddaj część siebie, spłaca 3', 'ghost') : ''}`;
        break;
      }
      case 'game_offer': {
        const g = TTH.Minigames.list.find((x) => x.id === d.gameId);
        const perks = Sys.gamePerks();
        const perkTxt = [perks.rerolls ? `Przerzuty: ${perks.rerolls}` : '', perks.peek ? 'Podgląd' : '', perks.edge ? `Przewaga: ${Math.round(perks.edge * 100)}%` : ''].filter(Boolean).join(' · ');
        mood = 'grin';
        body = `<div class="d-box"><div class="sect-title">${esc(g.name)}</div><p>${esc(g.desc)}</p>
          <p style="margin-top:8px">Stawka: <span class="tag warn" style="font-size:14px">${esc(d.stake.label)}</span></p>
          <p style="margin-top:8px;color:var(--karton-2);font-size:12px">Wygrana znosi daninę i daje Osobliwość. ${perkTxt}</p></div>`;
        actions = btn('dContinue', 'Zagraj');
        break;
      }
      case 'game':
      case 'final_game': {
        const g = TTH.Minigames.list.find((x) => x.id === d.gameId);
        mood = 'grin';
        say = d.final ? `Ostatnia gra. Runda ${d.final.wins + d.final.losses + 1}. Wygrane ${d.final.wins}, przegrane ${d.final.losses}.` : g.name;
        body = '<div id="d-game"></div>';
        break;
      }
      case 'game_win':
        mood = 'angry';
        body = '<p style="text-align:center">Danina zniesiona. Na stole zostaje Osobliwość.</p>';
        actions = btn('dContinue', 'Dalej');
        break;
      case 'game_lost':
        mood = 'grin';
        body = `<p style="text-align:center">Tracisz: <span class="tag warn" style="font-size:14px">${esc(d.stake.label)}</span></p>`;
        actions = btn('dContinue', 'Dalej');
        break;
      case 'rescue':
        mood = 'grin';
        body = `<div class="d-box">Tracisz: <b>${esc(d.rescue.stake.label)}</b>. Masz przy sobie ${icon(d.rescue.item, 18)} ${TTH.Items[d.rescue.item].name} (${fmt(r.items[d.rescue.item])}). Możesz to odratować, póki jeszcze ciepłe.</div>`;
        actions = btn('dRescue', 'Odratuj') + btn('dDecline', 'Zostaw', 'ghost');
        break;
      case 'story': {
        const f = TTH.Story.fragments.find((x) => x.id === d.story);
        const topic = TTH.Story.topics.find((t) => t.id === f.topic);
        const all = TTH.Story.fragments.filter((x) => x.topic === f.topic).length;
        say = f.lines[storyPage];
        const last = storyPage >= f.lines.length - 1;
        body = `<div class="d-meta" style="text-align:center">${esc(topic.name)} · ${f.order} z ${all}</div>`;
        if (last) {
          body += `<div class="d-box"><p>${esc(f.reply.prompt)}</p><div class="choices">${f.reply.options.map((o, i) => `<button class="choice" data-a="dReply" data-id="${i}" style="background:rgba(0,0,0,.25);color:var(--karton-3)">${esc(o.text)}</button>`).join('')}</div></div>`;
        } else {
          actions = btn('dStoryNext', 'Słuchaj dalej');
        }
        break;
      }
      case 'story_answer':
        actions = btn('dContinue', 'Dalej');
        break;
      case 'reward':
        say = 'Weź to. I tak nie wiesz, co to jest.';
        body = `<div class="d-box" style="text-align:center">${icon('osobliwosci', 32)}<p style="margin-top:6px">Osobliwości +${d.reward.n}</p><p style="color:var(--karton-2)">${d.reward.names.map(esc).join(', ')}</p></div>`;
        actions = btn('dContinue', 'Wracaj do wagonu');
        break;
      case 'final_offer':
        mood = 'angry';
        body = '<div class="d-box"><p>Klucz obraca się w palcach demona. Stawką jest życie. Dwie wygrane otwierają kabinę. Dwie przegrane kończą pętlę.</p></div>';
        actions = btn('dAccept', 'Graj o kabinę') + btn('dDeclineFinal', 'Jeszcze nie', 'ghost');
        break;
      case 'final_between':
        say = d.line || 'Jeszcze raz.';
        body = `<div class="d-total">${d.final.wins} : ${d.final.losses}</div>`;
        actions = btn('dContinue', 'Następna runda');
        break;
      case 'victory':
        say = 'Otwórz. Wiem, co tam jest. Ty jeszcze nie.';
        mood = 'angry';
        actions = btn('dEnding', 'Otwórz drzwi kabiny');
        break;
      default:
        break;
    }

    $('#demon').innerHTML = `<div class="d-wrap">
      <div class="d-head"><img src="${demonURL(mood)}" alt="Demon"><div><div class="d-meta">Stacja ${r.station} · Demon losu</div><div class="d-say" id="d-say">${esc(say)}</div></div></div>
      <div class="d-body">${body}</div>
      <div class="d-actions">${actions}</div>
    </div>`;

    if (d.stage === 'game' || d.stage === 'final_game') {
      const ctx = { rng: TTH.rng, perks: Sys.gamePerks(), stake: d.stake, say: setSay, sfx: (s) => TTH.Audio.sfx(s) };
      TTH.Minigames.play(d.gameId, $('#d-game'), ctx).then((res) => Sys.demonAct('result', { win: res.win }));
    }
  }

  function autoSelect() {
    const r = G.run;
    const d = r.demon;
    const needP = d.need - tribute.meat;
    const list = r.passengers.slice().sort((a, b) => (a.job === 'pomocnik' ? 0 : 1) - (b.job === 'pomocnik' ? 0 : 1));
    tribute.sel = new Set(list.slice(0, needP).map((p) => p.id));
  }

  /* ---------- akcje ---------- */

  function startIntroOrLoop() {
    if (!G.meta.seenIntro) {
      introI = 0;
      showIntro();
    } else {
      showLoopSheet();
    }
  }

  const A = {
    tab(id) { tab = id; lastBody = ''; renderPanel(); $('#tab-body').scrollTop = 0; },
    sound() {
      const m = G.meta.settings;
      m.muted = !m.muted;
      TTH.Audio.setMuted(m.muted);
      $('#btn-sound').classList.toggle('off', m.muted);
    },
    depart() { Sys.departNow(); },
    photo(id) { Sys.photo(Number(id)); renderPanel(); },
    need(id) { Sys.giveNeed(Number(id)); renderPanel(); },
    lvl(id) { Sys.levelWorker(Number(id)); renderPanel(); },
    gift(id, n) { Sys.giftWorker(Number(id), n); renderPanel(); },
    expose(id) { Sys.expose(Number(id)); renderPanel(); },
    gear(id) { Sys.buyGear(id); renderPanel(); },
    part(id) { Sys.buyPart(id); renderPanel(); },
    repair(id) { Sys.repairPart(id); renderPanel(); },
    craft(id) { Sys.craft(id); renderPanel(); },
    fit(id) { Sys.fitBody(id); renderPanel(); },
    heal(id) { Sys.healBody(id); renderPanel(); },
    petbuy(id) { Sys.petBuy(id); renderPanel(); },
    feed(id, n) { Sys.petFeed(Number(n)); renderPanel(); },
    pet() { Sys.clickPet(); renderPanel(); },
    quest(id) { Sys.claimQuest(Number(id)); renderPanel(); },
    daily() {
      const rw = Sys.claimDaily();
      if (rw) toast('Kartka z kalendarza: ' + Sys.rewardText(rw));
      TTH.Audio.sfx('coin');
      renderPanel();
    },
    meta(id) {
      Sys.buyMeta(id);
      if (G.death) showDeath();
      else renderPanel();
    },
    auto(id) {
      Sys.toggleAuto(id);
      if (G.death) showDeath();
      else renderPanel();
    },
    abandon() {
      showOverlay(`<div class="sheet"><h2>Zakończyć pętlę?</h2><p>Stracisz pasażerów, pracowników i zapasy z tej pętli. Echa, opowieści i Wiedza zostają.</p><div class="btns"><button class="btn ghost" data-a="closeOverlay">Zostań</button><button class="btn" data-a="abandonYes">Zakończ</button></div></div>`);
    },
    abandonYes() { hideOverlay(); hideDemon(); Sys.die('tribute'); },
    wipeAsk() {
      showOverlay(`<div class="sheet"><h2>Usunąć zapis?</h2><p>Cały postęp zniknie razem z Echami i opowieściami demona. Tego nie da się cofnąć.</p><div class="btns"><button class="btn ghost" data-a="backTitle">Zostaw</button><button class="btn" data-a="wipeYes">Usuń wszystko</button></div></div>`);
    },
    backTitle() { showTitle(); },
    wipeYes() {
      TTH.Save.wipe();
      G.meta = TTH.newMeta();
      G.run = null;
      G.death = null;
      showTitle();
    },
    continue() {
      TTH.Audio.init();
      hideOverlay();
      TTH.Main.resumeGame();
    },
    begin() {
      TTH.Audio.init();
      startIntroOrLoop();
    },
    introNext() {
      const pages = TTH.Story.intro.pages;
      if (introI < pages.length - 1) {
        introI++;
        showIntro();
      } else {
        G.meta.seenIntro = true;
        showLoopSheet();
      }
    },
    pickPet(id) { pickPet = id; showLoopSheet(); },
    pickCh(id) { pickChallenge = pickChallenge === id ? '' : id; showLoopSheet(); },
    startRun() {
      hideOverlay();
      Sys.startRun({ pet: pickPet, challengeId: pickChallenge || null });
      pickChallenge = '';
      $('#ticker').innerHTML = '';
      lastBody = '';
      tab = 'wagon';
      TTH.Main.afterStart();
    },
    closeOverlay() { hideOverlay(); },
    evChoice(id) {
      const out = Sys.eventChoice(Number(id));
      if (out) showOutcome(out.text);
    },
    boon(id) { hideOverlay(); Sys.chooseBoon(id); },
    endingNext() {
      const E = TTH.Story.ending;
      const total = E.pages.length + E.teaser.length;
      if (endingPage < total - 1) {
        endingPage++;
        showEnding();
      } else {
        hideOverlay();
        Sys.demonAct('continue');
      }
    },
    dContinue() { Sys.demonAct('continue'); },
    dFinal() { Sys.demonAct('final'); },
    dAccept() { Sys.demonAct('accept'); },
    dDeclineFinal() { Sys.demonAct('decline'); },
    dRoll() { Sys.demonAct('roll'); },
    dToggle(id) {
      const n = Number(id);
      const d = G.run.demon;
      if (tribute.sel.has(n)) tribute.sel.delete(n);
      else if (tribute.sel.size < d.need - tribute.meat) tribute.sel.add(n);
      renderDemon();
    },
    dMeat(id, n) {
      tribute.meat = Math.max(0, tribute.meat + Number(n));
      renderDemon();
    },
    dAutoSel() { autoSelect(); renderDemon(); },
    dHalve() { Sys.demonAct('halve'); },
    dPay() { Sys.demonAct('pay', { ids: Array.from(tribute.sel), meat: tribute.meat }); },
    dGiveWorker(id) { Sys.demonAct('worker', { id: Number(id) }); },
    dGiveOdd() { Sys.demonAct('osobliwosc'); },
    dGiveBody() { Sys.demonAct('body'); },
    dRescue() { Sys.demonAct('use'); },
    dDecline() { Sys.demonAct('decline'); },
    dStoryNext() { storyPage++; renderDemon(); },
    dReply(id) { Sys.demonAct('reply', { i: Number(id) }); },
    dEnding() { endingPage = 0; showEnding(); },
  };

  function init() {
    buildStatic();
    document.addEventListener('click', (e) => {
      const b = e.target.closest('[data-a]');
      if (!b || b.disabled) return;
      const fn = A[b.dataset.a];
      if (fn) fn(b.dataset.id, b.dataset.n);
    });

    bus.on('log', addLog);
    bus.on('demon', (d) => {
      if (d.stage === 'tribute') {
        if (d._init !== true) {
          d._init = true;
          tribute = { sel: new Set(), meat: 0 };
          autoSelect();
        }
      }
      if (d.stage === 'story') storyPage = 0;
      if (G.run && !G.run.over && G.run.demon) renderDemon();
    });
    bus.on('death', () => { hideDemon(); showDeath(); });
    bus.on('event', showEvent);
    bus.on('tunnel', () => { hideDemon(); setTimeout(showTunnel, 900); });
    bus.on('depart', hideDemon);
    bus.on('knowledge', (t) => { toast(`Wiedza: ${t.name}. ${t.perkName || ''}`); });
    bus.on('challengeDone', (c) => toast(`Wyzwanie ukończone: ${c.name}`));
    bus.on('blackSummary', (s) => toast(`Zniknęło ${s.gone}. Pojawiło się ${s.came}. Wygląda inaczej: ${s.changed}.`));
    bus.on('exposed', (e) => toast(e.ok ? 'Podmieniec zdemaskowany.' : `${e.name} był sobą.`));
    bus.on('arrive', (e) => {
      banner(e.st.name, KIND_LABEL[e.kind] + ` · stacja ${e.station}`);
      if (e.kind === 'demon') setTimeout(() => { if (G.run && G.run.demon && !G.run.over) { TTH.Audio.sfx('demon'); showDemon(); } }, 1800);
    });
  }

  return {
    init, renderPanel, renderHud, showTitle, showOverlay, hideOverlay, showDemon, showTunnel, showEvent, toast, startIntroOrLoop,
    isDemonVisible: () => demonVisible,
  };
})();
