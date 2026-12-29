#!/usr/bin/env python3
"""Schreibt die Ausmalbilder und die Buchstabenumrisse der Grundschrift als
assets/ausmalbilder.json für die App (Vorschau und PDF zeichnen daraus).

Braucht Google Chrome und fontTools (pip install fonttools).
Aufruf: python3 export_app.py
"""
import html, json, re, subprocess, tempfile
from pathlib import Path

from fontTools.misc.transform import Transform
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont

HIER = Path(__file__).resolve().parent
WURZEL = HIER.parent.parent
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
ZEICHEN = 'ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜabcdefghijklmnopqrstuvwxyzäöüß:- '


def zahl(v):
    return f'{round(v, 1):g}'


def pfad(pen):
    """Nur noch M, L, C und Z mit absoluten Zahlen, durch Leerzeichen getrennt."""
    aus, hier = [], (0, 0)
    for art, p in pen.value:
        if art == 'qCurveTo':
            # Quadratische in kubische Kurven umrechnen (auch verkettete).
            punkte = list(p)
            stuecke = []
            for i in range(len(punkte) - 1):
                q = punkte[i]
                ende = punkte[-1] if i == len(punkte) - 2 else tuple((a + b) / 2 for a, b in zip(q, punkte[i + 1]))
                stuecke.append((q, ende))
            for q, ende in stuecke:
                c1 = [a + 2 / 3 * (b - a) for a, b in zip(hier, q)]
                c2 = [a + 2 / 3 * (b - a) for a, b in zip(ende, q)]
                aus.append('C ' + ' '.join(zahl(v) for v in (*c1, *c2, *ende)))
                hier = ende
        elif art in ('moveTo', 'lineTo', 'curveTo'):
            aus.append({'moveTo': 'M', 'lineTo': 'L', 'curveTo': 'C'}[art] + ' ' + ' '.join(zahl(v) for q in p for v in q))
            hier = p[-1]
        elif art == 'closePath':
            aus.append('Z')
        elif art != 'endPath':
            raise ValueError(art)
    return ' '.join(aus)


def svg(d):
    pen = RecordingPen()
    parse_path(d, pen)
    return pfad(pen)


def schrift(datei):
    font = TTFont(WURZEL / 'assets/fonts' / datei)
    satz, tafel, em = font.getGlyphSet(), font.getBestCmap(), font['head'].unitsPerEm
    aus = {}
    for z in ZEICHEN:
        if ord(z) not in tafel:
            continue
        g, pen = satz[tafel[ord(z)]], RecordingPen()
        # Auf 1000 Einheiten je Geviert, y nach unten wie in den Bildern.
        g.draw(TransformPen(pen, Transform(1000 / em, 0, 0, -1000 / em, 0, 0)))
        aus[z] = [round(g.width * 1000 / em, 1), pfad(pen)]
    return aus


def bilder():
    with tempfile.TemporaryDirectory() as profil:
        dom = subprocess.run(
            [CHROME, '--headless=new', '--disable-gpu', f'--user-data-dir={profil}', '--allow-file-access-from-files',
             '--virtual-time-budget=20000', '--dump-dom', (HIER / 'export.html').as_uri()],
            capture_output=True, text=True, timeout=90).stdout
    return json.loads(html.unescape(re.search(r'<pre id="aus">(.*?)</pre>', dom, re.S)[1]))


daten = bilder()
for b in daten['bilder'].values():
    for t in b['teile']:
        t['d'] = [svg(d) for d in t['d']]
        if t.get('c'):
            t['c'] = svg(t['c'])
        else:
            t.pop('c', None)
daten['schrift'] = schrift('Grundschrift-Regular.otf')
daten['punkte'] = schrift('Grundschrift-Punkt.otf')
ziel = WURZEL / 'assets/ausmalbilder.json'
ziel.write_text(json.dumps(daten, ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
print(len(daten['bilder']), 'Bilder,', len(daten['schrift']), 'Zeichen,', ziel.stat().st_size // 1024, 'KB')
