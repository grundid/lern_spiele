// Zeichenhilfen für die Ausmalbilder. Ein Bild ist eine Liste von Teilen,
// von hinten nach vorn. Farbflächen haben einen Farbnamen, alles andere
// (Augen, Linien, Wolken) bekommt keinen Buchstaben.
const W = 1860, H = 1430;
const PALETTE = {
  hellblau: '#8fd3f4', blau: '#3f8fd8', orange: '#ff9a3c', gelb: '#ffd84a',
  grün: '#5dbb63', hellgrün: '#b9e07a', rot: '#ef5350', rosa: '#f9a8c9',
  braun: '#a9744f', grau: '#b8bec6', lila: '#a678d8',
};
let R = [];
const add = (farbe, d, clip) => R.push({ farbe, ds: [].concat(d), clip });
const weiss = d => R.push({ fill: '#fff', ds: [].concat(d) });
const schwarz = d => R.push({ fill: '#222', ds: [].concat(d), dünn: 1 });
const glanz = d => R.push({ fill: '#fff', ds: [].concat(d), dünn: 1 });
const linie = (d, w = 8) => R.push({ linie: w, ds: [d] });
const ell = (x, y, rx, ry = rx, rot = 0) => {
  const a = rot * Math.PI / 180, c = Math.cos(a) * rx, s = Math.sin(a) * rx;
  return `M${x - c},${y - s} A${rx},${ry} ${rot} 1 0 ${x + c},${y + s} A${rx},${ry} ${rot} 1 0 ${x - c},${y - s} Z`;
};
// Weiche geschlossene Form durch die Punkte.
function form(p) {
  const n = p.length; let d = `M${p[0]}`;
  for (let i = 0; i < n; i++) {
    const [a, b, c, e] = [p[(i + n - 1) % n], p[i], p[(i + 1) % n], p[(i + 2) % n]];
    d += ` C${b[0] + (c[0] - a[0]) / 6},${b[1] + (c[1] - a[1]) / 6} ${c[0] - (e[0] - b[0]) / 6},${c[1] - (e[1] - b[1]) / 6} ${c}`;
  }
  return d + ' Z';
}
// Schlauch entlang der Punkte: Arme, Schwänze, Lianen. w2 = Breite am Ende.
function schlauch(p, w, w2 = w) {
  const q = [], at = i => p[Math.max(0, Math.min(p.length - 1, i))];
  for (let i = 0; i < p.length - 1; i++) for (let k = 0; k < 14; k++) {
    const t = k / 14, [a, b, c, e] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
    q.push([0, 1].map(j => .5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - e[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + e[j]) * t ** 3)));
  }
  q.push(p.at(-1));
  const l = [], r = [];
  q.forEach((m, i) => {
    const a = q[Math.max(0, i - 1)], b = q[Math.min(q.length - 1, i + 1)], h = Math.hypot(b[0] - a[0], b[1] - a[1]);
    const v = (w + (w2 - w) * i / (q.length - 1)) / 2, nx = -(b[1] - a[1]) / h * v, ny = (b[0] - a[0]) / h * v;
    l.push([m[0] + nx, m[1] + ny]); r.unshift([m[0] - nx, m[1] - ny]);
  });
  return `M${l.join(' L')} A${w2 / 2},${w2 / 2} 0 0 0 ${r[0]} L${r.slice(1).join(' L')} A${w / 2},${w / 2} 0 0 0 ${l[0]} Z`;
}
// Blatt mit Mittelrippe, zwei Hälften in zwei Farben. Winkel 0 = nach rechts.
function blatt(x, y, len, w, grad, f1, f2 = f1) {
  const a = grad * Math.PI / 180, P = (u, v) => `${x + u * Math.cos(a) - v * Math.sin(a)},${y + u * Math.sin(a) + v * Math.cos(a)}`;
  for (const [s, f] of [[-1, f1], [1, f2]])
    add(f, `M${P(0, 0)} C${P(len * .2, s * w)} ${P(len * .65, s * w)} ${P(len, 0)} Z`);
}
// Kleines Blatt aus einem Stück.
function blättchen(x, y, len, w, grad, f) {
  const a = grad * Math.PI / 180, P = (u, v) => `${x + u * Math.cos(a) - v * Math.sin(a)},${y + u * Math.sin(a) + v * Math.cos(a)}`;
  add(f, `M${P(0, 0)} C${P(len * .2, -w)} ${P(len * .65, -w)} ${P(len, 0)} C${P(len * .65, w)} ${P(len * .2, w)} ${P(0, 0)} Z`);
}
function blume(x, y, r, f, mitte, n = 5) {
  for (let i = 0; i < n; i++) { const a = -90 + i * 360 / n, b = a * Math.PI / 180; add(f, ell(x + r * Math.cos(b), y + r * Math.sin(b), r * .72, r * .56, a)); }
  add(mitte, ell(x, y, r * .55));
}
const wolke = (x, y, s) => weiss([ell(x - 95 * s, y + 12 * s, 70 * s, 52 * s), ell(x, y - 25 * s, 85 * s, 75 * s), ell(x + 100 * s, y + 10 * s, 75 * s, 55 * s), ell(x, y + 28 * s, 130 * s, 38 * s)]);
const himmel = f => add(f, `M-20,-20 H${W + 20} V${H + 20} H-20 Z`);
const boden = (f, ...y) => { // Hügellinie durch gleichmäßig verteilte Höhen
  const n = y.length - 1; let d = `M-20,${H + 20} L-20,${y[0]}`;
  for (let i = 0; i < n; i++) { const a = -20 + i * (W + 40) / n, b = -20 + (i + 1) * (W + 40) / n, m = (a + b) / 2; d += ` C${m},${y[i]} ${m},${y[i + 1]} ${b},${y[i + 1]}`; }
  add(f, d + ` V${H + 20} Z`);
  return d + ` V${H + 20} Z`;
};
function auge(x, y, rx, ry = rx * 1.25) { schwarz(ell(x, y, rx, ry)); glanz(ell(x - rx * .3, y - ry * .35, rx * .33)); }
// Gezackte Ellipse: Stacheln, Sterne, Reifenprofil. tief = innerer Anteil.
function zacken(x, y, rx, ry, n, tief, grad = -90) {
  const p = [];
  for (let i = 0; i < 2 * n; i++) { const a = grad * Math.PI / 180 + i * Math.PI / n, k = i % 2 ? tief : 1; p.push([x + rx * k * Math.cos(a), y + ry * k * Math.sin(a)]); }
  return `M${p.join(' L')} Z`;
}
const kasten = (x, y, w, h, r = 0) => `M${x + r},${y} H${x + w - r} Q${x + w},${y} ${x + w},${y + r} V${y + h - r} Q${x + w},${y + h} ${x + w - r},${y + h} H${x + r} Q${x},${y + h} ${x},${y + h - r} V${y + r} Q${x},${y} ${x + r},${y} Z`;

// --- Große Flächen unterteilen ---
// Die Lage der Muster (0 bis 1) steht je Motiv in `lage`; suche.html findet
// Werte, bei denen keine zu kleinen Restfelder entstehen.
let lage = [], lageNr = 0;
const naechsteLage = () => lage[lageNr++] ?? 0;
const ALLES = `M-20,-20 H${W + 20} V${H + 20} H-20 Z`;
// n Strahlen in Farbe f rund um einen Punkt, begrenzt auf die Form `in_`.
function strahlen(f, x, y, n, in_ = ALLES) {
  const o = naechsteLage(), s = Math.PI / n;
  for (let i = 0; i < n; i++) { const a = (2 * i + 2 * o) * s, P = w => `${x + 3000 * Math.cos(w)},${y + 3000 * Math.sin(w)}`; add(f, `M${x},${y} L${P(a)} L${P(a + s)} Z`, in_); }
}
// Wellige Bänder in Farbe f, jeweils von Höhe a bis b.
function baender(f, paare, hoehe = 45) {
  const o = naechsteLage() * 620 + 40;
  for (const [a, c] of paare) { let hin = `M${-o},${a}`, n = 10; for (let k = 0; k < n; k++) hin += ` q155,${k % 2 ? hoehe : -hoehe} 310,0`; hin += ` V${c}`; for (let k = n - 1; k >= 0; k--) hin += ` q-155,${k % 2 ? hoehe : -hoehe} -310,0`; add(f, hin + ' Z', ALLES); }
}
