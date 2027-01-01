// Setzt Buchstaben in die Felder und baut das A4-Blatt.
function zeichneBild(m, l = m.lage) { R = []; lage = l || []; lageNr = 0; m.bild(); return R; }
// Felder suchen: Bild auf ein kleines Raster malen, jede zusammenhängende
// Fläche bekommt an ihren breitesten Stellen einen Platz für den Buchstaben.
function felder(R) {
  const K = .5, cw = W * K, ch = H * K, cv = document.createElement('canvas'); cv.width = cw; cv.height = ch;
  const c = cv.getContext('2d', { willReadFrequently: true }); c.scale(K, K); c.lineJoin = 'round';
  const key = i => [(i * 83 + 40) % 256, (i * 151 + 90) % 256, (i * 47 + 10) % 256], look = {};
  R.forEach((r, i) => {
    look[key(i)] = i; c.save(); if (r.clip) c.clip(new Path2D(r.clip));
    c.strokeStyle = '#000'; c.lineWidth = r.linie || (r.dünn ? .1 : r.ds.length > 1 ? 14 : 7);
    const P = r.ds.map(d => new Path2D(d)), malen = () => { if (!r.linie) { c.fillStyle = `rgb(${key(i)})`; P.forEach(p => c.fill(p)); } };
    if (r.ds.length > 1) { P.forEach(p => c.stroke(p)); malen(); } else { malen(); c.stroke(P[0]); }
    c.restore(); if (r.clip) { c.strokeStyle = '#000'; c.lineWidth = 7; c.stroke(new Path2D(r.clip)); }
  });
  const px = c.getImageData(0, 0, cw, ch).data, id = new Int16Array(cw * ch).fill(-1);
  for (let i = 0; i < cw * ch; i++) { const v = look[[px[4 * i], px[4 * i + 1], px[4 * i + 2]]]; if (v !== undefined) id[i] = v; }
  const D = new Float32Array(cw * ch), g = (x, y) => x < 0 || y < 0 || x >= cw || y >= ch ? 0 : D[y * cw + x];
  for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) { const i = y * cw + x; D[i] = id[i] < 0 ? 0 : Math.min(g(x - 1, y) + 1, g(x, y - 1) + 1, g(x - 1, y - 1) + 1.41, g(x + 1, y - 1) + 1.41); }
  for (let y = ch - 1; y >= 0; y--) for (let x = cw - 1; x >= 0; x--) { const i = y * cw + x; if (id[i] >= 0) D[i] = Math.min(D[i], g(x + 1, y) + 1, g(x, y + 1) + 1, g(x + 1, y + 1) + 1.41, g(x - 1, y + 1) + 1.41); }
  const seen = new Uint8Array(cw * ch), labels = [], klein = [];
  for (let s = 0; s < cw * ch; s++) {
    if (seen[s] || id[s] < 0) continue; const v = id[s], st = [s], pts = []; seen[s] = 1;
    while (st.length) { const q = st.pop(); pts.push(q); const x = q % cw; for (const n of [x > 0 ? q - 1 : -1, x < cw - 1 ? q + 1 : -1, q - cw, q + cw]) if (n >= 0 && n < cw * ch && !seen[n] && id[n] === v) { seen[n] = 1; st.push(n); } }
    if (!R[v].farbe) continue; const set = [];
    for (let k = 0; k < 4; k++) {
      let b = -1, bd = 0; for (const q of pts) { if (D[q] <= bd) continue; const x = q % cw, y = q / cw | 0; if (set.every(([a, e]) => Math.hypot(a - x, e - y) > 190)) { bd = D[q]; b = q; } }
      if (b < 0 || (k && bd < 34)) break; const x = b % cw, y = b / cw | 0, rad = bd / K; set.push([x, y]);
      if (rad < 21) { if (pts.length > 60) klein.push([R[v].farbe, Math.round(rad), Math.round(x / K), Math.round(y / K), pts.length]); continue; }
      labels.push({ x: x / K, y: y / K, s: Math.min(88, rad * 1.55), farbe: R[v].farbe });
    }
  }
  return { labels, klein };
}
// Diese Buchstaben sehen groß und klein gleich aus. Einzeln im Feld sind sie
// nicht zu unterscheiden, deshalb teilen sich beide eine Farbe.
const GLEICH = 'CIJKLOPSUVWXYZÖÜ';
const messer = document.createElement('canvas').getContext('2d');
// Breite und Mitte (über der Grundlinie) eines Textes bei Schriftgröße 1.
function maße(t) { messer.font = '100px G'; const b = messer.measureText(t); return { breit: b.width / 100, mitte: (b.actualBoundingBoxAscent - b.actualBoundingBoxDescent) / 200 }; }
let clipNr = 0;
function bildSvg(R, labels, bunt, buchstabe, klein) {
  let o = ''; const L = 'stroke="#333" stroke-linejoin="round" stroke-linecap="round"';
  for (const r of R) {
    const f = r.linie ? 'none' : r.fill || (bunt ? PALETTE[r.farbe] : '#fff'); let a = '';
    if (r.ds.length > 1) { for (const d of r.ds) a += `<path d="${d}" fill="none" ${L} stroke-width="14"/>`; for (const d of r.ds) a += `<path d="${d}" fill="${f}"/>`; }
    else a = `<path d="${r.ds[0]}" fill="${f}" ${r.dünn ? '' : `${L} stroke-width="${r.linie || 7}"`}/>`;
    if (r.clip) { const n = 'k' + clipNr++; a = `<clipPath id="${n}"><path d="${r.clip}"/></clipPath><g clip-path="url(#${n})">${a}</g><path d="${r.clip}" fill="none" ${L} stroke-width="7"/>`; }
    o += a;
  }
  if (!bunt) {
    const nr = {};
    for (const l of labels) { // bei gleichen Paaren abwechselnd groß und klein
      const b = buchstabe[l.farbe], z = b[(nr[l.farbe] = (nr[l.farbe] ?? -1) + 1) % b.length], g = l.s * 1.15;
      o += `<text x="${l.x}" y="${l.y + g * maße(z).mitte}" font-family="G" font-size="${g}" text-anchor="middle" fill="#555">${z}</text>`;
    }
  }
  if (klein) for (const k of klein) o += `<circle cx="${k[2]}" cy="${k[3]}" r="30" fill="none" stroke="magenta" stroke-width="8"/>`;
  return o;
}
const rahmen = `<rect x="3" y="3" width="${W - 6}" height="${H - 6}" fill="none" stroke="#333" stroke-width="7"/>`;
// neu = Buchstabe des Blattes, geuebt = schon geübte Buchstaben (groß)
// art: blatt = bunte Stifte, sw = nur schwarz-weiß, bunt = ausgemalt
function blattSvg(neu, geuebt, art) {
  const bunt = art === 'bunt', m = MOTIVE[neu], R = zeichneBild(m), { labels, klein } = felder(R);
  // Die häufigsten Farben bekommen den neuen Buchstaben.
  const zahl = {}; labels.forEach(l => zahl[l.farbe] = (zahl[l.farbe] || 0) + 1);
  const farben = Object.keys(zahl).sort((a, b) => zahl[b] - zahl[a]);
  // Großes I und kleines l sehen gleich aus, deshalb nie beide auf ein Blatt.
  const ohne = neu === 'I' ? 'L' : neu === 'L' || geuebt.includes('L') ? 'I' : '';
  const zeichen = [neu, ...geuebt.filter(g => g !== neu && g !== ohne)].flatMap(b => GLEICH.includes(b) ? [b + b.toLowerCase()] : [b, b.toLowerCase()]), buchstabe = {};
  farben.forEach((f, i) => buchstabe[f] = zeichen[i]);
  console.log('FELDER ' + neu + ' ' + labels.length + ' ' + JSON.stringify(zahl) + ' klein ' + JSON.stringify(klein) + (farben.length > 6 ? ' ZU VIELE FARBEN' : '') + (farben.length > zeichen.length ? ' ZU WENIG BUCHSTABEN' : ''));
  const t = (x, y, s, f, txt, x2 = '') => `<text x="${x}" y="${y}" font-size="${s}" font-family="${f}" ${x2}>${txt}</text>`;
  const N = neu, n = neu.toLowerCase();
  // Lange Wörter werden kleiner, damit sie vor das Namensfeld passen.
  const wx = Math.max(59, 30 + 20 * maße(`${N} ${n}`).breit);
  let o = t(22, 25, 20, 'G', `${N} ${n}`) + t(wx, 25, Math.min(20, (114 - wx) / maße(m.wort).breit), 'G', m.wort) + t(122, 20, 6, 'G', 'Name:') + '<path d="M141,20.5 H200" stroke="#888" stroke-width=".3"/>';
  const c = document.createElement('canvas').getContext('2d'); c.font = '100px G'; const xh = c.measureText('x').actualBoundingBoxAscent / 100;
  const fs = 10 / .81; // Großbuchstaben 10 mm hoch
  [[N, N, 6], [N, N, 3], [n, n, 6], [n, n, 3], [N, n, 6]].forEach((r, i) => {
    const b = 44 + i * 16.5; o += `<rect x="22" y="${b - xh * fs}" width="178" height="${xh * fs}" fill="#f1f1f1"/>`;
    for (const y of [b - 10, b - xh * fs, b, b + .25 * fs]) o += `<path d="M22,${y} H200" stroke="${y === b ? '#777' : '#bbb'}" stroke-width="${y === b ? .35 : .2}"/>`;
    for (let k = 0; k < r[2]; k++) o += k < (r[0] === r[1] ? 1 : 2) ? t(25 + k * 14, b, fs, 'G', r[k % 2]) : t(25 + k * 14, b, fs, 'P', r[k % 2], 'fill="#555" stroke="#555" stroke-width=".28"');
  });
  // Stifte mit Farbnamen, damit es auch ohne Farbdruck geht.
  farben.forEach((f, i) => {
    const sw = art === 'sw', h = sw ? '#fff' : PALETTE[f], S = 'stroke="#333" stroke-width=".35" stroke-linejoin="round"', g = Math.min(4.6, 13.6 / maße(f).breit);
    o += `<g transform="translate(${22 + i * 30},120)"><path d="M0,.4 H15 L20,4 L15,7.6 H0 Z" fill="${sw ? '#fff' : '#f6dfbd'}" ${S}/><path d="M0,.4 H15 V7.6 H0 Z" fill="${h}" ${S}/><path d="M18.2,2.7 L20,4 L18.2,5.3 Z" fill="${h}" ${S}/>`
      + t(7.5, 4 + g * .28, g, 'G', f, 'text-anchor="middle"') + t(20.8, 7.4, Math.min(9.5, 7.8 / maße(buchstabe[f]).breit), 'G', buchstabe[f]) + '</g>';
  });
  o += `<svg x="22" y="133.5" width="178" height="136.85" viewBox="0 0 ${W} ${H}">${bildSvg(R, labels, bunt, buchstabe)}${rahmen}</svg>`;
  if (R.some(r => r.fill === '#fff' && !r.dünn)) o += t(22, 276, 3, 'Helvetica', 'Felder ohne Buchstaben bleiben weiß.', 'fill="#777"');
  o += t(200, 276, 3, 'Helvetica', 'Schrift: Grundschrift von Christian Urff (CC BY 3.0)', 'text-anchor="end" fill="#777"');
  o += '<path d="M5,148.5 H12" stroke="#777" stroke-width=".35"/>'; // Mitte für den Locher
  return `<div class="page"><svg width="210mm" height="296mm" viewBox="0 0 210 296">${o}</svg></div>`;
}
