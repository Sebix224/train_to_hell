/* Rozruch i pętla klatek. */
TTH.Main = (function () {
  const G = TTH.G;
  const Sys = TTH.Systems;
  const bus = TTH.bus;
  const UI = TTH.UI;

  let last = 0;
  let panelT = 0;
  let saveT = 0;
  let lastPhase = '';
  let attract = null;
  let attractT = 0;

  /* Scena za ekranem tytułowym */
  function attractView(dt) {
    attractT += dt;
    if (!attract) {
      attract = [];
      for (let i = 0; i < 11; i++) attract.push({ id: i + 1, look: TTH.makeLook(), seat: i * 1, need: false, changedAt: 0 });
    }
    return {
      phase: 'travel', stationKind: 'safe', worldId: 'szklo', travelT: (attractT / 30) % 1, dayT: (attractT / 18) % 1,
      blackout: 0, demon: 0, tension: 0, passengers: attract, vermin: [], loot: [], pet: null, dim: false, reduced: !!TTH.reducedMotion,
    };
  }

  function uvToXY(u, v) {
    const f = TTH.Scene.layout.floor;
    return { x: f.x0 + u * (f.x1 - f.x0), y: f.y0 + v * (f.y1 - f.y0) };
  }

  function label(item, n) {
    return '+' + TTH.fmt(n) + ' ' + TTH.Items[item].name;
  }

  function wire() {
    const canvas = document.getElementById('scene');
    canvas.addEventListener('pointerdown', (e) => {
      if (!G.run || G.run.over) return;
      TTH.Audio.init();
      const rect = canvas.getBoundingClientRect();
      const cx = e.clientX - rect.left;
      const cy = e.clientY - rect.top;
      const hit = TTH.Scene.pick(cx, cy);
      const p = TTH.Scene.toLogical(cx, cy);
      if (!hit) return;
      if (hit.type === 'vermin') Sys.clickVermin(hit.id, p.x, p.y);
      else if (hit.type === 'loot') Sys.clickLoot(hit.id, p.x, p.y);
      else if (hit.type === 'pet') Sys.clickPet();
      else if (hit.type === 'need') {
        if (Sys.giveNeed(hit.id)) TTH.Scene.floater(p.x, p.y, 'Dziękuję', 'good');
      } else Sys.clickCar(p.x, p.y);
    });

    bus.on('gain', (g) => {
      const pos = g.x != null ? { x: g.x, y: g.y } : g.u != null ? uvToXY(g.u, g.v) : null;
      if (g.source === 'click') {
        if (g.crit) {
          TTH.Scene.floater(pos.x, pos.y, 'KRYTYK ' + label(g.item, g.n), 'crit');
          TTH.Scene.burst(pos.x, pos.y, 'crit');
          TTH.Scene.shake(2);
          TTH.Audio.sfx('crit');
        } else {
          TTH.Scene.floater(pos.x, pos.y, label(g.item, g.n), 'item');
          TTH.Audio.sfx('click');
        }
      } else if (g.source === 'loot') {
        if (pos) {
          TTH.Scene.floater(pos.x, pos.y, label(g.item, g.n), 'item');
          TTH.Scene.burst(pos.x, pos.y, 'item');
        }
        TTH.Audio.sfx('loot');
      } else if (g.source === 'kill') {
        if (pos) {
          TTH.Scene.floater(pos.x, pos.y, label(g.item, g.n), 'meat');
          TTH.Scene.burst(pos.x, pos.y, 'meat');
        }
        if (g.byPlayer) TTH.Audio.sfx('kill');
      }
    });
    bus.on('hit', () => TTH.Audio.sfx('thunk'));
    bus.on('petted', () => TTH.Audio.sfx('pet'));
    bus.on('sfx', (n) => TTH.Audio.sfx(n));
    bus.on('arrive', (e) => {
      if (e.kind === 'black') {
        TTH.Audio.sfx('black');
        TTH.Scene.flash('#000', 0.3);
      } else {
        TTH.Audio.sfx('door');
      }
    });

    window.addEventListener('resize', () => TTH.Scene.resize());
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) {
        TTH.Save.save();
      } else if (G.run && !G.run.over && !UI.isDemonVisible()) {
        showOffline();
      }
    });
    window.addEventListener('pagehide', () => TTH.Save.save());

    window.addEventListener('keydown', (e) => {
      if (e.code === 'Space' && G.run && !G.run.over && document.getElementById('overlay').hidden && document.getElementById('demon').hidden && e.target === document.body) {
        e.preventDefault();
        Sys.clickCar(120 + Math.random() * 240, 90 + Math.random() * 90);
      }
    });
  }

  function showOffline() {
    const res = Sys.computeOffline();
    G.meta.savedAt = Date.now();
    if (!res) return false;
    const h = Math.floor(res.sec / 3600);
    const m = Math.floor((res.sec % 3600) / 60);
    const time = (h ? h + ' h ' : '') + m + ' min';
    if (!res.gains) {
      UI.toast('Nie było cię ' + time + '. Pociąg stał na bocznicy. Bez pracowników nikt nie szperał.');
      return false;
    }
    Sys.applyOffline(res);
    const rows = Object.keys(res.gains).map((k) => `<div class="spread"><span class="desc">${TTH.Items[k].name}</span><span class="lvl">+${TTH.fmt(res.gains[k])}</span></div>`).join('');
    UI.showOverlay(`<div class="sheet"><h2>Bocznica</h2><p>Nie było cię ${time}. Pociąg stał, ale twoi mali pracownicy nie spali.</p><div class="ticket alt" style="margin-top:10px">${rows}</div><div class="btns"><button class="btn lamp" data-a="closeOverlay">Wróć do wagonu</button></div></div>`);
    return true;
  }

  function resumeGame() {
    Sys.resume();
    const r = G.run;
    if (r.phase === 'demon' && r.demon) {
      UI.showDemon();
    } else if (r.phase === 'tunnel') {
      UI.showTunnel();
    } else if (r.eventId) {
      const ev = TTH.Events.find((e) => e.id === r.eventId);
      if (ev) UI.showEvent(ev);
      else r.eventId = null;
    } else {
      showOffline();
    }
    UI.renderPanel();
  }

  function afterStart() {
    UI.renderPanel();
    UI.renderHud();
    if (Sys.dailyStatus().can) UI.toast('Kartka z kalendarza czeka w Zadaniach.');
  }

  function frame(ts) {
    const dt = Math.min(0.1, (ts - last) / 1000 || 0);
    last = ts;
    const r = G.run;
    if (r && !r.over) {
      Sys.tick(dt);
      TTH.Scene.frame(dt, Sys.view());
      UI.renderHud();
      panelT -= dt;
      if (panelT <= 0) {
        panelT = 0.25;
        UI.renderPanel();
      }
      saveT -= dt;
      if (saveT <= 0) {
        saveT = 15;
        TTH.Save.save();
      }
      if (r.phase !== lastPhase) {
        lastPhase = r.phase;
        TTH.Audio.ambient(r.phase === 'travel' ? 'travel' : r.phase === 'stop' ? 'stop' : r.phase === 'black' ? 'black' : r.phase === 'demon' ? 'demon' : 'tunnel');
      }
    } else {
      TTH.Scene.frame(dt, attractView(dt));
      if (lastPhase !== 'none') {
        lastPhase = 'none';
        TTH.Audio.ambient('none');
      }
    }
    requestAnimationFrame(frame);
  }

  function start() {
    TTH.reducedMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (!TTH.Save.load()) G.meta = TTH.newMeta();
    if (G.run && G.run.over) G.run = null;

    TTH.Scene.init(document.getElementById('scene'), document.getElementById('fx'));
    UI.init();
    wire();
    TTH.Audio.setMuted(!!G.meta.settings.muted);
    document.getElementById('btn-sound').classList.toggle('off', !!G.meta.settings.muted);
    UI.showTitle();
    requestAnimationFrame(frame);

    TTH.Save.connectRemote().then((text) => {
      if (!text) return;
      // Chmura ma nowszy zapis z innego urządzenia: pytamy tylko na ekranie tytułowym
      if (document.getElementById('title-screen') && TTH.Save.apply(text)) {
        if (G.run && G.run.over) G.run = null;
        UI.showTitle();
        UI.toast('Wczytano nowszy zapis z innego urządzenia.');
      }
    }).catch(() => {});
  }

  return { start, resumeGame, afterStart };
})();

if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', TTH.Main.start);
else TTH.Main.start();
