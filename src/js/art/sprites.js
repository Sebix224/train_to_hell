/* Grafika proceduralna: ludzie, przedmioty, zwierzęta, demon, ciało.
   Bez plików obrazów. Wszystko powstaje z prostokątów na małych canvasach,
   a potem jest skalowane metodą najbliższego sąsiada. */
TTH.Sprites = (function () {
  'use strict';

  /* ---------- narzędzia ---------- */

  function mk(w, h) {
    const c = document.createElement('canvas');
    c.width = w;
    c.height = h;
    c.style.imageRendering = 'pixelated';
    return c;
  }

  function rect(g, c, x, y, w, h) {
    g.fillStyle = c;
    g.fillRect(x | 0, y | 0, w | 0, h | 0);
  }

  const shadeCache = new Map();
  /* amt < 0 przyciemnia, amt > 0 rozjaśnia */
  function shade(hex, amt) {
    const key = hex + amt;
    let v = shadeCache.get(key);
    if (v) return v;
    const n = parseInt(hex.slice(1), 16);
    let r = n >> 16;
    let gr = (n >> 8) & 255;
    let b = n & 255;
    const t = amt < 0 ? 0 : 255;
    const p = Math.abs(amt);
    r = Math.round(r + (t - r) * p);
    gr = Math.round(gr + (t - gr) * p);
    b = Math.round(b + (t - b) * p);
    v = '#' + ((1 << 24) + (r << 16) + (gr << 8) + b).toString(16).slice(1);
    shadeCache.set(key, v);
    return v;
  }

  /* Wielokąt bez wygładzania: pts = [x0,y0,x1,y1,...] */
  function poly(g, c, pts) {
    g.fillStyle = c;
    let minY = 1e9;
    let maxY = -1e9;
    for (let i = 1; i < pts.length; i += 2) {
      if (pts[i] < minY) minY = pts[i];
      if (pts[i] > maxY) maxY = pts[i];
    }
    const n = pts.length;
    for (let y = Math.floor(minY); y <= Math.ceil(maxY); y++) {
      const yc = y + 0.5;
      const xs = [];
      for (let i = 0; i < n; i += 2) {
        const x0 = pts[i];
        const y0 = pts[i + 1];
        const x1 = pts[(i + 2) % n];
        const y1 = pts[(i + 3) % n];
        if ((y0 <= yc && y1 > yc) || (y1 <= yc && y0 > yc)) {
          xs.push(x0 + ((yc - y0) / (y1 - y0)) * (x1 - x0));
        }
      }
      xs.sort((a, b) => a - b);
      for (let k = 0; k + 1 < xs.length; k += 2) {
        const a = Math.round(xs[k]);
        const b = Math.round(xs[k + 1]);
        if (b > a) g.fillRect(a, y, b - a, 1);
      }
    }
  }

  function ell(g, c, cx, cy, rx, ry) {
    g.fillStyle = c;
    for (let y = -ry; y <= ry; y++) {
      const w = rx * Math.sqrt(Math.max(0, 1 - (y * y) / (ry * ry + 0.25)));
      const a = Math.round(cx - w);
      g.fillRect(a, Math.round(cy + y), Math.max(1, Math.round(cx + w) - a), 1);
    }
  }

  function grid(g, rows, map, ox, oy) {
    for (let y = 0; y < rows.length; y++) {
      const row = rows[y];
      for (let x = 0; x < row.length; x++) {
        const col = map[row[x]];
        if (col) {
          g.fillStyle = col;
          g.fillRect((ox || 0) + x, (oy || 0) + y, 1, 1);
        }
      }
    }
  }

  /* Skaluje mały obraz do size×size bez wygładzania, wyśrodkowany */
  function blit(base, size) {
    const out = mk(size, size);
    const g = out.getContext('2d');
    g.imageSmoothingEnabled = false;
    const k = Math.min(size / base.width, size / base.height);
    const w = Math.round(base.width * k);
    const h = Math.round(base.height * k);
    g.drawImage(base, (size - w) >> 1, (size - h) >> 1, w, h);
    return out;
  }

  function tinted(src, color) {
    const c = mk(src.width, src.height);
    const g = c.getContext('2d');
    g.drawImage(src, 0, 0);
    g.globalCompositeOperation = 'source-in';
    g.fillStyle = color;
    g.fillRect(0, 0, c.width, c.height);
    return c;
  }

  function flipped(src) {
    const c = mk(src.width, src.height);
    const g = c.getContext('2d');
    g.translate(src.width, 0);
    g.scale(-1, 1);
    g.drawImage(src, 0, 0);
    return c;
  }

  /* ---------- paleta osób ---------- */

  const SKIN = ['#f0c8a4', '#dba67c', '#b67c52', '#875737', '#583524'];
  const HAIR = ['#17120f', '#4a2d1a', '#8b5a2c', '#d0a84e', '#b5432a', '#8f9597', '#e6e2d8'];
  const TOP = ['#8a2f2c', '#2e4f86', '#3f7a52', '#c0923a', '#6d4a86', '#d3ccb8', '#38383f', '#c0663a'];
  const PANTS = ['#2b2f3a', '#4a3a2a', '#3b4a3a', '#6a6458', '#1c1c20', '#5a2f34'];
  const HATS = [
    { c: '#7a6742', d: '#54462b' }, /* kaszkiet */
    { c: '#131318', d: '#8e2320' }, /* cylinder */
    { c: '#a8324a', d: '#7a2035' }, /* beret */
    { c: '#d9cba8', d: '#8e2320' }, /* chustka */
  ];

  function hairColor(L) {
    if (L.age === 2 && L.hair < 5) return '#b4b7b3';
    return HAIR[L.hair] || HAIR[0];
  }

  function lookHash(L) {
    return (
      (L.skin | 0) +
      (L.hair | 0) * 5 +
      (L.hairStyle | 0) * 35 +
      (L.top | 0) * 210 +
      (L.topStyle | 0) * 1680 +
      (L.pants | 0) * 6720 +
      ((L.hat | 0) + 1) * 40320 +
      (L.glasses | 0) * 201600 +
      (L.beard | 0) * 403200 +
      (L.age | 0) * 806400 +
      (L.gender === 'f' ? 1 : 0) * 2419200
    );
  }

  /* ---------- osoba w scenie (26×56, stopy na dole) ---------- */

  const PW = 26;
  const PH = 56;

  function paintPerson(g, L, seated, frame) {
    const cx = 13;
    const B = PH;
    const f = L.gender === 'f';
    const young = L.age === 0;
    const old = L.age === 2;
    const skin = SKIN[L.skin] || SKIN[0];
    const skinD = shade(skin, -0.22);
    const skinL = shade(skin, 0.2);
    const top = TOP[L.top] || TOP[0];
    const topD = shade(top, -0.3);
    const topL = shade(top, 0.24);
    const pants = PANTS[L.pants] || PANTS[0];
    const pantsD = shade(pants, -0.28);
    const pantsL = shade(pants, 0.15);
    const skirt = f && (L.pants | 0) % 2 === 1;
    const shoe = '#17130f';

    let torsoBottom;
    if (seated) {
      rect(g, shoe, cx - 6, B - 3, 5, 3);
      rect(g, shoe, cx + 1, B - 3, 5, 3);
      rect(g, skirt ? skin : pants, cx - 5, B - 11, 4, 8);
      rect(g, skirt ? skin : pants, cx + 2, B - 11, 4, 8);
      rect(g, skirt ? skinD : pantsD, cx - 2, B - 11, 1, 8);
      rect(g, skirt ? skinD : pantsD, cx + 5, B - 11, 1, 8);
      rect(g, pantsL, cx - 6, B - 16, 13, skirt ? 8 : 5);
      rect(g, pantsD, cx - 6, skirt ? B - 9 : B - 12, 13, 1);
      torsoBottom = B - 16;
    } else {
      rect(g, shoe, cx - 6, B - 3, 5, 3);
      rect(g, shoe, cx + 1, B - 3, 5, 3);
      rect(g, skirt ? skin : pants, cx - 5, B - 22, 4, 19);
      rect(g, skirt ? skin : pants, cx + 2, B - 22, 4, 19);
      if (skirt) rect(g, pantsL, cx - 6, B - 22, 13, 12);
      else rect(g, pantsD, cx - 1, B - 18, 3, 15);
      torsoBottom = B - 22;
    }

    const tH = young ? 13 : 15;
    const torsoTop = torsoBottom - tH;
    const half = f ? 5 : 6;

    rect(g, top, cx - half, torsoTop, half * 2 + 1, tH);
    rect(g, top, cx - half - 1, torsoTop + 1, half * 2 + 3, 3);
    rect(g, topD, cx - half - 3, torsoTop + 1, 2, tH - 1);
    rect(g, topD, cx + half + 2, torsoTop + 1, 2, tH - 1);
    rect(g, skin, cx - half - 3, torsoBottom, 3, 2);
    rect(g, skin, cx + half + 1, torsoBottom, 3, 2);

    switch (L.topStyle | 0) {
      case 1: /* marynarka, koszula, krawat */
        rect(g, '#e6dfcc', cx - 2, torsoTop, 5, 8);
        rect(g, '#8e2320', cx, torsoTop + 1, 1, 8);
        rect(g, topD, cx - 3, torsoTop, 1, 9);
        rect(g, topD, cx + 3, torsoTop, 1, 9);
        break;
      case 2: /* pasy */
        for (let y = torsoTop + 1; y < torsoBottom; y += 3) {
          rect(g, topL, cx - half, y, half * 2 + 1, 1);
        }
        break;
      case 3: { /* płaszcz z guzikami, szalik */
        const scarf = TOP[((L.top | 0) + 3) % 8];
        rect(g, scarf, cx - half, torsoTop, half * 2 + 1, 3);
        rect(g, scarf, cx + 2, torsoTop + 3, 2, 6);
        rect(g, '#f0b04a', cx - 2, torsoTop + 5, 1, 1);
        rect(g, '#f0b04a', cx - 2, torsoTop + 9, 1, 1);
        rect(g, topD, cx, torsoTop + 3, 1, tH - 3);
        break;
      }
      default:
        rect(g, skinD, cx - 1, torsoTop, 3, 1);
        rect(g, topD, cx - half, torsoBottom - 1, half * 2 + 1, 1);
    }
    rect(g, topD, cx + half, torsoTop + 1, 1, tH - 1);

    /* szyja i głowa */
    const headBottom = torsoTop + (old ? 0 : -1);
    const ht = headBottom - 11;
    rect(g, skinD, cx - 2, headBottom - 1, 5, 3);
    rect(g, skin, cx - 5, ht, 11, 11);
    rect(g, skinD, cx + 5, ht + 1, 1, 9);
    g.clearRect(cx - 5, ht, 1, 1);
    g.clearRect(cx + 5, ht, 1, 1);
    g.clearRect(cx - 5, ht + 10, 1, 1);
    g.clearRect(cx + 5, ht + 10, 1, 1);

    const ey = ht + 5;
    const ink = '#1a1510';
    if (frame === 1) {
      rect(g, skinD, cx - 4, ey + 1, 3, 1);
      rect(g, skinD, cx + 2, ey + 1, 3, 1);
    } else {
      rect(g, '#f2ede0', cx - 4, ey, 1, 2);
      rect(g, '#f2ede0', cx + 2, ey, 1, 2);
      rect(g, ink, cx - 3, ey, 1, 2);
      rect(g, ink, cx + 3, ey, 1, 2);
    }
    rect(g, skinD, cx, ey + 2, 1, 2);
    rect(g, f ? '#a8433f' : shade(skin, -0.45), cx - 1, ey + 4, 3, 1);

    if (old) {
      rect(g, skinD, cx - 3, ht + 3, 7, 1);
      rect(g, skinD, cx - 4, ey + 3, 1, 2);
      rect(g, skinD, cx + 4, ey + 3, 1, 2);
      rect(g, skinD, cx - 4, ey - 1, 2, 1);
      rect(g, skinD, cx + 3, ey - 1, 2, 1);
    }
    if (young) {
      rect(g, '#e88f80', cx - 4, ey + 2, 1, 1);
      rect(g, '#e88f80', cx + 4, ey + 2, 1, 1);
    }

    const hc = hairColor(L);
    const hd = shade(hc, -0.3);

    if (L.beard) {
      rect(g, hc, cx - 5, ht + 7, 11, 4);
      rect(g, hc, cx - 4, ht + 11, 9, 2);
      rect(g, hc, cx - 2, ht + 13, 5, 1);
      rect(g, shade(skin, -0.45), cx - 1, ey + 4, 3, 1);
    }

    /* fryzura */
    let style = L.hairStyle | 0;
    if ((L.hat | 0) >= 0 && (style === 3 || style === 4)) style = 0;
    switch (style) {
      case 1: /* przedziałek */
        rect(g, hc, cx - 5, ht - 1, 11, 1);
        rect(g, hc, cx - 6, ht, 13, 2);
        rect(g, hc, cx - 6, ht + 2, 8, 2);
        rect(g, hc, cx - 6, ht + 4, 2, 2);
        rect(g, hc, cx + 5, ht + 2, 2, 3);
        rect(g, hd, cx + 2, ht - 1, 1, 3);
        break;
      case 2: /* długie */
        rect(g, hc, cx - 5, ht - 1, 11, 1);
        rect(g, hc, cx - 6, ht, 13, 3);
        rect(g, hc, cx - 7, ht + 1, 3, 15);
        rect(g, hc, cx + 5, ht + 1, 3, 15);
        rect(g, hd, cx - 7, ht + 12, 1, 4);
        rect(g, hd, cx + 7, ht + 12, 1, 4);
        break;
      case 3: /* kok */
        rect(g, hc, cx - 5, ht - 1, 11, 1);
        rect(g, hc, cx - 6, ht, 13, 3);
        rect(g, hc, cx - 6, ht + 3, 2, 2);
        rect(g, hc, cx + 5, ht + 3, 2, 2);
        rect(g, hc, cx - 2, ht - 5, 5, 4);
        rect(g, hd, cx - 2, ht - 2, 5, 1);
        break;
      case 4: /* irokez */
        rect(g, hd, cx - 5, ht, 11, 2);
        rect(g, hc, cx - 1, ht - 5, 3, 7);
        rect(g, hc, cx - 2, ht - 3, 5, 3);
        break;
      case 5: /* łysina */
        rect(g, hc, cx - 6, ht + 3, 2, 3);
        rect(g, hc, cx + 5, ht + 3, 2, 3);
        rect(g, skinL, cx - 2, ht + 1, 3, 1);
        break;
      default: /* krótkie */
        rect(g, hc, cx - 5, ht - 1, 11, 1);
        rect(g, hc, cx - 6, ht, 13, 3);
        rect(g, hc, cx - 6, ht + 3, 2, 2);
        rect(g, hc, cx + 5, ht + 3, 2, 2);
    }

    /* nakrycie głowy */
    const hat = L.hat | 0;
    if (hat >= 0 && HATS[hat]) {
      const c = HATS[hat].c;
      const d = HATS[hat].d;
      if (hat === 0) {
        rect(g, c, cx - 6, ht - 3, 13, 5);
        rect(g, d, cx - 6, ht + 1, 13, 1);
        rect(g, d, cx - 9, ht + 1, 6, 2);
      } else if (hat === 1) {
        rect(g, c, cx - 5, ht - 7, 11, 9);
        rect(g, d, cx - 5, ht - 1, 11, 2);
        rect(g, c, cx - 8, ht + 1, 17, 2);
        rect(g, '#34343c', cx - 4, ht - 7, 1, 5);
      } else if (hat === 2) {
        rect(g, c, cx - 7, ht - 3, 14, 4);
        rect(g, c, cx - 5, ht - 4, 9, 1);
        rect(g, d, cx - 7, ht + 1, 14, 1);
        rect(g, d, cx - 2, ht - 6, 1, 2);
      } else {
        rect(g, c, cx - 6, ht - 2, 13, 5);
        rect(g, c, cx - 7, ht + 3, 2, 9);
        rect(g, c, cx + 6, ht + 3, 2, 9);
        rect(g, c, cx - 5, ht + 11, 11, 2);
        for (let x = cx - 5; x <= cx + 5; x += 3) rect(g, d, x, ht - 1, 1, 1);
      }
    }

    if (L.glasses) {
      const gc = (L.skin | 0) >= 3 ? '#e8e4da' : '#17130f';
      for (const lx of [cx - 5, cx + 1]) {
        rect(g, gc, lx, ey - 1, 4, 1);
        rect(g, gc, lx, ey + 2, 4, 1);
        rect(g, gc, lx, ey - 1, 1, 4);
        rect(g, gc, lx + 3, ey - 1, 1, 4);
      }
      rect(g, gc, cx - 1, ey, 2, 1);
    }
    return { cx: cx, ey: ey };
  }

  const personCache = new Map();

  function personCanvas(L, seated, frame, sil) {
    const key = lookHash(L) * 8 + (seated ? 4 : 0) + (frame ? 2 : 0) + (sil ? 1 : 0);
    let c = personCache.get(key);
    if (c) return c;
    if (personCache.size > 900) personCache.clear();

    c = mk(PW, PH);
    const g = c.getContext('2d');
    const info = paintPerson(g, L, seated, frame ? 1 : 0);
    if (sil) {
      const rim = tinted(c, '#31464a');
      const black = tinted(c, '#020304');
      g.clearRect(0, 0, PW, PH);
      g.drawImage(rim, -1, 0);
      g.drawImage(black, 0, 0);
      rect(g, '#e6efe9', info.cx - 3, info.ey, 1, 1);
      rect(g, '#e6efe9', info.cx + 3, info.ey, 1, 1);
    }
    personCache.set(key, c);
    return c;
  }

  const NOOPT = {};

  function person(ctx, x, y, look, opts) {
    const o = opts || NOOPT;
    const spr = personCanvas(look, !!o.seated, o.frame | 0, !!o.silhouette);
    const px = Math.round(x - PW / 2);
    const py = Math.round(y - PH);
    if (o.alpha != null && o.alpha < 1) {
      const a = ctx.globalAlpha;
      ctx.globalAlpha = a * o.alpha;
      ctx.drawImage(spr, px, py);
      ctx.globalAlpha = a;
    } else {
      ctx.drawImage(spr, px, py);
    }
  }

  /* ---------- portret (40×40) ---------- */

  function paintBust(g, L) {
    const cx = 20;
    const f = L.gender === 'f';
    const old = L.age === 2;
    const young = L.age === 0;
    const skin = SKIN[L.skin] || SKIN[0];
    const skinD = shade(skin, -0.2);
    const skinL = shade(skin, 0.2);
    const top = TOP[L.top] || TOP[0];
    const topD = shade(top, -0.3);
    const topL = shade(top, 0.24);
    const hc = hairColor(L);
    const hd = shade(hc, -0.3);
    const ink = '#1a1510';

    rect(g, '#27352f', 0, 0, 40, 40);
    ell(g, '#3a4c43', 20, 19, 18, 18);

    /* tułów */
    const sh = f ? 12 : 15;
    rect(g, top, cx - sh, 34, sh * 2, 6);
    rect(g, top, cx - sh + 2, 32, sh * 2 - 4, 2);
    rect(g, topD, cx + sh - 3, 32, 3, 8);

    const headTop = old ? 11 : young ? 9 : 10;
    const ht = headTop;
    rect(g, skinD, cx - 4, ht + 17, 8, 7);

    switch (L.topStyle | 0) {
      case 1:
        poly(g, '#e6dfcc', [cx - 5, 31, cx + 5, 31, cx + 1, 40, cx - 1, 40]);
        rect(g, '#8e2320', cx - 1, 33, 2, 7);
        poly(g, topD, [cx - 9, 31, cx - 5, 31, cx - 1, 40, cx - 6, 40]);
        poly(g, topD, [cx + 9, 31, cx + 5, 31, cx + 1, 40, cx + 6, 40]);
        break;
      case 2:
        for (let y = 33; y < 40; y += 3) rect(g, topL, cx - sh, y, sh * 2, 1);
        break;
      case 3: {
        const scarf = TOP[((L.top | 0) + 3) % 8];
        rect(g, scarf, cx - 9, 30, 18, 5);
        rect(g, shade(scarf, -0.25), cx - 9, 34, 18, 1);
        rect(g, scarf, cx + 3, 35, 4, 5);
        rect(g, '#f0b04a', cx - 4, 37, 2, 2);
        break;
      }
      default:
        rect(g, skinD, cx - 3, 31, 6, 2);
        rect(g, topD, cx - 6, 32, 12, 1);
    }

    /* głowa */
    rect(g, skin, cx - 9, ht, 18, 19);
    rect(g, skinD, cx + 7, ht + 1, 2, 17);
    rect(g, '#3a4c43', cx - 9, ht + 18, 2, 1);
    rect(g, '#3a4c43', cx + 7, ht + 18, 2, 1);
    rect(g, skin, cx - 7, ht + 19, 14, 2);
    rect(g, skinD, cx + 5, ht + 19, 2, 2);

    const ey = ht + 8;
    rect(g, '#f2ede0', cx - 7, ey, 4, 3);
    rect(g, '#f2ede0', cx + 3, ey, 4, 3);
    rect(g, ink, cx - 5, ey, 2, 3);
    rect(g, ink, cx + 5, ey, 2, 3);
    if (young) {
      rect(g, '#f2ede0', cx - 5, ey, 1, 1);
      rect(g, '#f2ede0', cx + 5, ey, 1, 1);
    }

    const brow = old ? '#b4b7b3' : hd;
    rect(g, brow, cx - 8, ey - 3, 6, f ? 1 : 2);
    rect(g, brow, cx + 2, ey - 3, 6, f ? 1 : 2);

    rect(g, skinD, cx - 1, ey + 3, 2, 4);
    rect(g, shade(skin, -0.34), cx - 2, ey + 6, 4, 1);

    const lip = f ? '#a8433f' : shade(skin, -0.48);
    rect(g, lip, cx - 3, ey + 9, 7, f ? 2 : 1);

    if (old) {
      rect(g, skinD, cx - 6, ht + 3, 12, 1);
      rect(g, skinD, cx - 5, ht + 5, 10, 1);
      rect(g, skinD, cx - 7, ey + 5, 1, 5);
      rect(g, skinD, cx + 6, ey + 5, 1, 5);
      rect(g, skinD, cx - 8, ey + 3, 3, 1);
      rect(g, skinD, cx + 4, ey + 3, 3, 1);
    }
    if (young) {
      rect(g, '#e88f80', cx - 8, ey + 4, 3, 2);
      rect(g, '#e88f80', cx + 5, ey + 4, 3, 2);
      if ((L.skin | 0) < 2) {
        rect(g, '#b5764e', cx - 6, ey + 4, 1, 1);
        rect(g, '#b5764e', cx + 6, ey + 5, 1, 1);
      }
    }

    if (L.beard) {
      rect(g, hc, cx - 9, ht + 12, 18, 8);
      rect(g, hc, cx - 7, ht + 20, 14, 3);
      rect(g, hc, cx - 4, ht + 23, 8, 2);
      rect(g, hd, cx - 9, ht + 12, 1, 7);
      rect(g, lip, cx - 3, ey + 9, 7, 1);
      rect(g, skin, cx - 4, ey + 7, 9, 1);
    }

    /* fryzura */
    let style = L.hairStyle | 0;
    if ((L.hat | 0) >= 0 && (style === 3 || style === 4)) style = 0;
    switch (style) {
      case 1:
        rect(g, hc, cx - 10, ht - 2, 20, 5);
        rect(g, hc, cx - 10, ht + 3, 14, 3);
        rect(g, hc, cx - 10, ht + 6, 3, 4);
        rect(g, hc, cx + 7, ht + 3, 3, 7);
        rect(g, hd, cx + 4, ht - 2, 1, 6);
        break;
      case 2:
        rect(g, hc, cx - 11, ht - 2, 22, 6);
        rect(g, hc, cx - 12, ht + 2, 5, 24);
        rect(g, hc, cx + 7, ht + 2, 5, 24);
        rect(g, hd, cx - 12, ht + 18, 2, 8);
        rect(g, hd, cx + 10, ht + 18, 2, 8);
        break;
      case 3:
        rect(g, hc, cx - 10, ht - 2, 20, 6);
        rect(g, hc, cx - 10, ht + 4, 2, 6);
        rect(g, hc, cx + 8, ht + 4, 2, 6);
        ell(g, hc, cx, Math.max(4, ht - 5), 5, 4);
        rect(g, hd, cx - 4, ht - 2, 8, 1);
        break;
      case 4:
        rect(g, hd, cx - 9, ht, 18, 3);
        rect(g, hc, cx - 2, Math.max(1, ht - 9), 5, 13);
        rect(g, shade(hc, 0.2), cx - 1, Math.max(1, ht - 9), 1, 11);
        break;
      case 5:
        rect(g, hc, cx - 10, ht + 6, 3, 6);
        rect(g, hc, cx + 7, ht + 6, 3, 6);
        rect(g, skinL, cx - 4, ht + 2, 6, 2);
        break;
      default:
        rect(g, hc, cx - 10, ht - 2, 20, 6);
        rect(g, hc, cx - 10, ht + 4, 3, 5);
        rect(g, hc, cx + 7, ht + 4, 3, 5);
    }

    const hat = L.hat | 0;
    if (hat >= 0 && HATS[hat]) {
      const c = HATS[hat].c;
      const d = HATS[hat].d;
      if (hat === 0) {
        rect(g, c, cx - 11, ht - 4, 22, 8);
        rect(g, shade(c, 0.14), cx - 9, ht - 4, 16, 2);
        rect(g, d, cx - 11, ht + 3, 22, 1);
        rect(g, d, cx - 15, ht + 3, 13, 3);
      } else if (hat === 1) {
        const y0 = Math.max(0, ht - 10);
        rect(g, c, cx - 8, y0, 16, ht + 2 - y0);
        rect(g, d, cx - 8, ht - 1, 16, 3);
        rect(g, c, cx - 13, ht + 2, 26, 2);
        rect(g, '#34343c', cx - 6, y0, 2, ht - y0 - 2);
      } else if (hat === 2) {
        ell(g, c, cx - 2, ht - 1, 13, 5);
        rect(g, d, cx - 12, ht + 3, 22, 2);
        rect(g, d, cx - 3, Math.max(0, ht - 8), 2, 3);
        rect(g, shade(c, 0.2), cx - 9, ht - 3, 8, 1);
      } else {
        rect(g, c, cx - 11, ht - 3, 22, 8);
        rect(g, c, cx - 11, ht + 5, 3, 17);
        rect(g, c, cx + 8, ht + 5, 3, 17);
        rect(g, c, cx - 9, ht + 21, 18, 3);
        for (let x = cx - 9; x <= cx + 9; x += 4) rect(g, d, x, ht - 1, 2, 2);
        rect(g, d, cx - 2, ht + 24, 5, 3);
      }
    }

    if (L.glasses) {
      const gc = (L.skin | 0) >= 3 ? '#e8e4da' : '#17130f';
      for (const lx of [cx - 9, cx + 2]) {
        rect(g, gc, lx, ey - 2, 7, 1);
        rect(g, gc, lx, ey + 4, 7, 1);
        rect(g, gc, lx, ey - 2, 1, 7);
        rect(g, gc, lx + 6, ey - 2, 1, 7);
      }
      rect(g, gc, cx - 2, ey, 4, 1);
    }

    /* krawędź odbitki */
    rect(g, '#141c19', 0, 0, 40, 1);
    rect(g, '#141c19', 0, 39, 40, 1);
    rect(g, '#141c19', 0, 0, 1, 40);
    rect(g, '#141c19', 39, 0, 1, 40);
  }

  function fadeCanvas(c) {
    const g = c.getContext('2d');
    const img = g.getImageData(0, 0, c.width, c.height);
    const d = img.data;
    for (let i = 0; i < d.length; i += 4) {
      const l = d[i] * 0.3 + d[i + 1] * 0.59 + d[i + 2] * 0.11;
      d[i] = Math.min(255, l * 0.72 + 86);
      d[i + 1] = Math.min(255, l * 0.66 + 72);
      d[i + 2] = Math.min(255, l * 0.5 + 50);
    }
    g.putImageData(img, 0, 0);
    /* rysy na zdjęciu */
    rect(g, 'rgba(240,230,200,.5)', 7, 0, 1, 40);
    rect(g, 'rgba(240,230,200,.35)', 0, 28, 40, 1);
  }

  const bustCache = new Map();

  function portrait(look, opts) {
    const o = opts || NOOPT;
    const size = o.size || 80;
    const key = lookHash(look) * 2 + (o.faded ? 1 : 0);
    let base = bustCache.get(key);
    if (!base) {
      if (bustCache.size > 500) bustCache.clear();
      base = mk(40, 40);
      paintBust(base.getContext('2d'), look);
      if (o.faded) fadeCanvas(base);
      bustCache.set(key, base);
    }
    return blit(base, size);
  }

  /* ---------- przedmioty (16×16) ---------- */

  const ICON_PAL = {
    k: '#231d15', w: '#efe6cf', p: '#d8c8a4', q: '#a8926a', g: '#b4bcbf', G: '#6e7a7f', H: '#3a4347',
    y: '#f4c261', Y: '#c48a2a', o: '#7a4a14', r: '#c9493f', R: '#8e2320', D: '#5a1418', f: '#efb3ab',
    F: '#cc6f69', s: '#8cc7b5', S: '#4a8574', b: '#4a70a0', B: '#2c4a6e', v: '#9a78c0', V: '#5a4080',
    n: '#2f5a3e', N: '#6fa070', W: '#ffffff', E: '#a8ecff', e: '#4aa6c8',
  };

  const ICONS = {
    kartki: [
      '................', '...qqqqqqqqqq...', '...qwwwwwwwwq.k.', '..kkkkkkkkkkqqk.', '..kppppppppkqqk.', '..kpkkkkpppkqqk.',
      '..kppppppppkqqk.', '..kpkkkkkkpkqqk.', '..kppppppppkqqk.', '..kpkkkppppkqqk.', '..kppppppppkqk..', '..kpkkkkkppkk...',
      '..kppppppppk....', '..kkkkkkkkkk....', '................', '................',
    ],
    gwozdzie: [
      '................', '.ggggg..........', '.HGGGH....ggggg.', '...gG.....HGGGH.', '...gG......gG...', '...gG......gG...',
      '...gG..ggg.gG...', '...gG..GGG.gG...', '...gG...gG.gG...', '...gG...gG.gG...', '...gG...gG.gG...', '...gH...gG.gH...',
      '....k...gH..k...', '.........k......', '................', '................',
    ],
    sprezyny: [
      '................', '...ggggggggg....', '...HHG....gGH...', '....GGgggggGG...', '...gggggggHH....', '...HHG....gGH...',
      '....GGgggggGG...', '...gggggggHH....', '...HHG....gGH...', '....GGgggggGG...', '...gggggggHH....', '...HHG....gGH...',
      '....GGggggggg...', '................', '................', '................',
    ],
    plyty: [
      '................', '.HHHHHHHHHHHHHH.', '.HggggggggggggH.', '.HgkggggggggkgH.', '.HggggggggggggH.', '.HgGGGGGGGGGGgH.',
      '.HggggggggggggH.', '.HgGGGGGGGGGGgH.', '.HggggggggggggH.', '.HgGGGGGGGGGGgH.', '.HggggggggggggH.', '.HgkggggggggkgH.',
      '.HggggggggggggH.', '.HHHHHHHHHHHHHH.', '................', '................',
    ],
    kable: [
      '................', '.....RRRRRR.....', '...RRrrrrrrRR...', '..RrRR....RRrR..', '..Rr..bbbb..rR..', '..RrRbBBBBbRrR..',
      '...RRrbbbbrRR...', '.....RRRRrrRR...', '..........RrR...', '...........RrR..', '............Rr..', '...........yyyy.',
      '...........Y.Y..', '...........Y.Y..', '................', '................',
    ],
    ubrania: [
      '................', '....bb....bb....', '..bbbBbBBbBbbb..', '.bbbbbBBBBbbbbb.', '.bbbbbbbbbbbbbb.', '.BBbbbbbbbbbbBB.',
      '...bbbbbbbbbb...', '...bbbBbbBbbb...', '...bbbbbbbbbb...', '...bbbBbbBbbb...', '...bbbbbbbbbb...', '...bbbBbbBbbb...',
      '...bbbbbbbbbb...', '...BBBBBBBBBB...', '................', '................',
    ],
    pieniadze: [
      '................', '................', '.NNNNNNNNNNNNNN.', '.NnnnnnnnnnnnnN.', '.NnNNNNnnNNNNnN.', '.NnNNnnyynnNNnN.',
      '.NnNnnyYYynnNnN.', '.NnNnnyYYynnNnN.', '.NnNNnnyynnNNnN.', '.NnNNNNnnNNNNnN.', '.NnnnnnnnnnnnnN.', '.NNNNNNNNNNNNNN.',
      '................', '................', '................', '................',
    ],
    zloto: [
      '................', '................', '................', '.....yyyyyy.....', '....yWyyyyyY....', '...yyyyyyyyYY...',
      '..YYYYYYYYYYoo..', '..YyyyyyyyyYoo..', '..YyyyyyyyyYoo..', '..YYYYYYYYYYoo..', '...ooooooooooo..', '................',
      '................', '................', '................', '................',
    ],
    film: [
      '................', '.kkkkkkkkkkkkkk.', '.kWkWkWkWkWkWkk.', '.kkkkkkkkkkkkkk.', '.kHHHkHHHHkHHHk.', '.kHsHkHeeHkHsHk.',
      '.kHHHkHeeHkHHHk.', '.kHsHkHHHHkHsHk.', '.kHHHkHHHHkHHHk.', '.kkkkkkkkkkkkkk.', '.kWkWkWkWkWkWkk.', '.kkkkkkkkkkkkkk.',
      '................', '................', '................', '................',
    ],
    mieso: [
      '................', '....RRRRRRR.....', '..RRrrrrfrrRR...', '.RrrffrrrrrrrR..', '.RrrfrrrrWWrrR..', '.RrrrrrrWqqWrR..',
      '.RrrrfrrrWWrrR..', '.RrrffrrrrrrrR..', '..RrrrrrrrrrR...', '...RRrrrrrRR....', '.....RRRRRR.....', '................',
      '................', '................', '................', '................',
    ],
    osobliwosci: [
      '.......Vv.......', '......VvvV......', '.....VvvvvV.....', '....VvvWWvvV....', '...VvWWkkWWvV...', '..VvWWkEEkWWvV..',
      '..VvWWkEEkWWvV..', '...VvWWkkWWvV...', '....VvvWWvvV....', '.....VvvvvV.....', '......VvvV......', '.......Vv.......',
      '...v........v...', '................', '.....v...v......', '................',
    ],
    proteza: [
      '................', '..........HHHH..', '.........HggggH.', '........HgkkkgH.', '.......HgkggkgH.', '......HgggkkgH..',
      '.....HgggHHHH...', '....YYYgHH......', '...YyyYH........', '..HgYYH.........', '.HgggH..........', '.HgkgH..........',
      '..HgH...........', '.g.g.g..........', '.g.g.g..........', '................',
    ],
    organ: [
      '................', '....HHHHHHHH....', '....GGGGGGGG....', '...S........S...', '..SssssssssssS..', '..SsssFFFFsssS..',
      '..SssFffffFFsS..', '..SssFfffffFsS..', '..SsssFffffFsS..', '..SssssFfffFsS..', '..SsssssFFFssS..', '..SsssssFsssS...',
      '...SSSSSSSSSS...', '................', '................', '................',
    ],
    czesci: [
      '................', '......gGgG......', '...g..gggg..g...', '..gggggggggggg..', '...gggGGGGggg...', '...ggGkkkkGgg...',
      '.gggGk....kGggg.', '.gggGk....kGggg.', '.gggGk....kGggg.', '...ggGkkkkGgg...', '...gggGGGGggg...', '..gggggggggggg..',
      '...g..gggg..g...', '......gGgG......', '................', '................',
    ],
    drugi_bilet: [
      '................', '................', '.pppppppppppppp.', '.pqqqqqqqqqqqqp.', '.pqRRRRqkkkkkqp.', '.pqRyyRqqqqqqqp.',
      '.pqRyyRqkkkkqq..', '.pqRRRRqqqqqq...', '.pqqqqqqkkkqq...', '.pqkkkkqqqqqqqp.', '.pqqqqqqkkkkkqp.', '.pqqqqqqqqqqqqp.',
      '.pppppppppppppp.', '................', '................', '................',
    ],
    echa: [
      '................', '.....eeeeee.....', '...ee......ee...', '..e...EEEE...e..', '.e..EE....EE..e.', '.e.E...WW...E.e.',
      'e..E..WWWW..E..e', 'e..E..WWWW..E..e', '.e.E...WW...E.e.', '.e..EE....EE..e.', '..e...EEEE...e..', '...ee......ee...',
      '.....eeeeee.....', '................', '................', '................',
    ],
    nieznane: [
      '................', '.....kkkkkk.....', '....kyyyyyyk....', '...kyykkkkyyk...', '...kykk..kkyk...', '.........kyyk...',
      '........kyyk....', '.......kyyk.....', '.......kyk......', '.......kyk......', '.......kkk......', '................',
      '.......kyk......', '.......kkk......', '................', '................',
    ],
  };

  const iconCache = new Map();

  function iconBase(id) {
    let c = iconCache.get(id);
    if (c) return c;
    c = mk(16, 16);
    grid(c.getContext('2d'), ICONS[id] || ICONS.nieznane, ICON_PAL);
    iconCache.set(id, c);
    return c;
  }

  function item(id, size) {
    return blit(iconBase(id), size || 32);
  }

  /* ---------- pupile (26×20) ---------- */

  const CAT_PAL = { C: '#7d818c', D: '#5a5e69', W: '#dcd9d0', y: '#f0b04a', Y: '#1a1510', p: '#d98a8a', k: '#191a20' };
  const DOG_PAL = { B: '#a4733f', D: '#6e4823', L: '#d2aa74', k: '#1c140c', Y: '#1a1510', t: '#d9606a', n: '#15110c' };
  const RAB_PAL = { W: '#ddd7ca', D: '#aaa397', p: '#d98a9a', k: '#221d1a', Y: '#b3302a' };

  const CAT0 = [
    '.....k.....k..............', '....kCk...kCk.............', '....kCCkkkCCk.............', '....kCCCCCCCk.............',
    '...kCCCCCCCCCk............', '...kCyYCCCyYCk............', '...kCCCCpCCCCk............', '...kCCCkkkCCCk............',
    '....kCCCCCCCk.............', '.....kkCCCkk..............', '.....kCCCCCkkkk...........', '....kCCCCCCCCCCkk.........',
    '....kCWCCCCCCCCCCk........', '....kCWCCCCDDCCCCCk.......', '....kCWCCCCDDCCCCCk...kk..', '....kCWCCCCDCCCCCCk..kCCk.',
    '....kCCCCCCDCCCCCCk.kCCk..', '....kCkkCCkDCCkkCCkkCCk...', '....kWk.kWk.kWk.kCCCCk....', '.....k...k...k...kkkk.....',
  ];
  const CAT1 = CAT0.slice();
  CAT1[12] = '....kCWCCCCCCCCCCk....kk..';
  CAT1[13] = '....kCWCCCCDDCCCCCk..kCCk.';
  CAT1[14] = '....kCWCCCCDDCCCCCk..kCk..';
  CAT1[15] = '....kCWCCCCDCCCCCCk.kCCk..';
  CAT1[16] = '....kCCCCCCDCCCCCCkkkCk...';
  CAT1[17] = '....kCkkCCkDCCkkCCCCCk....';
  CAT1[18] = '....kWk.kWk.kWk.kkkkk.....';
  CAT1[5] = '...kCkkCCCkkCk............';

  const DOG0 = [
    '..........................', '.....kkkkkkkk.............', '....kBBBBBBBBk............', '...kBBBBBBBBBBk...........',
    '..kDDBBBBBBBBDDk..........', '..kDDBYBBBBYBDDk..........', '..kDDBBBBBBBBDDk..........', '..kDDBLLLLLLBDDk..........',
    '...kkLLLnnLLLkk...........', '.....kLLttLLk.............', '.....kkLttLkk.............', '....kBBkkkkBBkkkk.........',
    '...kBBBBBBBBBBBBBkk.......', '...kBLLBBBBBDBBBBBBk......', '...kBLLBBBBBDBBBBBBk...kk.', '...kBLLBBBBBDBBBBBBk..kBk.',
    '...kBBBBBBBBDBBBBBBk.kBk..', '...kBkkBBkBBDBkkBBBkkBk...', '...kBk.kBk.kBk.kBBBBBk....', '...kkk.kkk.kkk..kkkkk.....',
  ];
  const DOG1 = DOG0.slice();
  DOG1[9] = '.....kLLLLLLk.............';
  DOG1[10] = '.....kkLLLLkk.............';
  DOG1[13] = '...kBLLBBBBBDBBBBBBk..kk..';
  DOG1[14] = '...kBLLBBBBBDBBBBBBk.kBBk.';
  DOG1[15] = '...kBLLBBBBBDBBBBBBkkBBk..';
  DOG1[16] = '...kBBBBBBBBDBBBBBBkBBk...';
  DOG1[17] = '...kBkkBBkBBDBkkBBBBk.....';
  DOG1[18] = '...kBk.kBk.kBk.kkkkk......';

  const RAB0 = [
    '.....kk....kk.............', '....kWWk..kWWk............', '....kWpk..kWpk............', '....kWpk..kWpk............',
    '....kWpk..kWpk............', '....kWpk..kWpk............', '....kWWkkkkWWk............', '...kWWWWWWWWWWk...........',
    '..kWWWWWWWWWWWWk..........', '..kWYWWWWWWYWWWk..........', '..kWWWWWppWWWWWk..........', '..kWWWWDkkDWWWWk..........',
    '...kWWWWWWWWWWk...........', '....kkWWWWWWkkkkk.........', '...kWWWWWWWWWWWWWkk.......', '...kWWWWWWWWDWWWWWWk.kkk..',
    '...kWWWWWWWWDWWWWWWkkWWWk.', '...kWWWWWWWWDWWWWWWkWWWWk.', '...kWkkWWkWWDWkkWWWkkWWk..', '...kkk.kkk.kkk.kkkkk.kk...',
  ];
  const RAB1 = RAB0.slice();
  RAB1[0] = '...........kk.............';
  RAB1[1] = '.kkkk.....kWWk............';
  RAB1[2] = 'kWppWkk...kWpk............';
  RAB1[3] = '.kkWpWWk..kWpk............';
  RAB1[4] = '....kkWk..kWpk............';
  RAB1[5] = '....kWWk..kWpk............';

  const PETS = { cat: { pal: CAT_PAL, f: [CAT0, CAT1] }, dog: { pal: DOG_PAL, f: [DOG0, DOG1] }, rabbit: { pal: RAB_PAL, f: [RAB0, RAB1] } };
  const petCache = new Map();

  function petCanvas(kind, frame, flip) {
    const k = PETS[kind] ? kind : 'cat';
    const f = (frame | 0) % 2;
    const key = k + f + (flip ? 'x' : '');
    let c = petCache.get(key);
    if (c) return c;
    if (flip) {
      c = flipped(petCanvas(k, f, false));
    } else {
      c = mk(26, 20);
      grid(c.getContext('2d'), PETS[k].f[f], PETS[k].pal);
    }
    petCache.set(key, c);
    return c;
  }

  function pet(kind, size, frame) {
    return blit(petCanvas(kind, frame, false), size || 64);
  }

  /* ---------- zwierzęta w wagonie ---------- */

  const VERMIN_PAL = {
    k: '#0e0c0a', G: '#6b5f50', D: '#3f3730', p: '#d98a8a', y: '#f0b04a', V: '#4a3a5a', r: '#d83a2a', R: '#a33a24', o: '#d0713a',
    B: '#2b3244', S: '#46506a', A: '#e0a23a', W: '#e6dfcc', b: '#4a3628', d: '#2c2018', g: '#6e5840',
  };

  const VERMIN = {
    szczur: [
      [
        '............kk....', '......kkkkkkGGk...', '....kkGGGGGGGGGk..', 'kk.kGGGGGGGGGGyGk.',
        '.kkGGGGGGGGGGGGGpk', '..kGGGDGGGGDGGGkk.', '..kkDkkkkkkkDkk...', '...k.k.....k.k....',
      ],
      [
        '............kk....', '......kkkkkkGGk...', '....kkGGGGGGGGGk..', '.k.kGGGGGGGGGGyGk.',
        'kkkGGGGGGGGGGGGGpk', '..kGGGDGGGGDGGGkk.', '..kkDkkkkkkkDkk...', '....k.k...k.k.....',
      ],
    ],
    gacek: [
      [
        'kk............kk', 'kDkk...kk...kkDk', 'kDDDkkkVVkkkDDDk', '.kDDDDVVVVDDDDk.',
        '..kkkDVrrVDkkk..', '.....kVVVVk.....', '......kkkk......', '................',
      ],
      [
        '................', '......kkkk......', '......kVVk......', '...kkkVVVVkkk...',
        '.kkDDDVrrVDDDkk.', 'kDDDDkVVVVkDDDDk', 'kDkk..kkkk..kkDk', 'kk............kk',
      ],
    ],
    wij: [
      [
        '.kk.kk.kk.kk.kk.kk.kk.', 'kRRkooRkRRkooRkRRkoork', 'kRRkooRkRRkooRkRRkoork', '.k..k..k..k..k..k..kk.', 'k..k..k..k..k..k..k...',
      ],
      [
        '.kk.kk.kk.kk.kk.kk.kk.', 'kooRkRRkooRkRRkooRkrrk', 'kooRkRRkooRkRRkooRkrrk', '.k..k..k..k..k..k..kk.', '..k..k..k..k..k..k..k.',
      ],
    ],
    kruk: [
      [
        '........kkkk......', '.......kBBBBk.....', '......kBBWBBkAA...', '......kBBBBBkAAA..',
        '.....kBBSBBkk.....', '....kBBSSBBk......', '..kkBBSSBBBk......', 'kkBBBBBBBBk.......',
        '..kkkBBBBk........', '.....kkkk.........', '......k.k.........', '......k.k.........', '.....kk.kk........',
      ],
      [
        '..................', '........kkkk......', '.......kBBBBk.....', '......kBBWBBkAA...',
        '......kBBBBBkAAA..', '.....kBBSBBkk.....', '...kkBBSSBBk......', 'kkkBBBSSBBBk......',
        '..kkBBBBBBk.......', '.....kkkk.........', '.......k.k........', '.......k.k........', '......kk.kk.......',
      ],
    ],
    dzik: [
      [
        '.........ggg.gg.ggg.gg............', '.......gdddddddddddddddgg.........', '.....gddbbbbbbbbbbbbbbbddg..dd....',
        '....ddbbbbbbbbbbbbbbbbbbbdddbbd...', '...dbbbbbbbbbbbbbbbbbbbbbbbbbbbd..', '..dbbbbbbbbbbbbbbbbbbbbbbbbrbbbd..',
        '.dbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbd.', '.dbbbbbbbbbbbbbbbbbbbbbbbbbbbgggd.', 'ddbbbbbbbbbbbbbbbbbbbbbbbbbbgggkgd',
        'd.dbbbbbbbbbbbbbbbbbbbbbbbbWbggggd', '..ddbbbbbbbbbbbbbbbbbbbbbbdWWdddd.', '..dddbbbbbbbbbbbbbbbbbbdd.d.WW....',
        '...ddddbbbbbbbbbbbbbdddddd........', '...dddkkddddddddddkkkddd..........', '...kbbk.kbbk...kbbk.kbbk..........',
        '...kbk...kbk...kbk...kbk..........', '...kk....kk....kk....kk...........',
      ],
      [
        '.........ggg.gg.ggg.gg............', '.......gdddddddddddddddgg.........', '.....gddbbbbbbbbbbbbbbbddg..dd....',
        '....ddbbbbbbbbbbbbbbbbbbbdddbbd...', '...dbbbbbbbbbbbbbbbbbbbbbbbbbbbd..', '..dbbbbbbbbbbbbbbbbbbbbbbbbrbbbd..',
        '.dbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbd.', '.dbbbbbbbbbbbbbbbbbbbbbbbbbbbgggd.', 'ddbbbbbbbbbbbbbbbbbbbbbbbbbbgggkgd',
        'd.dbbbbbbbbbbbbbbbbbbbbbbbbWbggggd', '..ddbbbbbbbbbbbbbbbbbbbbbbdWWdddd.', '..dddbbbbbbbbbbbbbbbbbbdd.d.WW....',
        '...ddddbbbbbbbbbbbbbdddddd........', '...dddkkddddddddddkkkddd..........', '.....kbbk.kbbk.kbbk.kbbk..........',
        '.....kbk...kbk.kbk...kbk..........', '.....kk....kk...kk....kk..........',
      ],
    ],
  };

  const verminCache = new Map();

  function verminCanvas(kind, frame, flip, white) {
    const k = VERMIN[kind] ? kind : 'szczur';
    const f = (frame | 0) % 2;
    const key = k + f + (flip ? 'x' : '') + (white ? 'w' : '');
    let c = verminCache.get(key);
    if (c) return c;
    if (white) {
      c = tinted(verminCanvas(k, f, flip, false), '#fff4dc');
    } else if (flip) {
      c = flipped(verminCanvas(k, f, false, false));
    } else {
      const rows = VERMIN[k][f];
      c = mk(rows[0].length, rows.length);
      grid(c.getContext('2d'), rows, VERMIN_PAL);
    }
    verminCache.set(key, c);
    return c;
  }

  /* ---------- demon: konduktor losu z rogami z szyn i kośćmi zamiast oczu ---------- */

  const PIPS = {
    1: [[1, 1]],
    2: [[0, 0], [2, 2]],
    3: [[0, 0], [1, 1], [2, 2]],
    4: [[0, 0], [2, 0], [0, 2], [2, 2]],
    5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]],
    6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
  };

  const DEMON = {
    coat: '#4a1115', coatD: '#2c090c', coatL: '#6e1c20', brass: '#c49433', bone: '#d9ccb0', boneD: '#a4957a', crack: '#5a4c3a',
    iron: '#16141a', ironL: '#747882', cap: '#3b0d11', ink: '#0b0d0c',
  };

  const EYES = {
    calm: { l: 5, r: 2, c: '#f0b04a' },
    grin: { l: 6, r: 6, c: '#fff0c0' },
    angry: { l: 1, r: 1, c: '#ff4030' },
  };

  function paintDie(g, x, y, s, n, face, pip) {
    rect(g, face, x, y, s, s);
    rect(g, shade(face, 0.16), x, y, s, 1);
    const unit = Math.max(1, Math.floor((s - 2) / 5));
    const inner = s - unit * 3;
    const step = Math.floor((inner - 2) / 2) + unit;
    const ox = x + Math.floor((s - (unit + step * 2)) / 2);
    const oy = y + Math.floor((s - (unit + step * 2)) / 2);
    for (const p of PIPS[n]) rect(g, pip, ox + p[0] * step, oy + p[1] * step, unit, unit);
  }

  function railHorn(g, pts) {
    /* pts: oś rogu; szyna z podkładami */
    const c = DEMON;
    for (let i = 0; i < pts.length - 1; i++) {
      const a = pts[i];
      const b = pts[i + 1];
      const wa = a[2];
      const wb = b[2];
      poly(g, c.iron, [a[0] - wa, a[1], a[0] + wa, a[1] + 1, b[0] + wb, b[1] + 1, b[0] - wb, b[1]]);
    }
    for (let i = 0; i < pts.length - 1; i++) {
      const a = pts[i];
      const b = pts[i + 1];
      const steps = Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1]));
      for (let t = 0; t <= steps; t++) {
        const x = a[0] + ((b[0] - a[0]) * t) / steps;
        const y = a[1] + ((b[1] - a[1]) * t) / steps;
        rect(g, c.ironL, Math.round(x), Math.round(y) - 1, 1, 1);
      }
      const mx = Math.round((a[0] + b[0]) / 2);
      const my = Math.round((a[1] + b[1]) / 2);
      rect(g, c.ironL, mx - a[2] - 2, my, a[2] * 2 + 4, 1);
    }
  }

  function paintDemonBust(g, mood) {
    const c = DEMON;
    const eye = EYES[mood] || EYES.calm;

    /* płaszcz i ramiona */
    poly(g, c.coat, [0, 96, 8, 80, 28, 72, 68, 72, 88, 80, 96, 96]);
    poly(g, c.coatD, [48, 72, 68, 72, 88, 80, 96, 96, 48, 96]);
    /* epolety */
    rect(g, c.brass, 8, 78, 20, 2);
    rect(g, c.brass, 68, 78, 20, 2);
    for (let x = 9; x < 28; x += 3) rect(g, c.brass, x, 80, 1, 5);
    for (let x = 69; x < 88; x += 3) rect(g, c.brass, x, 80, 1, 5);
    /* kołnierz */
    poly(g, c.coatL, [26, 68, 38, 80, 48, 88, 58, 80, 70, 68, 72, 76, 58, 92, 48, 96, 38, 92, 24, 76]);
    rect(g, c.brass, 47, 86, 3, 3);
    rect(g, c.brass, 47, 93, 3, 3);
    paintDie(g, 28, 74, 7, 3, c.brass, c.ink);
    paintDie(g, 61, 74, 7, 4, c.brass, c.ink);

    /* twarz */
    poly(g, c.bone, [30, 28, 66, 28, 71, 44, 64, 66, 55, 82, 41, 82, 32, 66, 25, 44]);
    poly(g, c.boneD, [48, 28, 66, 28, 71, 44, 64, 66, 55, 82, 48, 82]);
    /* pęknięcia */
    rect(g, c.crack, 37, 30, 1, 6);
    rect(g, c.crack, 38, 35, 1, 4);
    rect(g, c.crack, 39, 38, 2, 1);
    rect(g, c.crack, 60, 54, 1, 6);
    rect(g, c.crack, 58, 59, 3, 1);
    rect(g, c.crack, 34, 58, 1, 8);
    /* policzki zapadnięte */
    poly(g, c.crack, [29, 52, 35, 56, 35, 62, 32, 60]);
    poly(g, c.crack, [67, 52, 61, 56, 61, 62, 64, 60]);

    /* oczy: dwie kości wbite w czaszkę */
    rect(g, c.ink, 30, 37, 16, 16);
    rect(g, c.ink, 50, 37, 16, 16);
    paintDie(g, 32, 39, 12, eye.l, '#1b171c', eye.c);
    paintDie(g, 52, 39, 12, eye.r, '#1b171c', eye.c);

    /* usta */
    if (mood === 'grin') {
      poly(g, c.ink, [29, 58, 67, 58, 62, 72, 50, 78, 46, 78, 34, 72]);
      for (let x = 31; x < 65; x += 4) poly(g, '#efe8d6', [x, 58, x + 3, 58, x + 1.5, 64]);
      for (let x = 37; x < 59; x += 4) poly(g, '#efe8d6', [x, 76, x + 3, 76, x + 1.5, 70]);
    } else if (mood === 'angry') {
      poly(g, c.ink, [34, 60, 62, 60, 58, 78, 38, 78]);
      poly(g, '#8e2320', [39, 72, 57, 72, 55, 78, 41, 78]);
      for (let x = 35; x < 60; x += 5) poly(g, '#efe8d6', [x, 60, x + 4, 60, x + 2, 67]);
    } else {
      rect(g, c.ink, 35, 66, 26, 1);
      for (let x = 37; x < 60; x += 4) rect(g, c.ink, x, 64, 1, 5);
    }

    /* czapka konduktora */
    poly(g, c.cap, [24, 8, 72, 8, 74, 24, 22, 24]);
    poly(g, shade(c.cap, 0.14), [24, 8, 72, 8, 72, 11, 24, 11]);
    rect(g, c.ink, 24, 24, 48, 4);
    rect(g, c.brass, 24, 26, 48, 1);
    poly(g, c.ink, [26, 28, 70, 28, 76, 34, 20, 34]);
    poly(g, c.ironL, [30, 30, 40, 30, 38, 31, 30, 31]);
    paintDie(g, 43, 12, 10, 1, c.brass, '#8e2320');

    /* rogi z szyn przebijają czapkę */
    railHorn(g, [[30, 20, 3], [20, 18, 3], [11, 10, 2], [7, 0, 1]]);
    railHorn(g, [[66, 20, 3], [76, 18, 3], [85, 10, 2], [89, 0, 1]]);

    /* dłoń z kością */
    poly(g, c.bone, [70, 96, 74, 84, 80, 80, 86, 84, 84, 96]);
    poly(g, c.boneD, [78, 86, 84, 84, 84, 96, 78, 96]);
    for (const fx of [72, 77, 82]) {
      rect(g, c.bone, fx, 68, 2, 14);
      rect(g, c.crack, fx, 74, 2, 1);
    }
    paintDie(g, 73, 60, 12, mood === 'angry' ? 1 : 6, '#efe8d6', '#8e2320');
    for (const fx of [71, 84]) rect(g, c.bone, fx, 64, 2, 12);
  }

  const DEMON_W = 76;
  const DEMON_H = 178;

  function paintDemonFull(g, mood) {
    const c = DEMON;
    const eye = EYES[mood] || EYES.calm;
    const cx = 38;

    /* płaszcz do ziemi, poszarpany dół */
    const hem = [];
    for (let x = 66; x >= 8; x -= 6) hem.push(x, 170 + ((x * 7) % 8));
    poly(g, c.coat, [24, 56, 52, 56, 66, 66, 72, 168].concat(hem).concat([4, 168, 10, 66]));
    poly(g, c.coatD, [cx, 56, 52, 56, 66, 66, 72, 168, 66, 172, cx, 172]);
    rect(g, c.coatD, cx - 1, 76, 2, 96);
    rect(g, c.brass, cx - 5, 76, 2, 2);
    rect(g, c.brass, cx + 3, 76, 2, 2);
    for (let y = 88; y < 150; y += 14) {
      rect(g, c.brass, cx - 5, y, 2, 2);
      rect(g, c.brass, cx + 3, y, 2, 2);
    }
    /* szew i pas z dziurkaczem na łańcuchu */
    rect(g, c.ink, 12, 112, 52, 3);
    rect(g, c.brass, cx - 3, 111, 6, 5);
    for (let y = 116; y < 136; y += 3) rect(g, c.brass, 52, y, 1, 2);
    rect(g, '#9aa3a6', 49, 136, 7, 5);

    /* ramiona długie do kolan */
    poly(g, c.coatL, [10, 64, 18, 62, 16, 118, 8, 120]);
    poly(g, c.coatL, [58, 62, 66, 64, 68, 120, 60, 118]);
    /* dłonie */
    rect(g, c.bone, 8, 120, 8, 5);
    rect(g, c.bone, 60, 120, 8, 5);
    for (let i = 0; i < 4; i++) {
      rect(g, c.bone, 7 + i * 3, 125, 2, 13 + (i % 2) * 3);
      rect(g, c.bone, 60 + i * 3, 125, 2, 13 + ((i + 1) % 2) * 3);
    }
    paintDie(g, 58, 138, 10, 6, '#efe8d6', '#8e2320');

    /* epolety */
    rect(g, c.brass, 8, 60, 14, 2);
    rect(g, c.brass, 54, 60, 14, 2);
    for (let x = 9; x < 22; x += 3) rect(g, c.brass, x, 62, 1, 4);
    for (let x = 55; x < 68; x += 3) rect(g, c.brass, x, 62, 1, 4);
    poly(g, c.coatL, [26, 50, 34, 58, 38, 64, 42, 58, 50, 50, 52, 58, 42, 68, 38, 70, 34, 68, 24, 58]);

    /* głowa */
    poly(g, c.bone, [26, 22, 50, 22, 53, 32, 48, 46, 42, 56, 34, 56, 28, 46, 23, 32]);
    poly(g, c.boneD, [cx, 22, 50, 22, 53, 32, 48, 46, 42, 56, cx, 56]);
    rect(g, c.crack, 30, 24, 1, 6);
    paintDie(g, 26, 29, 10, eye.l, '#110e12', eye.c);
    paintDie(g, 40, 29, 10, eye.r, '#110e12', eye.c);
    if (mood === 'grin') {
      poly(g, c.ink, [27, 42, 49, 42, 46, 50, 40, 53, 36, 53, 30, 50]);
      for (let x = 29; x < 48; x += 3) rect(g, '#efe8d6', x, 42, 2, 3);
    } else if (mood === 'angry') {
      poly(g, c.ink, [30, 43, 46, 43, 44, 53, 32, 53]);
      rect(g, '#8e2320', 33, 49, 10, 4);
      for (let x = 31; x < 45; x += 3) rect(g, '#efe8d6', x, 43, 2, 3);
    } else {
      rect(g, c.ink, 30, 47, 16, 1);
      for (let x = 31; x < 46; x += 3) rect(g, c.ink, x, 45, 1, 4);
    }

    /* czapka */
    poly(g, c.cap, [23, 6, 53, 6, 55, 18, 21, 18]);
    rect(g, c.ink, 22, 18, 32, 3);
    rect(g, c.brass, 22, 19, 32, 1);
    poly(g, c.ink, [24, 21, 52, 21, 56, 25, 20, 25]);
    paintDie(g, 34, 8, 8, 1, c.brass, '#8e2320');

    railHorn(g, [[26, 14, 2], [18, 12, 2], [11, 7, 2], [8, 0, 1]]);
    railHorn(g, [[50, 14, 2], [58, 12, 2], [65, 7, 2], [68, 0, 1]]);
  }

  const demonCache = new Map();

  function demonBase(mood, full) {
    const m = EYES[mood] ? mood : 'calm';
    const key = m + (full ? 'F' : 'B');
    let c = demonCache.get(key);
    if (c) return c;
    if (full) {
      c = mk(DEMON_W, DEMON_H);
      paintDemonFull(c.getContext('2d'), m);
    } else {
      c = mk(96, 96);
      paintDemonBust(c.getContext('2d'), m);
    }
    demonCache.set(key, c);
    return c;
  }

  function demon(size, mood) {
    return blit(demonBase(mood, false), size || 192);
  }

  /* ---------- ludzik z tablicy anatomicznej (64×64) ---------- */

  const BODY_C = {
    line: '#231d15', ok: '#c9a27a', okD: '#a07a55', lost: '#b0352c', steel: '#8b979c', steelD: '#566065', brass: '#c49433',
  };

  function limb(g, state, x, y, w, h, joints) {
    const c = BODY_C;
    if (state === 'lost') {
      /* przerywany kontur */
      for (let yy = y; yy < y + h; yy += 3) {
        rect(g, c.lost, x, yy, 1, 2);
        rect(g, c.lost, x + w - 1, yy, 1, 2);
      }
      for (let xx = x; xx < x + w; xx += 3) rect(g, c.lost, xx, y + h - 1, 2, 1);
      rect(g, c.lost, x, y, w, 1);
      return;
    }
    rect(g, c.line, x - 1, y - 1, w + 2, h + 2);
    if (state === 'proteza') {
      rect(g, c.steel, x, y, w, h);
      rect(g, c.steelD, x + w - 2, y, 2, h);
      for (const j of joints) {
        rect(g, c.brass, x, j, w, 2);
        rect(g, c.line, x + (w >> 1), j, 1, 2);
      }
      for (let yy = y + 2; yy < y + h - 1; yy += 5) rect(g, c.line, x + 1, yy, 1, 1);
    } else {
      rect(g, c.ok, x, y, w, h);
      rect(g, c.okD, x + w - 2, y, 2, h);
    }
  }

  function organ(g, state, x, y, w, h, color) {
    const c = BODY_C;
    if (state === 'lost') {
      rect(g, '#120d0b', x, y, w, h);
      for (let i = 0; i < Math.min(w, h); i++) {
        rect(g, c.lost, x + i, y + i, 1, 1);
        rect(g, c.lost, x + w - 1 - i, y + i, 1, 1);
      }
      return;
    }
    if (state === 'proteza') {
      rect(g, '#8cc7b5', x, y, w, h);
      rect(g, '#4a8574', x, y, w, 1);
      rect(g, c.steelD, x, y + h - 1, w, 1);
      rect(g, color, x + 2, y + 2, w - 4, h - 4);
      return;
    }
    rect(g, color, x, y, w, h);
    rect(g, shade(color, 0.28), x + 1, y + 1, w - 3, 1);
    rect(g, shade(color, -0.25), x, y + h - 1, w, 1);
  }

  function body(state, size) {
    const s = state || NOOPT;
    const st = (k) => s[k] || 'ok';
    const c = mk(64, 64);
    const g = c.getContext('2d');
    const col = BODY_C;

    /* głowa */
    ell(g, col.line, 32, 8, 7, 7);
    ell(g, col.ok, 32, 8, 6, 6);
    rect(g, col.okD, 35, 4, 2, 9);
    rect(g, col.line, 29, 7, 2, 2);
    rect(g, col.line, 34, 7, 2, 2);
    rect(g, col.line, 30, 11, 5, 1);
    /* szyja */
    rect(g, col.line, 29, 14, 7, 4);
    rect(g, col.okD, 30, 14, 5, 3);

    limb(g, st('prawa_reka'), 14, 18, 7, 25, [28, 37]);
    limb(g, st('lewa_reka'), 44, 18, 7, 25, [28, 37]);
    limb(g, st('prawa_noga'), 24, 41, 7, 21, [50, 58]);
    limb(g, st('lewa_noga'), 34, 41, 7, 21, [50, 58]);

    /* tułów */
    rect(g, col.line, 22, 17, 21, 25);
    rect(g, col.ok, 23, 18, 19, 23);
    rect(g, col.okD, 40, 18, 2, 23);

    organ(g, st('pluco'), 25, 20, 7, 9, '#d98a8a');
    organ(g, st('watroba'), 33, 25, 8, 6, '#8a3a2c');
    organ(g, st('zoladek'), 26, 32, 9, 7, '#d67f6a');

    return blit(c, size || 128);
  }

  return {
    person,
    portrait,
    item,
    pet,
    demon,
    body,
    /* do użytku sceny */
    _px: { mk, rect, poly, ell, grid, shade, tinted, flipped },
    _hash: lookHash,
    _personCanvas: personCanvas,
    _iconBase: iconBase,
    _petCanvas: petCanvas,
    _verminCanvas: verminCanvas,
    _demonBase: demonBase,
    _demonSize: { w: DEMON_W, h: DEMON_H },
    _pw: PW,
    _ph: PH,
  };
})();
