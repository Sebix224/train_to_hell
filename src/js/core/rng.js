/* Losowość. Cała gra losuje przez TTH.rng, żeby symulacja balansu mogła ustawić ziarno. */
TTH.rng = (function () {
  let seed = (Date.now() ^ (Math.random() * 0x7fffffff)) >>> 0;

  /* mulberry32 */
  function next() {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }

  const api = {
    next,
    setSeed(s) { seed = s >>> 0; },
    int(a, b) { return a + Math.floor(next() * (b - a + 1)); },
    chance(p) { return next() < p; },
    pick(arr) { return arr[Math.floor(next() * arr.length)]; },
    shuffle(arr) {
      const out = arr.slice();
      for (let i = out.length - 1; i > 0; i--) {
        const j = Math.floor(next() * (i + 1));
        [out[i], out[j]] = [out[j], out[i]];
      }
      return out;
    },
    weighted(arr, fn) {
      let total = 0;
      for (const el of arr) total += Math.max(0, fn(el));
      let r = next() * total;
      for (const el of arr) {
        r -= Math.max(0, fn(el));
        if (r <= 0) return el;
      }
      return arr[arr.length - 1];
    },
  };
  return api;
})();
