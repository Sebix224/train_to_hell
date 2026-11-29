/* Scena: przekrój nocnego wagonu, światy za oknami, pasażerowie, zwierzęta, demon.
   Logicznie 480×270. Rysujemy na małym canvasie i powiększamy do całkowitej wielokrotności. */
TTH.Scene = (function () {
  'use strict';

  const W = 480;
  const H = 270;
  const SY = 34; /* góra paska z oknami */
  const SH = 114; /* wysokość paska z oknami */
  const CENTERS = [88, 186, 284, 382];
  const WIN_W = 84;
  const FLOOR = { x0: 48, x1: 424, y0: 222, y1: 256 };
  const SEAT_Y = 214;
  const PET_POS = { x: 24, y: 252 };
  const DEMON_POS = { x: 402, y: 254 };

  const SEATS = [];
  for (let i = 0; i < 16; i++) {
    SEATS.push({ x: CENTERS[i >> 2] - 33 + (i & 3) * 22, y: SEAT_Y });
  }

  const EMPTY = [];

  /* ---------- pomocnicze ---------- */

  let px = null; /* Sprites._px */
  const rect = (g, c, x, y, w, h) => px.rect(g, c, x, y, w, h);
  const poly = (g, c, p) => px.poly(g, c, p);
  const ell = (g, c, x, y, rx, ry) => px.ell(g, c, x, y, rx, ry);
  const mk = (w, h) => px.mk(w, h);

  function seeded(s) {
    return function () {
      s = (s + 0x6d2b79f5) | 0;
      let t = Math.imul(s ^ (s >>> 15), 1 | s);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function mixHex(a, b, t) {
    const na = parseInt(a.slice(1), 16);
    const nb = parseInt(b.slice(1), 16);
    const f = (sh) => Math.round(((na >> sh) & 255) + (((nb >> sh) & 255) - ((na >> sh) & 255)) * t);
    return '#' + ((1 << 24) + (f(16) << 16) + (f(8) << 8) + f(0)).toString(16).slice(1);
  }

  const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

  /* Czcionka 3×5 na tabliczki */
  const FONT = {
    A: '010101111101101', B: '110101110101110', C: '011100100100011', D: '110101101101110', E: '111100110100111', F: '111100110100100',
    G: '011100101101011', H: '101101111101101', I: '111010010010111', J: '001001001101010', K: '101101110101101', L: '100100100100111',
    M: '101111111101101', N: '110101101101101', O: '010101101101010', P: '110101110100100', Q: '010101101111011', R: '110101110101101',
    S: '011100010001110', T: '111010010010010', U: '101101101101111', V: '101101101101010', W: '101101111111101', X: '101101010101101',
    Y: '101101010010010', Z: '111001010100111', Ł: '100110100100111',
  };
  const DIACRITIC = { Ę: ['E', 2, 5], Ą: ['A', 2, 5], Ż: ['Z', 1, -1], Ź: ['Z', 2, -1], Ś: ['S', 2, -1], Ó: ['O', 2, -1], Ć: ['C', 2, -1], Ń: ['N', 2, -1] };

  function text(g, str, x, y, color) {
    g.fillStyle = color;
    let cx = x;
    for (const ch0 of str) {
      let ch = ch0;
      const dia = DIACRITIC[ch];
      if (dia) {
        ch = dia[0];
        g.fillRect(cx + dia[1], y + dia[2], 1, 1);
      }
      const bits = FONT[ch];
      if (bits) {
        for (let i = 0; i < 15; i++) {
          if (bits[i] === '1') g.fillRect(cx + (i % 3), y + ((i / 3) | 0), 1, 1);
        }
      }
      cx += 4;
    }
  }

  const textW = (s) => [...s].length * 4 - 1;

  /* ---------- światy za oknami ---------- */

  function wrapRect(g, c, x, y, w, h) {
    rect(g, c, x, y, w, h);
    if (x + w > 480) rect(g, c, x - 480, y, w, h);
    if (x < 0) rect(g, c, x + 480, y, w, h);
  }

  function paintGear(g, c, x, y, r) {
    ell(g, c, x, y, r, r);
    for (let a = 0; a < 12; a++) {
      const t = (a / 12) * Math.PI * 2;
      const tx = Math.round(x + Math.cos(t) * (r + 2));
      const ty = Math.round(y + Math.sin(t) * (r + 2));
      rect(g, c, tx - 2, ty - 2, 5, 5);
    }
    g.globalCompositeOperation = 'destination-out';
    ell(g, '#000', x, y, Math.round(r * 0.55), Math.round(r * 0.55));
    g.globalCompositeOperation = 'source-over';
    for (let a = 0; a < 6; a++) {
      const t = (a / 6) * Math.PI;
      const dx = Math.cos(t) * r * 0.55;
      const dy = Math.sin(t) * r * 0.55;
      poly(g, c, [x - dx - 1, y - dy - 1, x - dx + 1, y - dy + 1, x + dx + 1, y + dy + 1, x + dx - 1, y + dy - 1]);
    }
    ell(g, c, x, y, 3, 3);
  }

  const WORLD_DEF = {
    mosiadz: {
      day: ['#c98a3a', '#f4d48f'], night: ['#120c12', '#3b2517'], tint: '#3a2c55', sun: '#fff0c0', moon: '#e8d8a8', minB: 0, maxB: 1,
      fx: 'steam', accent: '#b8862f',
      paint(l, r) {
        const g = l.far;
        const base = SH - 14;
        paintGear(g, '#94682f', 318, 40, 26);
        paintGear(g, '#94682f', 110, 46, 16);
        let x = 0;
        while (x < 470) {
          const w = 18 + ((r() * 36) | 0);
          const h = 30 + ((r() * 44) | 0);
          wrapRect(g, '#b18040', x, base - h, w, h + 14);
          if (r() < 0.65) {
            const sx = x + 4 + ((r() * (w - 8)) | 0);
            wrapRect(g, '#b18040', sx, base - h - 24, 5, 26);
            wrapRect(g, '#94682f', sx - 1, base - h - 26, 7, 3);
          }
          x += w + ((r() * 6) | 0);
        }

        const m = l.mid;
        x = 0;
        while (x < 470) {
          const w = 34 + ((r() * 46) | 0);
          const h = 22 + ((r() * 32) | 0);
          const col = r() < 0.5 ? '#6e4722' : '#7c5228';
          wrapRect(m, col, x, base - h + 12, w, h + 2);
          poly(m, '#4a2f16', [x - 2, base - h + 12, x + w / 2, base - h + 1, x + w + 2, base - h + 12]);
          for (let wy = base - h + 16; wy < base; wy += 8) {
            for (let wx = x + 4; wx < x + w - 5; wx += 8) {
              wrapRect(m, '#3e2712', wx, wy, 4, 5);
              if (r() < 0.65) wrapRect(l.lights, '#ffc860', wx, wy, 4, 5);
            }
          }
          x += w + ((r() * 10) | 0);
        }
        rect(m, '#c49433', 0, base + 4, 480, 3);
        rect(m, '#7a5520', 0, base + 7, 480, 1);
        for (let fx = 12; fx < 480; fx += 40) rect(m, '#7a5520', fx, base + 2, 4, 7);

        const n = l.near;
        rect(n, '#2e1e12', 0, SH - 12, 480, 12);
        for (let bx = 0; bx < 480; bx += 12) rect(n, '#3d2919', bx, SH - 12 + ((bx / 12) % 2 ? 0 : 5), 10, 3);
        for (let px0 = 60; px0 < 480; px0 += 160) {
          rect(n, '#1a120b', px0, 0, 4, SH - 12);
          rect(n, '#1a120b', px0 - 12, 10, 28, 3);
          rect(n, '#c49433', px0 - 11, 8, 2, 2);
          rect(n, '#c49433', px0 + 13, 8, 2, 2);
        }
      },
    },
    czern1: {
      day: ['#14171a', '#2a2f33'], night: ['#040506', '#0d1012'], tint: '#05070a', sun: null, moon: '#3a4044', minB: 0, maxB: 0.8,
      fx: 'eyes', accent: '#4a5358',
      paint(l, r) {
        const g = l.far;
        for (let x = 0; x < 480; x += 2 + ((r() * 10) | 0)) {
          rect(g, r() < 0.5 ? '#2c3236' : '#22272a', x, 8 + ((r() * 30) | 0), 1, SH);
        }
        const m = l.mid;
        for (let x = 0; x < 480; x++) {
          const h = 16 + Math.round(Math.sin(x * 0.0262) * 7 + Math.sin(x * 0.0654) * 4);
          rect(m, '#07080a', x, SH - h - 6, 1, h + 6);
        }
        for (let t = 0; t < 26; t++) {
          const x = (r() * 470) | 0;
          const h = 34 + ((r() * 46) | 0);
          rect(m, '#868e92', x, SH - 22 - h, 1, h + 8);
          for (let b = 0; b < 5; b++) {
            const by = SH - 22 - h + ((r() * h * 0.7) | 0);
            const bl = 2 + ((r() * 9) | 0);
            const dir = r() < 0.5 ? -1 : 1;
            for (let i = 1; i <= bl; i++) rect(m, '#6a7276', x + dir * i, by - ((i / 2) | 0), 1, 1);
          }
        }
        const n = l.near;
        for (let x = 20; x < 480; x += 68) {
          rect(n, '#000', x, SH - 34, 3, 34);
          rect(n, '#000', x - 34, SH - 28, 40, 1);
          rect(n, '#000', x + 3, SH - 24, 34, 1);
        }
      },
    },
    szklo: {
      day: ['#86c8d0', '#e6f6f1'], night: ['#091c2a', '#1c4656'], tint: '#16375e', sun: '#ffffff', moon: '#c8f0f4', minB: 0, maxB: 1,
      fx: 'glint', accent: '#6fae9c',
      paint(l, r) {
        const g = l.far;
        let x = 0;
        while (x < 470) {
          const w = 16 + ((r() * 26) | 0);
          const h = 42 + ((r() * 56) | 0);
          const top = SH - 18 - h;
          const c = r() < 0.5 ? 'rgba(92,168,184,.72)' : 'rgba(128,196,204,.72)';
          poly(g, c, [x, SH - 16, x, top + 12, x + w / 2, top, x + w, top + 12, x + w, SH - 16]);
          poly(g, 'rgba(226,250,247,.45)', [x, top + 12, x + w / 2, top, x + w / 2, SH - 16, x, SH - 16]);
          for (let y = top + 16; y < SH - 18; y += 9) {
            rect(g, 'rgba(240,255,252,.55)', x + 1, y, w - 2, 1);
            for (let wx = x + 3; wx < x + w - 2; wx += 5) {
              if (r() < 0.45) rect(l.lights, '#b8fff2', wx, y + 3, 2, 3);
            }
          }
          x += w + ((r() * 5) | 0);
        }
        const m = l.mid;
        for (let cx = 44; cx < 480; cx += 92) {
          const rx = 34 + ((r() * 8) | 0);
          const ry = 26 + ((r() * 8) | 0);
          ell(m, 'rgba(180,232,226,.5)', cx, SH - 16, rx, ry);
          for (let i = -rx; i <= rx; i += 9) {
            const y = Math.round(Math.sqrt(1 - (i * i) / (rx * rx + 1)) * ry);
            rect(m, '#3f7a80', cx + i, SH - 16 - y, 1, y);
          }
          for (let j = 6; j < ry; j += 7) {
            const wd = Math.round(Math.sqrt(1 - (j * j) / (ry * ry + 1)) * rx);
            rect(m, '#3f7a80', cx - wd, SH - 16 - j, wd * 2, 1);
          }
        }
        const n = l.near;
        rect(n, '#b6d8d4', 0, SH - 10, 480, 10);
        rect(n, '#7fb0ae', 0, SH - 10, 480, 2);
        for (let x = 0; x < 480; x += 48) {
          rect(n, 'rgba(210,244,240,.34)', x, SH - 42, 46, 32);
          rect(n, '#4a8a8e', x + 46, SH - 44, 2, 34);
          poly(n, 'rgba(255,255,255,.55)', [x + 8, SH - 42, x + 18, SH - 42, x + 6, SH - 10, x, SH - 10, x, SH - 22]);
        }
        rect(n, '#4a8a8e', 0, SH - 44, 480, 2);
      },
    },
    czern2: {
      day: ['#8a877f', '#c6c3b8'], night: ['#1a1917', '#2d2c29'], tint: '#191015', sun: '#0b0d0c', moon: '#a03a30', minB: 0, maxB: 0.85,
      fx: 'ash', accent: '#8e2320',
      paint(l, r) {
        /* Świat do góry nogami: ziemia nad głową, domy zwisają */
        const g = l.far;
        for (let x = 0; x < 480; x++) {
          const h = 26 + Math.round(Math.sin(x * 0.0131 * 2) * 10 + Math.sin(x * 0.0524) * 6);
          rect(g, '#55524c', x, 0, 1, h);
        }
        const m = l.mid;
        for (let x = 0; x < 480; x++) {
          const h = 14 + Math.round(Math.sin(x * 0.0393) * 4);
          rect(m, '#17161a', x, 0, 1, h);
        }
        let hx = 10;
        while (hx < 450) {
          const w = 24 + ((r() * 24) | 0);
          const h = 22 + ((r() * 22) | 0);
          rect(m, '#17161a', hx, 12, w, h);
          poly(m, '#17161a', [hx - 3, 12 + h, hx + w + 3, 12 + h, hx + w / 2, 12 + h + 13]);
          for (let wy = 17; wy < 10 + h; wy += 9) {
            for (let wx = hx + 4; wx < hx + w - 6; wx += 9) {
              rect(m, '#3a3730', wx, wy, 4, 5);
              if (r() < 0.55) rect(l.lights, '#e04a38', wx, wy, 4, 5);
            }
          }
          hx += w + 10 + ((r() * 26) | 0);
        }
        const n = l.near;
        rect(n, '#d5d1c6', 0, SH - 8, 480, 8);
        for (let x = 0; x < 480; x += 7) rect(n, '#a6a297', x, SH - 8, 1, 2 + (x % 3));
        for (let x = 30; x < 480; x += 120) {
          rect(n, '#0b0b0d', x, 0, 3, 72);
          rect(n, '#0b0b0d', x - 8, 70, 19, 3);
          rect(n, '#f0b04a', x - 1, 73, 5, 3);
        }
      },
    },
    kosci: {
      day: ['#5c2220', '#c46a4a'], night: ['#160709', '#3b1214'], tint: '#22060c', sun: '#ffb070', moon: '#d9ccb0', minB: 0, maxB: 0.92,
      fx: 'embers', accent: '#d9ccb0',
      paint(l, r) {
        const g = l.far;
        /* żebra olbrzyma */
        for (let x = 16; x < 480; x += 44) {
          for (let t = 0; t < 40; t++) {
            const a = (t / 40) * Math.PI;
            const px0 = Math.round(x + Math.cos(a) * 20);
            const py0 = Math.round(SH - 14 - Math.sin(a) * 74);
            rect(g, '#8f7f68', px0, py0, 3, 3);
          }
        }
        rect(g, '#8f7f68', 0, SH - 16, 480, 3);
        const m = l.mid;
        let x = 6;
        while (x < 450) {
          const s = 22 + ((r() * 14) | 0);
          const stack = 1 + ((r() * 3) | 0);
          for (let i = 0; i < stack; i++) {
            const y = SH - 14 - s * (i + 1);
            const dx = ((r() * 6) | 0) - 3;
            rect(m, '#d4c7ab', x + dx, y, s, s);
            rect(m, '#a4957a', x + dx + s - 3, y, 3, s);
            rect(m, '#a4957a', x + dx, y + s - 2, s, 2);
            const n0 = 1 + ((r() * 6) | 0);
            const u = 3;
            const spots = [[0, 0], [2, 2], [2, 0], [0, 2], [1, 1], [0, 1], [2, 1]];
            const step = Math.floor((s - 8) / 2);
            for (let k = 0; k < n0; k++) {
              rect(m, '#8e2320', x + dx + 3 + spots[k][0] * step, y + 3 + spots[k][1] * step, u, u);
              if (r() < 0.5) rect(l.lights, '#ff7a3a', x + dx + 3 + spots[k][0] * step, y + 3 + spots[k][1] * step, u, u);
            }
          }
          x += s + 12 + ((r() * 24) | 0);
        }
        const n = l.near;
        rect(n, '#2a0d10', 0, SH - 12, 480, 12);
        for (let fx = 10; fx < 480; fx += 58) {
          rect(n, '#cfc2a6', fx, SH - 46, 5, 36);
          ell(n, '#cfc2a6', fx + 2, SH - 49, 4, 4);
          ell(n, '#cfc2a6', fx + 2, SH - 9, 4, 3);
        }
      },
    },
  };

  const SIGNS = {
    mosiadz: { name: 'ZAUŁEK MOSIĘŻNY', floor: '#5a4630', edge: '#c49433', roof: '#7a5520', col: '#553a1c', sign: '#c49433', ink: '#231d15', roofed: true },
    czern1: { name: 'BEZIMIENNA', floor: '#0f1113', edge: '#2a2f33', roof: null, col: '#050607', sign: '#30363a', ink: '#909a9e', roofed: false },
    szklo: { name: 'SZKLANE OGRODY', floor: '#9fc6c2', edge: '#e6f6f1', roof: '#6fae9c', col: '#a4dcd6', sign: '#e6f6f1', ink: '#23413f', roofed: true },
    czern2: { name: 'ODWROTNA', floor: '#a6a297', edge: '#55524c', roof: null, col: '#17161a', sign: '#17161a', ink: '#d5d1c6', roofed: false, flip: true },
    kosci: { name: 'STACJA KOŚCI', floor: '#3b1214', edge: '#d9ccb0', roof: '#a4957a', col: '#cfc2a6', sign: '#d9ccb0', ink: '#3b1214', roofed: true },
  };

  function paintPlatform(c, id) {
    const s = SIGNS[id];
    const g = c.getContext('2d');
    const ground = SH - 16;
    rect(g, s.floor, 0, ground, 480, 16);
    rect(g, s.edge, 0, ground, 480, 2);
    rect(g, px.shade(s.floor, -0.25), 0, SH - 5, 480, 5);

    if (s.roofed) {
      rect(g, s.roof, 0, 0, 480, 8);
      rect(g, px.shade(s.roof, -0.3), 0, 8, 480, 2);
      for (let x = 0; x < 480; x += 16) rect(g, px.shade(s.roof, 0.14), x, 0, 8, 2);
    }

    for (let i = 0; i < CENTERS.length; i++) {
      const xc = CENTERS[i];
      const colX = xc - 36;
      if (s.roofed) {
        rect(g, s.col, colX, 10, 6, ground - 10);
        rect(g, px.shade(s.col, -0.3), colX + 4, 10, 2, ground - 10);
        rect(g, s.col, colX - 3, 10, 12, 3);
        rect(g, s.col, colX - 2, ground - 3, 10, 3);
      } else {
        rect(g, s.col, colX + 2, 18, 3, ground - 18);
      }
      const name = s.name;
      const tw = textW(name);
      const sx = xc - (tw >> 1) - 3;
      const sy = 22;
      const sw = tw + 6;
      if (s.roofed) {
        rect(g, s.col, sx + 4, 10, 1, 12);
        rect(g, s.col, sx + sw - 5, 10, 1, 12);
      }
      rect(g, px.shade(s.sign, -0.35), sx, sy, sw, 11);
      rect(g, s.sign, sx + 1, sy + 1, sw - 2, 9);
      if (s.flip) {
        g.save();
        g.translate(0, sy * 2 + 11);
        g.scale(1, -1);
        text(g, name, sx + 3, sy + 3, s.ink);
        g.restore();
      } else {
        text(g, name, sx + 3, sy + 3, s.ink);
      }
    }

    /* drobiazgi peronu */
    if (id === 'mosiadz') {
      for (const x of [120, 316]) {
        rect(g, '#3e2712', x, ground - 12, 34, 3);
        rect(g, '#3e2712', x + 2, ground - 9, 3, 9);
        rect(g, '#3e2712', x + 29, ground - 9, 3, 9);
      }
    } else if (id === 'szklo') {
      for (const x of [132, 330]) {
        ell(g, 'rgba(226,250,247,.6)', x, ground - 8, 8, 8);
        rect(g, '#3f7a80', x - 1, ground - 3, 2, 3);
        rect(g, '#3f7a52', x - 3, ground - 10, 6, 3);
      }
    } else if (id === 'czern1') {
      rect(g, '#6a7276', 204, ground - 22, 1, 22);
      rect(g, '#6a7276', 200, ground - 16, 9, 1);
    } else if (id === 'kosci') {
      for (const x of [122, 318]) {
        rect(g, '#d4c7ab', x, ground - 14, 14, 14);
        rect(g, '#8e2320', x + 3, ground - 11, 3, 3);
        rect(g, '#8e2320', x + 8, ground - 6, 3, 3);
      }
    }
  }

  const worldCache = {};

  function getWorld(id) {
    const key = WORLD_DEF[id] ? id : 'mosiadz';
    if (worldCache[key]) return worldCache[key];
    const def = WORLD_DEF[key];
    const make = () => {
      const c = mk(480, SH);
      return c;
    };
    const far = make();
    const mid = make();
    const near = make();
    const lights = make();
    const stars = make();
    const platform = make();
    def.paint({ far: far.getContext('2d'), mid: mid.getContext('2d'), near: near.getContext('2d'), lights: lights.getContext('2d') }, seeded(key.length * 977 + key.charCodeAt(0)));
    paintPlatform(platform, key);

    const rs = seeded(key.charCodeAt(1) * 131);
    const sg = stars.getContext('2d');
    for (let i = 0; i < 90; i++) {
      rect(sg, rs() < 0.2 ? '#ffffff' : '#a8b4c4', (rs() * 480) | 0, (rs() * (SH - 40)) | 0, 1, 1);
    }

    const sky = (a, b) => {
      const c = mk(1, SH);
      const g = c.getContext('2d');
      const bands = 9;
      for (let y = 0; y < SH; y++) {
        const t = Math.round((y / SH) * bands) / bands;
        rect(g, mixHex(a, b, t), 0, y, 1, 1);
      }
      return c;
    };

    const disc = (color, r) => {
      if (!color) return null;
      const c = mk(r * 2 + 2, r * 2 + 2);
      ell(c.getContext('2d'), color, r + 1, r + 1, r, r);
      return c;
    };

    const w = {
      id: key, def, far, mid, near, lights, stars, platform,
      skyD: sky(def.day[0], def.day[1]), skyN: sky(def.night[0], def.night[1]),
      sun: disc(def.sun, 11), moon: disc(def.moon, 7),
    };
    worldCache[key] = w;
    return w;
  }

  /* ---------- wnętrze wagonu ---------- */

  let interior = null;
  let doorPanel = null;
  let glowSpr = null;
  let vignette = null;
  let spill = null;
  let needBubble = null;
  let shadowS = null;
  let shadowL = null;
  let slitGlow = null;

  function buildInterior() {
    const c = mk(W, H);
    const g = c.getContext('2d');
    const rng = seeded(4242);

    /* ściana */
    rect(g, '#1c322d', 0, 0, W, H);
    for (let x = 0; x < W; x += 14) rect(g, '#182b27', x, 16, 1, 150);
    rect(g, '#14241f', 0, 151, W, 16);
    rect(g, '#7a5a24', 0, 151, W, 1);
    for (let x = 4; x < W; x += 7) rect(g, '#2f4f45', x, 153, 1, 1);

    /* sufit */
    rect(g, '#0e1916', 0, 0, W, 6);
    rect(g, '#121f1b', 0, 6, W, 5);
    rect(g, '#172720', 0, 11, W, 4);
    rect(g, '#2b4a41', 0, 15, W, 1);
    for (const xc of CENTERS) {
      rect(g, '#0a1310', xc - 49, 0, 2, 15);
    }

    /* okna */
    for (const xc of CENTERS) {
      const x0 = xc - WIN_W / 2;
      rect(g, '#0d1815', x0 - 3, SY - 3, WIN_W + 6, SH + 6);
      rect(g, '#3a5a4f', x0 - 2, SY - 2, WIN_W + 4, 1);
      rect(g, '#3a5a4f', x0 - 2, SY - 2, 1, SH + 3);
      g.clearRect(x0, SY, WIN_W, SH);
      /* zaokrąglone rogi */
      rect(g, '#0d1815', x0, SY, 2, 1);
      rect(g, '#0d1815', x0, SY, 1, 2);
      rect(g, '#0d1815', x0 + WIN_W - 2, SY, 2, 1);
      rect(g, '#0d1815', x0 + WIN_W - 1, SY, 1, 2);
      rect(g, '#0d1815', x0, SY + SH - 1, 2, 1);
      rect(g, '#0d1815', x0, SY + SH - 2, 1, 2);
      rect(g, '#0d1815', x0 + WIN_W - 2, SY + SH - 1, 2, 1);
      rect(g, '#0d1815', x0 + WIN_W - 1, SY + SH - 2, 1, 2);
      /* parapet */
      rect(g, '#2b4a41', x0 - 4, SY + SH + 2, WIN_W + 8, 3);
      rect(g, '#172720', x0 - 4, SY + SH + 5, WIN_W + 8, 1);

      /* odbicie w szybie */
      poly(g, 'rgba(240,250,240,.07)', [x0 + 14, SY, x0 + 26, SY, x0 + 4, SY + SH, x0, SY + SH, x0, SY + 34]);
      poly(g, 'rgba(240,250,240,.05)', [x0 + 54, SY, x0 + 60, SY, x0 + 34, SY + SH, x0 + 28, SY + SH]);

      /* zasłony */
      for (const side of [0, 1]) {
        const cx0 = side ? x0 + WIN_W - 9 : x0;
        const dir = side ? -1 : 1;
        rect(g, '#5a1a1c', cx0, SY, 9, 74);
        for (let i = 2; i < 9; i += 3) rect(g, '#3b1214', cx0 + i, SY, 1, 74);
        const tieX = side ? cx0 + 4 : cx0;
        rect(g, '#5a1a1c', tieX, SY + 74, 5, SH - 74);
        rect(g, '#3b1214', tieX + 2, SY + 76, 1, SH - 76);
        rect(g, '#c49433', tieX - (dir < 0 ? 0 : 0), SY + 72, 6, 3);
      }
    }

    /* półki na bagaż */
    rect(g, '#6b5226', 42, 30, 388, 1);
    rect(g, '#3f3016', 42, 31, 388, 1);
    for (const xc of CENTERS) {
      rect(g, '#6b5226', xc - 46, 16, 1, 15);
      rect(g, '#6b5226', xc + 46, 16, 1, 15);
      /* walizki */
      let bx = xc - 40;
      while (bx < xc + 28) {
        const bw = 12 + ((rng() * 16) | 0);
        const bh = 6 + ((rng() * 7) | 0);
        if (rng() < 0.74) {
          const col = ['#6b4a2c', '#8a7a5a', '#3b1214', '#3f5a52', '#54402f'][(rng() * 5) | 0];
          rect(g, col, bx, 30 - bh, bw, bh);
          rect(g, px.shade(col, -0.3), bx, 29, bw, 1);
          rect(g, '#c49433', bx + 2, 30 - bh, 2, 2);
          rect(g, '#c49433', bx + bw - 4, 30 - bh, 2, 2);
          rect(g, px.shade(col, 0.2), bx + (bw >> 1) - 2, 29 - bh, 5, 1);
        }
        bx += bw + 2 + ((rng() * 8) | 0);
      }
    }

    /* podłoga */
    for (let y = 210; y < 262; y += 6) {
      for (let x = ((y - 210) / 6) % 2 ? -7 : 0; x < W; x += 14) {
        rect(g, ((x / 14) | 0) % 2 === 0 ? '#464234' : '#3b382c', x, y, 14, 6);
      }
    }
    rect(g, '#1c1a14', 0, 210, W, 2);
    rect(g, '#262419', 0, 258, W, 4);
    for (let i = 0; i < 40; i++) {
      rect(g, '#55503f', (rng() * W) | 0, 214 + ((rng() * 42) | 0), 2 + ((rng() * 4) | 0), 1);
    }
    /* przód: podwozie */
    rect(g, '#0a0b0a', 0, 262, W, 8);
    rect(g, '#5a4a2a', 0, 262, W, 1);

    /* ławki */
    for (const xc of CENTERS) {
      const x0 = xc - 45;
      const w0 = 90;
      rect(g, '#2a1f18', x0 - 1, 165, w0 + 2, 34);
      rect(g, '#3f2f24', x0, 166, w0, 32);
      rect(g, '#584333', x0, 166, w0, 2);
      for (let i = 0; i <= 4; i++) rect(g, '#2a1f18', xc - 44 + i * 22, 168, 1, 30);
      for (let i = 0; i < 4; i++) {
        rect(g, '#2a1f18', xc - 33 + i * 22, 182, 1, 1);
      }
      rect(g, '#5a4534', x0, 197, w0, 6);
      rect(g, '#6b523e', x0, 197, w0, 1);
      rect(g, '#241a14', x0, 203, w0, 2);
      rect(g, '#0d0c0a', x0 + 2, 205, w0 - 4, 7);
      rect(g, '#6b5226', xc - 41, 204, 2, 10);
      rect(g, '#6b5226', xc + 39, 204, 2, 10);
    }

    /* lewy koniec wagonu */
    rect(g, '#0f1c18', 0, 0, 8, 262);
    rect(g, '#0a1310', 38, 16, 4, 196);
    rect(g, '#0a1310', 4, 34, 36, 3);
    rect(g, '#0d1815', 6, 37, 2, 175);
    rect(g, '#0d1815', 38, 37, 2, 175);
    rect(g, '#050606', 8, 38, 30, 174);

    /* drzwi do kabiny maszynisty: zawsze zamknięte */
    rect(g, '#0a1310', 430, 0, 50, 262);
    rect(g, '#14241f', 432, 16, 48, 196);
    rect(g, '#050606', 437, 34, 38, 178);
    rect(g, '#121d1a', 439, 36, 34, 176);
    rect(g, '#182722', 441, 38, 30, 172);
    for (let y = 40; y < 208; y += 10) {
      rect(g, '#2f4f45', 442, y, 1, 1);
      rect(g, '#2f4f45', 469, y, 1, 1);
    }
    /* zamalowany bulaj */
    ell(g, '#3a2f1a', 456, 72, 9, 9);
    ell(g, '#060708', 456, 72, 7, 7);
    rect(g, '#20262a', 452, 68, 3, 1);
    /* klamka */
    rect(g, '#c49433', 444, 124, 8, 3);
    rect(g, '#7a5a24', 444, 127, 3, 3);
    /* tabliczka */
    rect(g, '#c2ae84', 444, 42, 26, 11);
    rect(g, '#d8c8a4', 445, 43, 24, 9);
    text(g, 'KABINA', 446, 45, '#231d15');
    /* ćwieki i skrzyżowane listwy */
    rect(g, '#0e1816', 441, 96, 30, 2);
    rect(g, '#0e1816', 441, 160, 30, 2);

    interior = c;

    /* skrzydło lewych drzwi */
    doorPanel = mk(30, 174);
    const d = doorPanel.getContext('2d');
    rect(d, '#20392f', 0, 0, 30, 174);
    rect(d, '#2b4a41', 0, 0, 30, 1);
    rect(d, '#0d1815', 4, 18, 22, 44);
    rect(d, '#0b1820', 5, 19, 20, 42);
    poly(d, 'rgba(240,250,240,.12)', [8, 19, 13, 19, 5, 50, 5, 34]);
    rect(d, '#c49433', 24, 88, 3, 12);
    rect(d, '#182b27', 4, 72, 22, 1);
    rect(d, '#182b27', 4, 130, 22, 1);
    for (let y = 6; y < 170; y += 12) {
      rect(d, '#3a5a4f', 1, y, 1, 1);
      rect(d, '#3a5a4f', 28, y, 1, 1);
    }

    /* poświata lampy, rozsypana rastrem */
    glowSpr = mk(150, 210);
    const gl = glowSpr.getContext('2d');
    const img = gl.createImageData(150, 210);
    for (let y = 0; y < 210; y++) {
      for (let x = 0; x < 150; x++) {
        const dx = (x - 75) / 75;
        const dy = y / 210;
        const spread = 0.34 + dy * 0.66;
        const nx = dx / spread;
        const f = Math.max(0, 1 - Math.sqrt(nx * nx * 0.92 + dy * dy * 0.75));
        const lv = f * 5 + BAYER[(x & 3) + (y & 3) * 4] / 16;
        const a = Math.floor(lv) / 5;
        const i = (y * 150 + x) * 4;
        img.data[i] = 255;
        img.data[i + 1] = 176;
        img.data[i + 2] = 80;
        img.data[i + 3] = a * 96;
      }
    }
    gl.putImageData(img, 0, 0);

    /* winieta */
    vignette = mk(W, H);
    const vg = vignette.getContext('2d');
    const vi = vg.createImageData(W, H);
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const dx = (x - W / 2) / (W / 2);
        const dy = (y - H / 2) / (H / 2);
        const f = Math.min(1, Math.max(0, Math.sqrt(dx * dx * 0.9 + dy * dy * 1.05) - 0.45) * 1.75);
        const lv = f * 6 + BAYER[(x & 3) + (y & 3) * 4] / 16;
        vi.data[(y * W + x) * 4 + 3] = (Math.floor(lv) / 6) * 235;
      }
    }
    vg.putImageData(vi, 0, 0);

    /* światło z okien na podłodze */
    spill = mk(W, 56);
    const sp = spill.getContext('2d');
    for (const xc of CENTERS) {
      poly(sp, '#ffe9b0', [xc - 34, 0, xc + 34, 0, xc + 22, 52, xc - 46, 52]);
    }

    /* dymek potrzeby */
    needBubble = mk(13, 15);
    const nb = needBubble.getContext('2d');
    rect(nb, '#231d15', 1, 0, 11, 12);
    rect(nb, '#231d15', 0, 1, 13, 10);
    rect(nb, '#efe6cf', 1, 1, 11, 10);
    rect(nb, '#231d15', 5, 12, 3, 1);
    rect(nb, '#231d15', 6, 13, 1, 2);
    rect(nb, '#efe6cf', 6, 11, 1, 1);
    rect(nb, '#b0352c', 6, 2, 2, 5);
    rect(nb, '#b0352c', 6, 8, 2, 2);

    const mkShadow = (rx, ry) => {
      const s = mk(rx * 2 + 1, ry * 2 + 1);
      ell(s.getContext('2d'), 'rgba(6,6,4,.5)', rx, ry, rx, ry);
      return s;
    };
    shadowS = mkShadow(9, 2);
    shadowL = mkShadow(17, 3);

    slitGlow = mk(26, 90);
    const sl = slitGlow.getContext('2d');
    const si = sl.createImageData(26, 90);
    for (let y = 0; y < 90; y++) {
      for (let x = 0; x < 26; x++) {
        const dx = Math.abs(x - 13) / 13;
        const dy = Math.abs(y - 45) / 45;
        const f = Math.max(0, 1 - dx * 1.1) * Math.max(0, 1 - dy * dy);
        const lv = f * 4 + BAYER[(x & 3) + (y & 3) * 4] / 16;
        const i = (y * 26 + x) * 4;
        si.data[i] = 255;
        si.data[i + 1] = 190;
        si.data[i + 2] = 90;
        si.data[i + 3] = (Math.floor(lv) / 4) * 120;
      }
    }
    sl.putImageData(si, 0, 0);
  }

  /* ---------- stan ---------- */

  let canvas = null;
  let ctx = null;
  let low = null;
  let g = null;
  let fx = null;
  let cssScale = 1;
  let backing = 1;
  let ready = false;
  let lastView = null;

  let time = 0;
  let scroll = 0;
  let speed = 0;
  let curWorld = null;
  let targetWorld = null;
  let fade = 0;
  let fadeDir = 0;
  let platShown = false;
  let platX = 480;
  let doorOpen = 0;
  let curDt = 0;
  let reduced = false;
  let shakeT = 0;
  let shakeMag = 0;
  let flashT = 0;
  let flashDur = 0;
  let flashColor = '#fff';
  let beatT = 0;
  let beatIdx = 0;
  let bump = 0;
  let frameNo = 0;
  let blackLit = 0;
  let blackNext = 1;
  let slitDim = 0;
  let slitNext = 4;
  let swayX = 0;
  let swayY = 0;

  const lampA = [0.8, 0.8, 0.8, 0.8];
  const lampT = [0.8, 0.8, 0.8, 0.8];

  /* ---------- efekty za oknem ---------- */

  const ON = 22;
  const ox = new Float32Array(ON);
  const oy = new Float32Array(ON);
  const ot = new Float32Array(ON);
  let oSeeded = false;

  function stepOutsideFx(dt, kind) {
    if (!oSeeded) {
      for (let i = 0; i < ON; i++) {
        ox[i] = Math.random() * W;
        oy[i] = Math.random() * SH;
        ot[i] = Math.random() * 6;
      }
      oSeeded = true;
    }
    const drift = speed * 90 * dt;
    for (let i = 0; i < ON; i++) {
      ot[i] += dt;
      switch (kind) {
        case 'steam':
          oy[i] -= 16 * dt;
          ox[i] -= drift * 0.3 + 5 * dt;
          if (oy[i] < -6) { oy[i] = 60 + Math.random() * 30; ox[i] = Math.random() * W; }
          break;
        case 'ash':
          oy[i] -= 9 * dt;
          ox[i] -= drift * 0.5 + 3 * dt;
          if (oy[i] < 0) { oy[i] = SH - 10; ox[i] = Math.random() * W; }
          break;
        case 'embers':
          oy[i] -= 22 * dt;
          ox[i] += Math.sin(ot[i] * 3 + i) * 12 * dt - drift * 0.4;
          if (oy[i] < 0) { oy[i] = SH - 8; ox[i] = Math.random() * W; }
          break;
        default:
          ox[i] -= drift * 0.35;
      }
      if (ox[i] < -8) ox[i] += W + 16;
      if (ox[i] > W + 8) ox[i] -= W + 16;
    }
  }

  function drawOutsideFx(kind) {
    for (let i = 0; i < ON; i++) {
      const x = ox[i] | 0;
      const y = (SY + oy[i]) | 0;
      switch (kind) {
        case 'steam': {
          const lift = 1 - oy[i] / 90;
          g.globalAlpha = 0.5 - lift * 0.3;
          const r = 2 + ((lift * 5) | 0);
          g.fillStyle = '#efe1c6';
          g.fillRect(x - r, y - (r >> 1), r * 2, r);
          g.fillRect(x - (r >> 1), y - r, r, r * 2);
          g.globalAlpha = 1;
          break;
        }
        case 'eyes': {
          const on = Math.sin(ot[i] * 0.8 + i * 1.7) > 0.84;
          if (on && i % 2 === 0) {
            g.fillStyle = '#e8efe9';
            const ey = SY + 64 + (i * 7) % 34;
            g.fillRect(x, ey, 1, 1);
            g.fillRect(x + 4, ey, 1, 1);
          }
          break;
        }
        case 'glint': {
          const p = Math.sin(ot[i] * 2.2 + i * 2.1);
          if (p > 0.8) {
            g.fillStyle = '#ffffff';
            const gy = SY + (i * 13) % 80;
            g.fillRect(x, gy - 2, 1, 5);
            g.fillRect(x - 2, gy, 5, 1);
          }
          break;
        }
        case 'ash':
          g.fillStyle = '#26241f';
          g.fillRect(x, y, 1 + (i % 2), 1);
          break;
        case 'embers':
          g.fillStyle = i % 3 ? '#ff8a3a' : '#ffd06a';
          g.fillRect(x, y, 1, 1 + (i % 2));
          break;
        default:
      }
    }
  }

  /* wir tunelu: mały bufor pikseli liczony co klatkę */
  const VW = 240;
  const VH = 57;
  let vCanvas = null;
  let vCtx = null;
  let vImg = null;
  let v32 = null;
  let vA = null;
  let vR = null;
  const SIN = new Int16Array(256);
  const VPAL = new Uint32Array(32);

  function initVortex() {
    vCanvas = mk(VW, VH);
    vCtx = vCanvas.getContext('2d');
    vImg = vCtx.createImageData(VW, VH);
    v32 = new Uint32Array(vImg.data.buffer);
    vA = new Uint8Array(VW * VH);
    vR = new Uint8Array(VW * VH);
    for (let y = 0; y < VH; y++) {
      for (let x = 0; x < VW; x++) {
        const dx = x - VW / 2;
        const dy = (y - VH / 2) * 2.1;
        const i = y * VW + x;
        vA[i] = ((Math.atan2(dy, dx) / (Math.PI * 2) + 0.5) * 255) | 0;
        vR[i] = Math.min(255, Math.log(Math.sqrt(dx * dx + dy * dy) + 1) * 46) | 0;
      }
    }
    for (let i = 0; i < 256; i++) SIN[i] = Math.round(Math.sin((i / 256) * Math.PI * 2) * 63);
    const stops = [[6, 4, 14], [38, 12, 70], [20, 74, 92], [111, 174, 156], [216, 150, 62], [246, 206, 138]];
    for (let i = 0; i < 32; i++) {
      const t = (i / 31) * (stops.length - 1);
      const a = Math.floor(t);
      const b = Math.min(stops.length - 1, a + 1);
      const f = t - a;
      const r = stops[a][0] + (stops[b][0] - stops[a][0]) * f;
      const gr = stops[a][1] + (stops[b][1] - stops[a][1]) * f;
      const bl = stops[a][2] + (stops[b][2] - stops[a][2]) * f;
      VPAL[i] = ((255 << 24) | (Math.round(bl) << 16) | (Math.round(gr) << 8) | Math.round(r)) >>> 0;
    }
  }

  function drawVortex() {
    const T = reduced ? (time * 10) | 0 : (time * 70) | 0;
    const n = VW * VH;
    for (let i = 0; i < n; i++) {
      const a = vA[i];
      const r = vR[i];
      const val = SIN[(a * 5 + r * 3 - T * 3) & 255] + SIN[(r * 8 - T * 4) & 255];
      let idx = (val + 128) >> 3;
      if (r < 90) idx = (idx * r) / 90;
      v32[i] = VPAL[idx & 31];
    }
    vCtx.putImageData(vImg, 0, 0);
    g.drawImage(vCanvas, 0, SY, W, SH);
  }

  function drawLayer(c, off) {
    let x = -Math.floor(off % 480);
    if (x > 0) x -= 480;
    g.drawImage(c, x, SY);
    g.drawImage(c, x + 480, SY);
  }

  function brightness(v, def) {
    const b = 0.5 - 0.5 * Math.cos(v.dayT * Math.PI * 2);
    return def.minB + (def.maxB - def.minB) * b;
  }

  function drawOutside(v) {
    if (v.phase === 'tunnel') {
      drawVortex();
      return 0.5;
    }
    const w = getWorld(curWorld);
    const def = w.def;
    const b = brightness(v, def);

    g.drawImage(w.skyN, 0, SY, W, SH);
    if (b > 0.01) {
      g.globalAlpha = b;
      g.drawImage(w.skyD, 0, SY, W, SH);
      g.globalAlpha = 1;
    }
    if (b < 0.6) {
      g.globalAlpha = 1 - b / 0.6;
      g.drawImage(w.stars, 0, SY);
      g.globalAlpha = 1;
    }

    /* słońce i księżyc */
    const sunP = (v.dayT - 0.25) * 2;
    if (w.sun && sunP > -0.1 && sunP < 1.1) {
      g.drawImage(w.sun, (30 + 410 * sunP) | 0, (SY + 76 - Math.sin(Math.max(0, Math.min(1, sunP)) * Math.PI) * 66) | 0);
    }
    const moonP = (((v.dayT + 0.5) % 1) - 0.25) * 2;
    if (w.moon && moonP > -0.1 && moonP < 1.1) {
      g.drawImage(w.moon, (30 + 410 * moonP) | 0, (SY + 70 - Math.sin(Math.max(0, Math.min(1, moonP)) * Math.PI) * 58) | 0);
    }

    drawLayer(w.far, scroll * 0.12);
    drawLayer(w.mid, scroll * 0.38);

    /* nocne przyciemnienie krajobrazu */
    const night = 1 - b;
    if (night > 0.02) {
      g.globalCompositeOperation = 'multiply';
      g.globalAlpha = night * 0.86;
      g.fillStyle = def.tint;
      g.fillRect(0, SY, W, SH);
      g.globalCompositeOperation = 'source-over';
      g.globalAlpha = night;
      drawLayer(w.lights, scroll * 0.38);
      g.globalAlpha = 1;
    }

    drawOutsideFx(def.fx);
    drawLayer(w.near, scroll * 1.4);

    if (platShown) {
      g.drawImage(w.platform, Math.round(platX), SY);
    }
    return b;
  }

  /* ---------- pasażerowie ---------- */

  const pMap = new Map();

  function stepAndDrawEntry(e, id) {
    const dt = curDt;
    if (e.seen !== frameNo && !e.leaving) e.leaving = true;

    if (e.leaving) {
      e.a -= dt * 2.2;
      if (e.a <= 0) {
        pMap.delete(id);
        return;
      }
    } else if (e.a < 1) {
      e.a = Math.min(1, e.a + dt * 2);
    }

    e.blink -= dt;
    if (e.blink < -0.13) e.blink = 2 + Math.random() * 6;

    if (!e.spr0) {
      e.spr0 = TTH.Sprites._personCanvas(e.look, true, 0, false);
      e.spr1 = TTH.Sprites._personCanvas(e.look, true, 1, false);
      e.sil = TTH.Sprites._personCanvas(e.look, true, 0, true);
    }

    const seat = SEATS[e.seat];
    if (!seat) return;
    const lift = Math.round((1 - e.a) * 5);
    const bob = !reduced && speed > 0.3 && (beatIdx + e.seat * 7) % 5 === 0 ? 1 : 0;
    const x = seat.x - 13;
    const y = seat.y - 56 + bob + (e.leaving ? lift : -lift);

    if (e.a < 1) g.globalAlpha = Math.round(e.a * 4) / 4;
    g.drawImage(e.blink < 0 && !reduced ? e.spr1 : e.spr0, x, y);
    g.globalAlpha = 1;

    if (e.shimmer > 0) {
      e.shimmer -= dt;
      if (((e.shimmer * 16) | 0) % 2 === 0) {
        g.fillStyle = '#f7ecc8';
        g.fillRect(seat.x - 9, y + 14, 1, 1);
        g.fillRect(seat.x + 9, y + 20, 1, 1);
        g.fillRect(seat.x - 3, y + 8, 1, 1);
        g.fillRect(seat.x + 5, y + 10, 1, 1);
      }
    }

    if (e.need && !e.leaving) {
      const by = y + 2 + (reduced ? 0 : Math.round(Math.sin(time * 4 + e.seat) * 1.4));
      g.drawImage(needBubble, seat.x + 3, by);
    }
  }

  function drawSil(e) {
    const seat = SEATS[e.seat];
    if (!seat || !e.sil) return;
    if (e.a < 0.4) return;
    g.drawImage(e.sil, seat.x - 13, seat.y - 56);
  }

  function syncPassengers(list) {
    frameNo++;
    const S = TTH.Sprites;
    for (let i = 0; i < list.length; i++) {
      const p = list[i];
      if (p.seat >= SEATS.length || p.seat < 0) continue;
      let e = pMap.get(p.id);
      if (!e) {
        e = {
          a: 0, seen: 0, leaving: false, seat: p.seat, look: p.look, hash: S._hash(p.look), spr0: null, spr1: null, sil: null,
          need: false, changedAt: p.changedAt || 0, shimmer: 0, blink: Math.random() * 6,
        };
        pMap.set(p.id, e);
      }
      e.seen = frameNo;
      e.leaving = false;
      e.seat = p.seat;
      e.need = !!p.need;
      const h = S._hash(p.look);
      if (h !== e.hash) {
        e.hash = h;
        e.look = p.look;
        e.spr0 = null;
        e.shimmer = 0.9;
      }
      if ((p.changedAt || 0) !== e.changedAt) {
        e.changedAt = p.changedAt || 0;
        e.shimmer = 0.9;
      }
    }
  }

  /* ---------- zwierzęta, znaleziska, pupil ---------- */

  const mapU = (u) => FLOOR.x0 + (FLOOR.x1 - FLOOR.x0) * u;
  const mapV = (v) => FLOOR.y0 + (FLOOR.y1 - FLOOR.y0) * v;

  const VSIZE = { szczur: [18, 8, 14], gacek: [16, 8, 7], wij: [22, 5, 16], kruk: [18, 13, 9], dzik: [34, 17, 7] };

  const vmScratch = [];

  function verminBox(m) {
    const s = VSIZE[m.kind] || VSIZE.szczur;
    let y = mapV(m.v);
    if (m.kind === 'gacek') y -= 22 + Math.sin(time * 5 + m.id * 1.3) * 5;
    return { x: mapU(m.u), y: y, w: s[0], h: s[1] };
  }

  function drawVermin(m) {
    const S = TTH.Sprites;
    const s = VSIZE[m.kind] || VSIZE.szczur;
    const flip = m.vx < 0;
    const f = reduced ? 0 : Math.floor(time * s[2] + m.id) % 2;
    const white = m.hitT > 0 && !reduced;
    const spr = S._verminCanvas(m.kind, f, flip, white);
    const x = Math.round(mapU(m.u) - s[0] / 2);
    let y = Math.round(mapV(m.v) - s[1]);
    const sh = m.kind === 'dzik' ? shadowL : shadowS;
    g.drawImage(sh, Math.round(mapU(m.u) - sh.width / 2), Math.round(mapV(m.v) - 2));
    if (m.kind === 'gacek') y -= Math.round(22 + Math.sin(time * 5 + m.id * 1.3) * 5);
    if (m.kind === 'kruk' && f === 1) y -= 1;
    g.drawImage(spr, x, y);

    if (m.hp < m.maxHp || m.hitT > 0) {
      const bw = Math.max(12, s[0] - 2);
      const bx = Math.round(mapU(m.u) - bw / 2);
      const by = y - 5;
      rect(g, '#0b0d0c', bx - 1, by - 1, bw + 2, 4);
      rect(g, '#5a1418', bx, by, bw, 2);
      const fw = Math.round(bw * Math.max(0, m.hp / m.maxHp));
      if (fw > 0) rect(g, '#e0645a', bx, by, fw, 2);
    }
  }

  function drawLoot(l) {
    const S = TTH.Sprites;
    const r = l.ttl / (l.maxTtl || 1);
    if (r < 0.3 && !reduced && Math.floor(time * (10 + (0.3 - r) * 40)) % 2 === 0) return;
    const x = Math.round(mapU(l.u) - 8);
    const bob = reduced ? 0 : Math.round(Math.sin(time * 3.5 + l.id) * 1.5);
    const y = Math.round(mapV(l.v) - 16 + bob);
    g.drawImage(shadowS, x - 1, Math.round(mapV(l.v) - 2));
    g.drawImage(S._iconBase(l.item), x, y);
    if (!reduced) {
      const t = (time * 5 + l.id * 2.3) % 6;
      if (t < 1) {
        g.fillStyle = '#fff4dc';
        const sx = x + 2 + ((l.id * 5) % 12);
        const sy = y + ((l.id * 3) % 9);
        g.fillRect(sx, sy - 1, 1, 3);
        g.fillRect(sx - 1, sy, 3, 1);
      }
    }
  }

  let petHeart = 0;

  function drawPet(p) {
    const S = TTH.Sprites;
    const m = p.mood || 'idle';
    let rate = 1.4;
    let hop = 0;
    if (m === 'happy') { rate = 3.5; hop = reduced ? 0 : Math.abs(Math.sin(time * 7)) * 3; }
    else if (m === 'hunt') { rate = 9; hop = reduced ? 0 : Math.abs(Math.sin(time * 12)) * 2; }
    else if (m === 'alert') { rate = 0; }
    const f = reduced || rate === 0 ? 0 : Math.floor(time * rate) % 2;
    const spr = S._petCanvas(p.kind, f, true);
    const x = PET_POS.x - 13;
    const y = Math.round(PET_POS.y - 20 - hop);
    g.drawImage(shadowS, PET_POS.x - 9, PET_POS.y - 2);
    g.drawImage(spr, x, y);

    if (m === 'alert') {
      const on = reduced || Math.floor(time * 5) % 2 === 0;
      if (on) {
        rect(g, '#f0b04a', PET_POS.x + 8, y - 8, 2, 5);
        rect(g, '#f0b04a', PET_POS.x + 8, y - 2, 2, 2);
      }
    }
    if (m === 'happy') {
      petHeart += curDt;
      if (petHeart > 0.55) {
        petHeart = 0;
        spawn(PET_POS.x, y - 2, 2, 'meat', 22);
      }
    }
  }

  /* ---------- cząsteczki ---------- */

  const PN = 160;
  const pX = new Float32Array(PN);
  const pY = new Float32Array(PN);
  const pVX = new Float32Array(PN);
  const pVY = new Float32Array(PN);
  const pL = new Float32Array(PN);
  const pC = new Uint8Array(PN);
  let pHead = 0;
  const PCOL = {
    item: ['#f3e6c4', '#c2ae84'],
    crit: ['#f0b04a', '#fff4dc'],
    meat: ['#c9493f', '#8e2320'],
    bad: ['#ff6a50', '#3b1214'],
    good: ['#8fe0c8', '#6fae9c'],
  };
  const PALL = ['#f3e6c4', '#c2ae84', '#f0b04a', '#fff4dc', '#c9493f', '#8e2320', '#ff6a50', '#3b1214', '#8fe0c8', '#6fae9c'];
  const PIDX = { item: 0, crit: 2, meat: 4, bad: 6, good: 8 };

  function spawn(x, y, n, kind, spd) {
    const base = PIDX[kind] != null ? PIDX[kind] : 0;
    for (let i = 0; i < n; i++) {
      const j = pHead;
      pHead = (pHead + 1) % PN;
      const a = Math.random() * Math.PI * 2;
      const s = (spd || 60) * (0.35 + Math.random());
      pX[j] = x;
      pY[j] = y;
      pVX[j] = Math.cos(a) * s;
      pVY[j] = Math.sin(a) * s - 22;
      pL[j] = 0.3 + Math.random() * 0.45;
      pC[j] = base + (Math.random() < 0.5 ? 1 : 0);
    }
  }

  function drawParticles(dt) {
    for (let i = 0; i < PN; i++) {
      if (pL[i] <= 0) continue;
      pL[i] -= dt;
      pVY[i] += 150 * dt;
      pX[i] += pVX[i] * dt;
      pY[i] += pVY[i] * dt;
      g.fillStyle = PALL[pC[i]];
      g.fillRect(pX[i] | 0, pY[i] | 0, pL[i] > 0.2 ? 2 : 1, pL[i] > 0.2 ? 2 : 1);
    }
  }

  /* ---------- klatka ---------- */

  const BEATS = [0.17, 0.46, 0.17, 0.27];

  function update(dt, v) {
    reduced = !!v.reduced;
    const stopped = v.phase === 'stop' || v.phase === 'black' || v.phase === 'demon';

    if (curWorld === null) {
      curWorld = targetWorld = v.worldId;
      if (stopped) {
        platShown = true;
        platX = 0;
      }
    }
    if (v.worldId !== targetWorld) {
      targetWorld = v.worldId;
      fadeDir = 1;
    }
    if (fadeDir === 1) {
      fade += dt / 0.28;
      if (fade >= 1) {
        fade = 1;
        fadeDir = -1;
        curWorld = targetWorld;
        if (!stopped) platShown = false;
      }
    } else if (fadeDir === -1) {
      fade -= dt / 0.34;
      if (fade <= 0) {
        fade = 0;
        fadeDir = 0;
      }
    }

    let target;
    if (stopped) target = 0;
    else if (v.phase === 'tunnel') target = 2.2;
    else if (v.travelT < 0.06) target = 0.3 + v.travelT * 11;
    else if (v.travelT > 0.93) target = 0.34 + (1 - v.travelT) * 9;
    else target = 1;
    speed += (target - speed) * Math.min(1, dt * 2.3);
    if (speed < 0.003 && target === 0) speed = 0;
    scroll += speed * dt * (reduced ? 45 : 150);

    if (stopped) {
      if (!platShown) {
        platShown = true;
        platX = reduced ? 0 : 480;
      }
      platX += (0 - platX) * Math.min(1, dt * 3.1);
      if (Math.abs(platX) < 0.6) platX = 0;
    } else if (platShown) {
      platX -= dt * 90 + speed * dt * 300;
      if (platX < -490) platShown = false;
    }

    const wantOpen = v.phase === 'stop' || v.phase === 'black' ? 1 : 0;
    doorOpen += (wantOpen - doorOpen) * Math.min(1, dt * 3.5);

    /* rytm torów */
    bump = 0;
    if (speed > 0.25 && !reduced) {
      beatT += dt * (0.55 + speed * 0.45);
      if (beatT > BEATS[beatIdx & 3]) {
        beatT = 0;
        beatIdx++;
      }
      if (beatT < 0.045) bump = 1;
    }

    swayX = 0;
    swayY = bump;
    if (!reduced && speed > 0.2) {
      swayX = Math.sin(time * 1.3) * speed > 0.72 ? 1 : Math.sin(time * 1.3) * speed < -0.72 ? -1 : 0;
    }
    if (shakeT > 0) {
      shakeT -= dt;
      if (!reduced) {
        const m = shakeMag * Math.max(0, shakeT / 0.3);
        swayX += Math.round((Math.random() - 0.5) * 2 * m);
        swayY += Math.round((Math.random() - 0.5) * 2 * m);
      }
    }

    /* lampy */
    const dim = !!v.dim;
    for (let i = 0; i < 4; i++) {
      if (Math.random() < (dim ? 0.08 : 0.02)) lampT[i] = dim ? 0.1 + Math.random() * 0.4 : 0.55 + Math.random() * 0.3;
      else if (Math.random() < 0.12) lampT[i] = dim ? 0.35 : 0.9;
      lampA[i] += (lampT[i] - lampA[i]) * Math.min(1, dt * (reduced ? 2 : 20));
    }

    if (v.phase === 'black') {
      blackNext -= dt;
      if (blackNext <= 0) {
        blackNext = 0.4 + Math.random() * 1.8;
        blackLit = reduced ? 0 : 0.07 + Math.random() * 0.09;
      }
    }
    if (blackLit > 0) blackLit -= dt;

    slitNext -= dt;
    if (slitNext <= 0) {
      slitNext = 3 + Math.random() * 9;
      slitDim = 0.5;
    }
    if (slitDim > 0) slitDim -= dt;
  }

  function drawInterior(v, b) {
    const w = getWorld(curWorld);
    g.drawImage(interior, 0, 0);

    /* podkłady pod wagonem */
    const off = Math.floor((scroll * 1.8) % 18);
    for (let x = -off; x < W; x += 18) rect(g, '#2a2620', x, 264, 7, 5);
    rect(g, '#5e5a50', 0, 263, W, 1);

    /* drzwi wejściowe */
    const open = Math.round(doorOpen * 28);
    if (open > 0) {
      rect(g, '#050606', 8, 38, 30, 174);
      g.globalAlpha = 0.28 + 0.32 * b;
      rect(g, w.def.accent, 10, 42, open, 170);
      g.globalAlpha = 1;
    }
    const dw = 30 - open;
    if (dw > 0) g.drawImage(doorPanel, open, 0, dw, 174, 8, 38, dw, 174);

    /* światło z okien na podłodze */
    if (b > 0.05 && v.phase !== 'tunnel') {
      g.globalCompositeOperation = 'lighter';
      g.globalAlpha = b * 0.09;
      g.drawImage(spill, 0, 208);
      g.globalAlpha = 1;
      g.globalCompositeOperation = 'source-over';
    }

    /* szpara w drzwiach kabiny */
    const pulse = 0.65 + Math.sin(time * 2.1) * 0.2 + (v.tension || 0) * 0.3;
    const covered = slitDim > 0 && !reduced;
    if (!covered) {
      g.globalCompositeOperation = 'lighter';
      g.globalAlpha = Math.min(1, pulse);
      g.drawImage(slitGlow, 425, 96);
      g.globalCompositeOperation = 'source-over';
      g.globalAlpha = 1;
      g.fillStyle = '#ffd98a';
      g.fillRect(438, 116, 1, 50);
      g.fillStyle = '#fff4dc';
      g.fillRect(438, 130, 1, 16);
    } else {
      g.fillStyle = '#6a4a20';
      g.fillRect(438, 116, 1, 50);
    }

    /* oprawy lamp */
    for (let i = 0; i < 4; i++) {
      const xc = CENTERS[i];
      const a = lampA[i];
      rect(g, '#2b2a1e', xc - 13, 8, 26, 2);
      rect(g, a > 0.4 ? '#ffd98a' : '#6a5a30', xc - 11, 10, 22, 4);
      rect(g, a > 0.7 ? '#fff4dc' : '#a88a4a', xc - 9, 11, 18, 1);
    }
  }

  function drawLights(v) {
    const dem = v.demon || 0;
    const base = v.phase === 'stop' ? 1.05 : 0.92;
    g.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 4; i++) {
      g.globalAlpha = Math.min(1, lampA[i] * base * (1 - dem * 0.55));
      g.drawImage(glowSpr, CENTERS[i] - 75, 12);
    }
    g.globalCompositeOperation = 'source-over';
    g.globalAlpha = 1;
  }

  function drawActors(v) {
    const lootList = v.loot || EMPTY;
    for (let i = 0; i < lootList.length; i++) drawLoot(lootList[i]);
    if (v.pet) drawPet(v.pet);

    const list = v.vermin || EMPTY;
    const n = list.length;
    for (let i = 0; i < n; i++) {
      let j = i;
      const item = list[i];
      vmScratch[j] = item;
      while (j > 0 && vmScratch[j - 1].v > item.v) {
        vmScratch[j] = vmScratch[j - 1];
        j--;
      }
      vmScratch[j] = item;
    }
    for (let i = 0; i < n; i++) drawVermin(vmScratch[i]);
    vmScratch.length = 0;
  }

  function drawDemon(v) {
    const d = v.demon || 0;
    if (d < 0.01) return;

    g.globalCompositeOperation = 'multiply';
    g.globalAlpha = Math.min(1, d) * 0.82;
    g.fillStyle = '#a8282a';
    g.fillRect(0, 0, W, H);
    g.globalCompositeOperation = 'source-over';
    g.globalAlpha = 1;

    const S = TTH.Sprites;
    const mood = (v.tension || 0) > 0.8 ? 'angry' : (v.tension || 0) > 0.45 ? 'grin' : 'calm';
    const spr = S._demonBase(mood, true);
    const sz = S._demonSize;
    const slide = Math.round((1 - d) * 24);
    const a = reduced ? d : Math.ceil(d * 5) / 5;
    g.globalAlpha = a;
    g.drawImage(shadowL, DEMON_POS.x - 18, DEMON_POS.y - 3);
    g.drawImage(spr, DEMON_POS.x - (sz.w >> 1) + slide, DEMON_POS.y - sz.h);
    g.globalAlpha = 1;
  }

  function drawBlackout(v) {
    const bo = v.blackout || 0;
    if (bo < 0.01) return;
    const lit = blackLit > 0;
    const strength = lit ? bo * 0.34 : bo * 0.9;
    g.globalAlpha = strength;
    g.fillStyle = '#060a0e';
    g.fillRect(0, 0, W, H);
    g.globalAlpha = 1;
    if (bo > 0.55 && !lit) pMap.forEach(drawSil);
  }

  function frame(dt, v) {
    if (!ready || !v) return;
    lastView = v;
    if (!(dt > 0)) dt = 0;
    dt = Math.min(dt, 0.1);
    curDt = dt;
    time += dt;
    update(dt, v);

    g.setTransform(1, 0, 0, 1, 0, 0);
    g.globalAlpha = 1;
    g.fillStyle = '#050606';
    g.fillRect(0, 0, W, H);

    stepOutsideFx(dt, getWorld(curWorld).def.fx);
    const b = drawOutside(v);
    if (fade > 0) {
      g.globalAlpha = Math.min(1, fade);
      g.fillStyle = '#020303';
      g.fillRect(0, SY, W, SH);
      g.globalAlpha = 1;
    }

    g.setTransform(1, 0, 0, 1, swayX, swayY);
    drawInterior(v, b);
    syncPassengers(v.passengers || EMPTY);
    pMap.forEach(stepAndDrawEntry);
    drawActors(v);
    drawLights(v);
    drawDemon(v);
    drawBlackout(v);
    g.setTransform(1, 0, 0, 1, 0, 0);

    const vg = 0.3 + (v.tension || 0) * 0.65;
    g.globalAlpha = Math.min(1, vg);
    g.drawImage(vignette, 0, 0);
    g.globalAlpha = 1;

    drawParticles(dt);

    if (flashT > 0) {
      flashT -= dt;
      g.globalAlpha = Math.max(0, flashT / flashDur) * (reduced ? 0.2 : 0.75);
      g.fillStyle = flashColor;
      g.fillRect(0, 0, W, H);
      g.globalAlpha = 1;
    }

    ctx.drawImage(low, 0, 0, W * backing, H * backing);
  }

  /* ---------- wejście, układ ---------- */

  function resize() {
    if (!canvas) return;
    const parent = canvas.parentElement;
    if (!parent) return;
    if (getComputedStyle(parent).position === 'static') parent.style.position = 'relative';
    let pw = parent.clientWidth;
    let ph = parent.clientHeight;
    if (pw < 2) return;
    if (ph < 20) {
      parent.style.aspectRatio = W + ' / ' + H;
      ph = parent.clientHeight || Math.round((pw * H) / W);
    }
    cssScale = Math.min(pw / W, ph / H);
    const cw = Math.floor(W * cssScale);
    const ch = Math.floor(H * cssScale);
    const left = (pw - cw) >> 1;
    const top = (ph - ch) >> 1;
    for (const el of [canvas, fx]) {
      if (!el) continue;
      el.style.position = 'absolute';
      el.style.left = left + 'px';
      el.style.top = top + 'px';
      el.style.width = cw + 'px';
      el.style.height = ch + 'px';
    }
    if (fx) fx.style.setProperty('--tth-scale', cssScale.toFixed(3));

    const dpr = window.devicePixelRatio || 1;
    const nb = Math.max(1, Math.min(6, Math.ceil(cssScale * dpr - 0.02)));
    if (nb !== backing || canvas.width !== W * nb) {
      backing = nb;
      canvas.width = W * nb;
      canvas.height = H * nb;
      ctx = canvas.getContext('2d', { alpha: false });
    }
    ctx.imageSmoothingEnabled = false;
    canvas.style.imageRendering = Math.abs(cw * dpr - W * nb) < 0.6 ? 'pixelated' : 'auto';
    if (lastView) frame(0, lastView);
  }

  function injectStyle() {
    if (document.getElementById('tth-scene-style')) return;
    const st = document.createElement('style');
    st.id = 'tth-scene-style';
    st.textContent = `
.tth-fx-layer{pointer-events:none;overflow:hidden;contain:strict}
.tth-fl{position:absolute;transform:translate(-50%,-50%);font-family:var(--font-dane,'Jersey 10','Courier New',monospace);
  font-size:calc(var(--tth-scale,2)*8.5px);line-height:1;white-space:nowrap;color:#f3e6c4;
  text-shadow:1px 0 0 #0b0d0c,-1px 0 0 #0b0d0c,0 1px 0 #0b0d0c,0 -1px 0 #0b0d0c,1px 1px 0 #0b0d0c;
  animation:tth-rise .95s ease-out forwards;will-change:transform,opacity}
.tth-fl-crit{color:#f0b04a;font-size:calc(var(--tth-scale,2)*13px);animation:tth-pop .95s ease-out forwards}
.tth-fl-meat{color:#ef7a70}
.tth-fl-bad{color:#ff7a6a}
.tth-fl-good{color:#8fe0c8}
@keyframes tth-rise{0%{opacity:0;transform:translate(-50%,-30%)}12%{opacity:1}70%{opacity:1}100%{opacity:0;transform:translate(-50%,calc(var(--tth-scale,2)*-22px))}}
@keyframes tth-pop{0%{opacity:0;transform:translate(-50%,-30%) scale(.5)}14%{opacity:1;transform:translate(-50%,-70%) scale(1.25)}28%{transform:translate(-50%,-85%) scale(1)}70%{opacity:1}100%{opacity:0;transform:translate(-50%,calc(var(--tth-scale,2)*-26px))}}
@media (prefers-reduced-motion:reduce){.tth-fl,.tth-fl-crit{animation:tth-fade .9s linear forwards}}
@keyframes tth-fade{0%,70%{opacity:1}100%{opacity:0}}
`;
    document.head.appendChild(st);
  }

  function init(canvasEl, fxLayerEl) {
    px = TTH.Sprites._px;
    canvas = canvasEl;
    fx = fxLayerEl || null;
    low = mk(W, H);
    g = low.getContext('2d');
    g.imageSmoothingEnabled = false;
    ctx = canvas.getContext('2d', { alpha: false });
    injectStyle();
    if (fx) fx.classList.add('tth-fx-layer');
    buildInterior();
    initVortex();
    resize();
    window.addEventListener('resize', resize);
    if (window.ResizeObserver && canvas.parentElement) {
      new ResizeObserver(resize).observe(canvas.parentElement);
    }
    ready = true;
  }

  function toLogical(cssX, cssY) {
    return { x: cssX / cssScale, y: cssY / cssScale };
  }

  function pick(cssX, cssY) {
    const p = toLogical(cssX, cssY);
    const v = lastView;
    if (!v) return { type: 'car' };

    const list = v.vermin || EMPTY;
    let best = null;
    let bestD = 1e9;
    for (let i = 0; i < list.length; i++) {
      const b = verminBox(list[i]);
      const hw = Math.max(13, b.w / 2 + 5);
      const hh = Math.max(11, b.h / 2 + 6);
      const cy = b.y - b.h / 2;
      const dx = Math.abs(p.x - b.x);
      const dy = Math.abs(p.y - cy);
      if (dx <= hw && dy <= hh) {
        const d = dx + dy;
        if (d < bestD) {
          bestD = d;
          best = list[i];
        }
      }
    }
    if (best) return { type: 'vermin', id: best.id };

    const loot = v.loot || EMPTY;
    for (let i = loot.length - 1; i >= 0; i--) {
      const x = mapU(loot[i].u);
      const y = mapV(loot[i].v) - 8;
      if (Math.abs(p.x - x) <= 13 && Math.abs(p.y - y) <= 13) return { type: 'loot', id: loot[i].id };
    }

    const ps = v.passengers || EMPTY;
    for (let i = 0; i < ps.length; i++) {
      const pp = ps[i];
      if (!pp.need) continue;
      const seat = SEATS[pp.seat];
      if (!seat) continue;
      if (Math.abs(p.x - (seat.x + 9)) <= 11 && Math.abs(p.y - (seat.y - 48)) <= 12) return { type: 'need', id: pp.id };
    }

    if (v.pet && Math.abs(p.x - PET_POS.x) <= 18 && p.y >= PET_POS.y - 24 && p.y <= PET_POS.y + 4) return { type: 'pet' };
    return { type: 'car' };
  }

  function hover(cssX, cssY) {
    const p = toLogical(cssX, cssY);
    const v = lastView;
    if (!v) return null;
    const ps = v.passengers || EMPTY;
    for (let i = 0; i < ps.length; i++) {
      const seat = SEATS[ps[i].seat];
      if (!seat) continue;
      if (Math.abs(p.x - seat.x) <= 11 && p.y >= seat.y - 46 && p.y <= seat.y) return ps[i].id;
    }
    return null;
  }

  /* floatery DOM */
  const flPool = [];
  let flLive = 0;

  function flEnd(ev) {
    const el = ev.currentTarget;
    if (el.parentNode) el.parentNode.removeChild(el);
    flLive--;
    flPool.push(el);
  }

  function floater(x, y, str, kind) {
    if (!fx || flLive > 40) return;
    let el = flPool.pop();
    if (!el) {
      el = document.createElement('div');
      el.addEventListener('animationend', flEnd);
    }
    el.className = 'tth-fl tth-fl-' + (kind || 'item');
    el.textContent = str;
    el.style.left = Math.round((x + (Math.random() - 0.5) * 12) * cssScale) + 'px';
    el.style.top = Math.round((y + (Math.random() - 0.5) * 5) * cssScale) + 'px';
    fx.appendChild(el);
    flLive++;
  }

  function burst(x, y, kind) {
    if (reduced) {
      spawn(x, y, 3, kind, 30);
      return;
    }
    const n = kind === 'crit' ? 18 : kind === 'item' ? 7 : 11;
    spawn(x, y, n, kind, kind === 'crit' ? 105 : 62);
  }

  function shake(mag) {
    shakeMag = Math.max(shakeT > 0 ? shakeMag * 0.5 : 0, mag || 3);
    shakeT = 0.3;
  }

  function flash(color, sec) {
    flashColor = color || '#ffffff';
    flashDur = Math.max(0.03, sec || 0.2);
    flashT = flashDur;
  }

  return {
    init, frame, pick, hover, toLogical, floater, burst, shake, flash, resize,
    layout: { W, H, seats: SEATS, floor: FLOOR, pet: PET_POS, windows: { y: SY, h: SH, w: WIN_W, centers: CENTERS } },
  };
})();
