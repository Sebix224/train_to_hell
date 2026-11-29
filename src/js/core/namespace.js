/* Globalny namespace i prosta szyna zdarzeń. */
window.TTH = window.TTH || {};

TTH.bus = (function () {
  const map = {};
  return {
    on(name, fn) { (map[name] = map[name] || []).push(fn); },
    off(name, fn) { if (map[name]) map[name] = map[name].filter((f) => f !== fn); },
    emit(name, payload) { (map[name] || []).forEach((f) => f(payload)); },
  };
})();

TTH.clamp = (v, a, b) => Math.max(a, Math.min(b, v));

/* 1234 -> 1,2 tys.; do wyświetlania zasobów */
TTH.fmt = function (n) {
  if (n === Infinity) return '∞';
  const a = Math.abs(n);
  if (a < 1000) return String(Math.floor(n * 10) / 10).replace('.', ',');
  const steps = [[1e12, ' bln'], [1e9, ' mld'], [1e6, ' mln'], [1e3, ' tys.']];
  for (const [v, s] of steps) {
    if (a >= v) return (Math.floor((n / v) * 10) / 10).toString().replace('.', ',') + s;
  }
  return String(Math.floor(n));
};
