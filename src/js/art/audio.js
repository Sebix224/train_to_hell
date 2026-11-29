/* Dźwięk w całości syntezowany przez WebAudio. */
TTH.Audio = (function () {
  'use strict';

  let ac = null;
  let master = null;
  let sfxBus = null;
  let ambBus = null;
  let noiseBuf = null;
  let muted = false;
  let wanted = 'none';
  let current = null; /* {kind, gain, nodes} */
  let nextBeat = 0;
  let beatIdx = 0;
  let voices = 0;
  const MAX_VOICES = 14;
  const lastPlayed = {};

  function init() {
    if (ac) {
      if (ac.state === 'suspended') ac.resume().catch(() => {});
      return;
    }
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (!Ctx) return;
    try {
      ac = new Ctx();
    } catch (e) {
      ac = null;
      return;
    }
    master = ac.createGain();
    master.gain.value = muted ? 0 : 0.75;
    const comp = ac.createDynamicsCompressor();
    comp.threshold.value = -16;
    comp.ratio.value = 5;
    master.connect(comp);
    comp.connect(ac.destination);

    sfxBus = ac.createGain();
    sfxBus.gain.value = 0.7;
    sfxBus.connect(master);
    ambBus = ac.createGain();
    ambBus.gain.value = 0.55;
    ambBus.connect(master);

    const len = ac.sampleRate * 2;
    noiseBuf = ac.createBuffer(1, len, ac.sampleRate);
    const d = noiseBuf.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;

    if (ac.state === 'suspended') ac.resume().catch(() => {});
    document.addEventListener('visibilitychange', onVis);
    setInterval(scheduler, 90);
    applyAmbient(wanted, true);
  }

  function onVis() {
    if (!ac) return;
    if (document.hidden) ac.suspend().catch(() => {});
    else ac.resume().catch(() => {});
  }

  /* ---------- pomocnicze ---------- */

  function rand(a, b) {
    return a + Math.random() * (b - a);
  }

  function env(gainNode, t, vol, attack, dur) {
    const g = gainNode.gain;
    g.setValueAtTime(0.0001, t);
    g.exponentialRampToValueAtTime(Math.max(0.0002, vol), t + attack);
    g.exponentialRampToValueAtTime(0.0001, t + dur);
  }

  function tone(freq, dur, o) {
    const opt = o || {};
    const t = opt.when != null ? opt.when : ac.currentTime;
    const osc = ac.createOscillator();
    const gn = ac.createGain();
    osc.type = opt.type || 'sine';
    osc.frequency.setValueAtTime(freq, t);
    if (opt.to) osc.frequency.exponentialRampToValueAtTime(Math.max(20, opt.to), t + dur);
    env(gn, t, opt.vol || 0.2, opt.attack || 0.004, dur);
    osc.connect(gn);
    gn.connect(opt.bus || sfxBus);
    osc.start(t);
    osc.stop(t + dur + 0.03);
  }

  function noise(dur, o) {
    const opt = o || {};
    const t = opt.when != null ? opt.when : ac.currentTime;
    const src = ac.createBufferSource();
    src.buffer = noiseBuf;
    src.loop = true;
    const f = ac.createBiquadFilter();
    f.type = opt.type || 'bandpass';
    f.frequency.setValueAtTime(opt.freq || 1000, t);
    if (opt.to) f.frequency.exponentialRampToValueAtTime(opt.to, t + dur);
    f.Q.value = opt.q || 1;
    const gn = ac.createGain();
    env(gn, t, opt.vol || 0.2, opt.attack || 0.003, dur);
    src.connect(f);
    f.connect(gn);
    gn.connect(opt.bus || sfxBus);
    src.start(t, Math.random());
    src.stop(t + dur + 0.03);
  }

  /* ---------- efekty ---------- */

  const COOLDOWN = { click: 0.03, loot: 0.05, coin: 0.05, kill: 0.04, crit: 0.06 };
  const DUR = { click: 0.06, crit: 0.25, loot: 0.14, kill: 0.16, photo: 0.32, coin: 0.2, build: 0.35, levelup: 0.5, bad: 0.4, good: 0.4, dice: 0.35, card: 0.1, thunk: 0.22, demon: 1.2, black: 1.3, whistle: 1.3, door: 0.6, pet: 0.18 };

  const FX = {
    click() {
      const p = rand(0.93, 1.08);
      noise(0.05, { freq: 1500 * p, q: 1.6, vol: 0.07 });
      tone(170 * p, 0.05, { type: 'triangle', vol: 0.09 });
    },
    crit() {
      const p = rand(0.97, 1.05);
      noise(0.08, { freq: 2800 * p, q: 1, vol: 0.14 });
      tone(420 * p, 0.2, { type: 'square', vol: 0.06, to: 840 * p });
      tone(630 * p, 0.2, { type: 'triangle', vol: 0.09, to: 1200 * p, when: ac.currentTime + 0.02 });
    },
    loot() {
      const p = rand(0.95, 1.1);
      tone(780 * p, 0.09, { type: 'triangle', vol: 0.09 });
      tone(1170 * p, 0.1, { type: 'triangle', vol: 0.07, when: ac.currentTime + 0.04 });
    },
    kill() {
      const p = rand(0.9, 1.12);
      noise(0.12, { freq: 480 * p, q: 0.8, vol: 0.2, to: 150 });
      tone(120 * p, 0.12, { type: 'square', vol: 0.06, to: 50 });
    },
    photo() {
      const t = ac.currentTime;
      noise(0.03, { freq: 3400, q: 2, vol: 0.18, when: t });
      noise(0.04, { freq: 2000, q: 2, vol: 0.18, when: t + 0.08 });
      tone(2400, 0.16, { type: 'sine', vol: 0.04, to: 500, when: t + 0.1 });
    },
    coin() {
      const p = rand(0.97, 1.05);
      tone(1320 * p, 0.09, { type: 'square', vol: 0.04 });
      tone(1980 * p, 0.17, { type: 'square', vol: 0.04, when: ac.currentTime + 0.06 });
    },
    build() {
      const t = ac.currentTime;
      for (let i = 0; i < 3; i++) {
        noise(0.05, { freq: 1100 - i * 160, q: 3, vol: 0.2, when: t + i * 0.1 });
        tone(150 - i * 18, 0.07, { type: 'square', vol: 0.06, when: t + i * 0.1 });
      }
    },
    levelup() {
      const t = ac.currentTime;
      [392, 494, 587, 784].forEach((f, i) => tone(f, 0.18, { type: 'triangle', vol: 0.1, when: t + i * 0.08 }));
    },
    bad() {
      tone(180, 0.36, { type: 'sawtooth', vol: 0.09, to: 70 });
      tone(187, 0.36, { type: 'sawtooth', vol: 0.06, to: 62 });
    },
    good() {
      const t = ac.currentTime;
      tone(523, 0.16, { type: 'triangle', vol: 0.1, when: t });
      tone(698, 0.26, { type: 'triangle', vol: 0.1, when: t + 0.1 });
    },
    dice() {
      const t = ac.currentTime;
      for (let i = 0; i < 6; i++) {
        noise(0.025, { freq: rand(1800, 3600), q: 5, vol: 0.2 - i * 0.02, when: t + i * 0.052 + rand(0, 0.012) });
      }
    },
    card() {
      noise(0.07, { freq: 4200, q: 0.7, vol: 0.09, to: 1400 });
    },
    thunk() {
      tone(90, 0.2, { type: 'sine', vol: 0.3, to: 42 });
      noise(0.05, { freq: 400, q: 1, vol: 0.16 });
    },
    demon() {
      const t = ac.currentTime;
      [55, 58.3, 82.4].forEach((f) => tone(f, 1.15, { type: 'sawtooth', vol: 0.09, attack: 0.18, to: f * 0.8, when: t }));
      noise(1.1, { freq: 300, q: 0.6, vol: 0.09, attack: 0.3, to: 90, when: t });
    },
    black() {
      const t = ac.currentTime;
      noise(1.2, { freq: 900, q: 0.5, vol: 0.14, attack: 0.02, to: 60, when: t });
      tone(46, 1.2, { type: 'sine', vol: 0.3, attack: 0.05, to: 30, when: t });
    },
    whistle() {
      const t = ac.currentTime;
      [587, 740, 880].forEach((f) => {
        tone(f, 1.15, { type: 'sawtooth', vol: 0.028, attack: 0.08, to: f * 0.985, when: t });
      });
      noise(1.1, { freq: 1500, q: 3, vol: 0.04, attack: 0.1, when: t });
    },
    door() {
      const t = ac.currentTime;
      noise(0.5, { freq: 700, q: 2, vol: 0.09, attack: 0.03, to: 240, when: t });
      noise(0.05, { freq: 300, q: 1.4, vol: 0.2, when: t + 0.5 });
    },
    pet() {
      const p = rand(0.92, 1.12);
      tone(340 * p, 0.14, { type: 'triangle', vol: 0.08, to: 480 * p });
    },
  };

  function sfx(name) {
    if (!ac || muted || !FX[name]) return;
    const now = ac.currentTime;
    const cd = COOLDOWN[name];
    if (cd && now - (lastPlayed[name] || 0) < cd) return;
    if (voices >= MAX_VOICES) return;
    lastPlayed[name] = now;
    voices++;
    setTimeout(() => { voices--; }, (DUR[name] || 0.2) * 1000);
    FX[name]();
  }

  /* ---------- tło ---------- */

  function loopNoise(freq, q, type, vol, out, nodes) {
    const src = ac.createBufferSource();
    src.buffer = noiseBuf;
    src.loop = true;
    const f = ac.createBiquadFilter();
    f.type = type;
    f.frequency.value = freq;
    f.Q.value = q;
    const g = ac.createGain();
    g.gain.value = vol;
    src.connect(f);
    f.connect(g);
    g.connect(out);
    src.start(0, Math.random());
    nodes.push(src);
    return { f, g };
  }

  function loopOsc(freq, type, vol, out, nodes, cutoff) {
    const o = ac.createOscillator();
    o.type = type;
    o.frequency.value = freq;
    const g = ac.createGain();
    g.gain.value = vol;
    if (cutoff) {
      const f = ac.createBiquadFilter();
      f.type = 'lowpass';
      f.frequency.value = cutoff;
      o.connect(f);
      f.connect(g);
    } else {
      o.connect(g);
    }
    g.connect(out);
    o.start();
    nodes.push(o);
    return { o, g };
  }

  function lfo(rate, depth, target, nodes) {
    const o = ac.createOscillator();
    o.frequency.value = rate;
    const g = ac.createGain();
    g.gain.value = depth;
    o.connect(g);
    g.connect(target);
    o.start();
    nodes.push(o);
  }

  const BUILD = {
    travel(out, n) {
      loopNoise(150, 0.7, 'lowpass', 0.5, out, n);
      loopNoise(650, 0.5, 'bandpass', 0.05, out, n);
      loopOsc(58, 'sawtooth', 0.05, out, n, 180);
    },
    stop(out, n) {
      const buzz = loopOsc(120, 'sawtooth', 0.016, out, n, 3000);
      lfo(7.3, 0.007, buzz.g.gain, n);
      loopNoise(380, 0.4, 'lowpass', 0.09, out, n);
    },
    black(out, n) {
      const a = loopOsc(36.7, 'sine', 0.42, out, n);
      loopOsc(37.4, 'sine', 0.32, out, n);
      loopOsc(55.4, 'triangle', 0.1, out, n);
      const air = loopNoise(240, 1.3, 'bandpass', 0.12, out, n);
      lfo(0.13, 110, air.f.frequency, n);
      lfo(0.31, 0.09, a.g.gain, n);
      loopOsc(1244, 'sine', 0.0045, out, n);
      loopOsc(1318, 'sine', 0.0045, out, n);
    },
    demon(out, n) {
      loopOsc(49, 'sawtooth', 0.13, out, n, 260);
      loopOsc(49.7, 'sawtooth', 0.13, out, n, 260);
      const third = loopOsc(73.4, 'sawtooth', 0.06, out, n, 340);
      lfo(0.09, 0.035, third.g.gain, n);
      const air = loopNoise(180, 0.9, 'bandpass', 0.14, out, n);
      lfo(0.07, 70, air.f.frequency, n);
    },
    tunnel(out, n) {
      const a = loopNoise(800, 2.2, 'bandpass', 0.5, out, n);
      lfo(0.42, 620, a.f.frequency, n);
      const b = loopNoise(280, 3, 'bandpass', 0.3, out, n);
      lfo(0.71, 190, b.f.frequency, n);
      const s = loopOsc(110, 'triangle', 0.05, out, n);
      lfo(0.25, 34, s.o.frequency, n);
    },
  };

  function applyAmbient(kind, instant) {
    if (!ac) return;
    if (current && current.kind === kind) return;
    const fade = instant ? 0.05 : 0.9;
    const now = ac.currentTime;
    if (current) {
      const prev = current;
      prev.gain.gain.cancelScheduledValues(now);
      prev.gain.gain.setTargetAtTime(0.0001, now, fade / 3);
      setTimeout(() => {
        prev.nodes.forEach((n) => { try { n.stop(); } catch (e) { /* już zatrzymany */ } });
        prev.gain.disconnect();
      }, fade * 1000 + 700);
      current = null;
    }
    if (!BUILD[kind]) return;
    const gain = ac.createGain();
    gain.gain.value = 0.0001;
    gain.connect(ambBus);
    gain.gain.setTargetAtTime(1, now, fade / 3);
    const nodes = [];
    BUILD[kind](gain, nodes);
    current = { kind, gain, nodes };
    nextBeat = now + 0.15;
    beatIdx = 0;
  }

  /* Stukot kół i bicie serca planowane z wyprzedzeniem */
  function scheduler() {
    if (!ac || !current || ac.state !== 'running') return;
    const now = ac.currentTime;
    if (nextBeat < now - 1) nextBeat = now + 0.05;
    const horizon = now + 0.28;
    if (current.kind === 'travel') {
      /* dwa wózki: ta-tam ... ta-tam */
      const GAPS = [0.17, 0.46, 0.17, 0.27];
      while (nextBeat < horizon) {
        const accent = beatIdx % 2 === 0 ? 1 : 0.72;
        const p = rand(0.96, 1.04);
        noise(0.05, { freq: 260 * p, q: 1.2, vol: 0.5 * accent, when: nextBeat, bus: current.gain });
        tone(66 * p, 0.075, { type: 'sine', vol: 0.75 * accent, to: 40, when: nextBeat, bus: current.gain });
        noise(0.02, { freq: 2500, q: 3, vol: 0.05 * accent, when: nextBeat + 0.004, bus: current.gain });
        nextBeat += GAPS[beatIdx % 4];
        beatIdx++;
      }
    } else if (current.kind === 'demon') {
      const GAPS = [0.28, 1.5];
      while (nextBeat < horizon) {
        tone(52, 0.2, { type: 'sine', vol: 0.8, to: 34, when: nextBeat, bus: current.gain });
        nextBeat += GAPS[beatIdx % 2];
        beatIdx++;
      }
    } else if (current.kind === 'stop') {
      while (nextBeat < horizon) {
        if (Math.random() < 0.3) {
          noise(0.02, { freq: 3400, q: 6, vol: 0.05, when: nextBeat, bus: current.gain });
        }
        nextBeat += rand(0.6, 2.4);
      }
    } else {
      nextBeat = horizon;
    }
  }

  function ambient(kind) {
    wanted = kind;
    applyAmbient(kind, false);
  }

  function setMuted(b) {
    muted = !!b;
    if (ac) master.gain.setTargetAtTime(muted ? 0 : 0.75, ac.currentTime, 0.04);
  }

  return {
    init,
    sfx,
    ambient,
    setMuted,
    get muted() { return muted; },
  };
})();
