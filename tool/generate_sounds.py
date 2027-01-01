"""Erzeugt die Sound-Effekte des Spiels als WAV-Dateien (nur Standardbibliothek).

Aufruf aus dem Projektordner:  python3 tool/generate_sounds.py
Die Dateien landen in assets/sounds/. Nicht von hier stammt jingle.wav
(der Jingle am Levelende, aus einer fertigen Aufnahme umgewandelt).
"""

import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    if peak > 1:
        samples = [s / peak for s in samples]
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(
            b"".join(struct.pack("<h", int(s * 32000)) for s in samples)
        )


def silence(seconds):
    return [0.0] * int(RATE * seconds)


def bell(freq, seconds, volume=0.5, decay=6.0):
    """Glockenartiger Ton: Grundton plus leise Obertöne, schnell abklingend."""
    out = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        attack = min(1.0, t / 0.004)
        env = attack * math.exp(-decay * t)
        s = (
            math.sin(2 * math.pi * freq * t)
            + 0.35 * math.sin(2 * math.pi * freq * 2 * t)
            + 0.12 * math.sin(2 * math.pi * freq * 3.01 * t)
        )
        out.append(volume * env * s / 1.47)
    return out


def mix(*tracks):
    """Spuren der Form (startsekunde, samples) übereinanderlegen."""
    length = max(int(start * RATE) + len(s) for start, s in tracks)
    out = [0.0] * length
    for start, s in tracks:
        o = int(start * RATE)
        for i, v in enumerate(s):
            out[o + i] += v
    return out


def correct():
    # Zwei aufsteigende helle Töne (E6 → A6)
    return mix((0.0, bell(1318.5, 0.35, 0.45, 9)), (0.09, bell(1760.0, 0.5, 0.5, 7)))


def wrong():
    # Weiches, absteigendes „bup“ – freundlich, nicht bestrafend
    out = []
    seconds = 0.32
    phase = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        freq = 330 - 130 * (t / seconds)
        phase += 2 * math.pi * freq / RATE
        env = min(1.0, t / 0.01) * math.exp(-7 * t)
        s = math.sin(phase) + 0.2 * math.sin(2 * phase)
        out.append(0.55 * env * s)
    return out


def aim():
    # Ganz kurzes, leises Klick
    out = []
    for i in range(int(RATE * 0.04)):
        t = i / RATE
        env = math.exp(-120 * t)
        out.append(0.25 * env * math.sin(2 * math.pi * 2200 * t))
    return out


def star(freq=1568.0):
    return bell(freq, 0.45, 0.5, 8)


def level_done():
    # Kleine Fanfare: C5 E5 G5, dann C6 mit G5 als Akkord gehalten
    notes = [(0.0, 523.25), (0.13, 659.25), (0.26, 783.99)]
    tracks = [(start, bell(f, 0.4, 0.4, 7)) for start, f in notes]
    tracks.append((0.42, bell(1046.5, 1.1, 0.5, 2.8)))
    tracks.append((0.42, bell(783.99, 1.1, 0.25, 2.8)))
    tracks.append((0.42, bell(659.25, 1.1, 0.2, 2.8)))
    return mix(*tracks)


def pour():
    # „Gluck-gluck“: drei kurze, aufsteigende Blubber-Töne
    out = silence(0.42)
    for k, (start, f0) in enumerate([(0.0, 260), (0.12, 330), (0.24, 420)]):
        n = int(RATE * 0.12)
        o = int(RATE * start)
        phase = 0.0
        for i in range(n):
            t = i / RATE
            freq = f0 * (1 + 1.6 * t / 0.12)
            phase += 2 * math.pi * freq / RATE
            env = min(1.0, t / 0.006) * math.exp(-28 * t)
            out[o + i] += 0.5 * env * math.sin(phase)
    return out


def boost():
    # Aufsteigendes „Wusch“: gefiltertes Rauschen plus Ton, der nach oben gleitet
    rng = random.Random(7)
    out = []
    seconds = 0.6
    lp = 0.0
    phase = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        x = t / seconds
        cutoff = 0.03 + 0.25 * x
        lp += cutoff * (rng.uniform(-1, 1) - lp)
        freq = 180 + 520 * x * x
        phase += 2 * math.pi * freq / RATE
        env = min(1.0, t / 0.05) * (1 - x) ** 1.5
        out.append(env * (1.4 * lp + 0.25 * math.sin(phase)))
    return out


def tick():
    # Rastendes Klicken des Zahlenrads: kurzer, trockener Knack
    rng = random.Random(11)
    out = []
    for i in range(int(RATE * 0.025)):
        t = i / RATE
        env = math.exp(-260 * t)
        s = 0.6 * rng.uniform(-1, 1) + math.sin(2 * math.pi * 3400 * t)
        out.append(0.3 * env * s)
    return out


def unlock():
    # Tresor springt auf: zwei metallische Klicks, dann ein tiefes „Klack“
    rng = random.Random(5)

    def click(freq, volume, decay):
        out = []
        for i in range(int(RATE * 0.08)):
            t = i / RATE
            env = math.exp(-decay * t)
            s = 0.5 * rng.uniform(-1, 1) + math.sin(2 * math.pi * freq * t)
            out.append(volume * env * s)
        return out

    clack = []
    for i in range(int(RATE * 0.35)):
        t = i / RATE
        env = min(1.0, t / 0.002) * math.exp(-18 * t)
        s = (
            math.sin(2 * math.pi * 140 * t)
            + 0.5 * math.sin(2 * math.pi * 410 * t) * math.exp(-30 * t)
            + 0.3 * rng.uniform(-1, 1) * math.exp(-60 * t)
        )
        clack.append(0.7 * env * s)
    return mix(
        (0.0, click(2600, 0.45, 90)),
        (0.07, click(3100, 0.4, 90)),
        (0.16, clack),
        (0.17, bell(1760.0, 0.4, 0.18, 9)),
    )


def _vacuum(seconds, on, off, volume, seed):
    """Staubsauger: Motor läuft hoch, brummt mit Luftrauschen, läuft aus."""
    rng = random.Random(seed)
    out = []
    lp = 0.0
    lp2 = 0.0
    phase = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        if t < on:
            run = 0.0
        elif t < on + 0.2:
            run = (t - on) / 0.2
        elif t < off:
            run = 1.0
        else:
            run = max(0.0, 1 - (t - off) / 0.25)
        # Motor: Drehzahl folgt dem Hochlaufen, leicht schwankend.
        freq = 70 + 110 * run + 4 * math.sin(2 * math.pi * 7 * t)
        phase += 2 * math.pi * freq / RATE
        motor = (
            math.sin(phase)
            + 0.5 * math.sin(2 * phase)
            + 0.25 * math.sin(3 * phase)
        ) / 1.75
        # Luft: Rauschen, umso heller, je schneller der Motor läuft.
        cutoff = 0.02 + 0.18 * run
        lp += cutoff * (rng.uniform(-1, 1) - lp)
        lp2 += cutoff * (lp - lp2)
        env = run ** 1.3
        out.append(volume * env * (0.35 * motor + 2.2 * lp2))
    return out


def _slurp(volume=0.5):
    """Kurzes „Schlupp“: ein Teil verschwindet im Rohr."""
    out = []
    seconds = 0.14
    phase = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        x = t / seconds
        freq = 260 + 900 * x * x
        phase += 2 * math.pi * freq / RATE
        env = min(1.0, t / 0.008) * (1 - x) ** 2
        out.append(volume * env * math.sin(phase))
    return out


def suck():
    # Passt zur 1,3-Sekunden-Animation: Rohr ausfahren, drei Teile einsaugen
    # (fertig bei etwa 0,50 s, 0,82 s und 1,14 s), Rohr einziehen.
    return mix(
        (0.0, _vacuum(1.3, 0.06, 1.05, 0.6, 21)),
        (0.40, _slurp(0.45)),
        (0.72, _slurp(0.5)),
        (1.03, _slurp(0.55)),
    )


def suck_empty():
    # Kurz anlaufen, nichts zu saugen, wieder aus – leiser und tiefer.
    return _vacuum(1.0, 0.08, 0.55, 0.4, 23)


# --- Puck-Duell ---------------------------------------------------------


def _knock(modes, seconds, noise, seed):
    """Schlag auf Holz oder Kunststoff: gedämpfte Eigentöne plus Klick.
    [modes]: (Frequenz, Lautstärke, Abklingen)."""
    rng = random.Random(seed)
    out = []
    low = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        attack = min(1.0, t / 0.001)
        s = sum(
            v * math.exp(-d * t) * math.sin(2 * math.pi * f * t) for f, v, d in modes
        )
        low += 0.35 * (rng.uniform(-1, 1) - low)
        out.append(attack * (s + noise * low * math.exp(-70 * t)))
    return out


def _whoosh(seconds, start, end, volume, seed):
    """Zischen, dessen Tonhöhe von [start] nach [end] wandert."""
    rng = random.Random(seed)
    low = band = 0.0
    out = []
    n = int(RATE * seconds)
    for i in range(n):
        x = i / n
        f = 2 * math.sin(math.pi * (start * (end / start) ** x) / RATE)
        low += f * band
        high = rng.uniform(-1, 1) - low - 0.5 * band
        band += f * high
        out.append(volume * math.sin(math.pi * x ** 0.7) ** 2 * band)
    return out


def _spring(seconds, start, end, volume, wobble=0.0):
    """Federndes „Boing“."""
    out = []
    phase = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        x = t / seconds
        f = start * (end / start) ** x * (1 + wobble * math.sin(2 * math.pi * 17 * t))
        phase += 2 * math.pi * f / RATE
        env = min(1.0, t / 0.006) * (1 - x) ** 1.5
        out.append(volume * env * (math.sin(phase) + 0.25 * math.sin(2 * phase)))
    return out


def _crack(seconds, body, bright, seed, echo=0.25):
    """Harter Schlag eines Pucks: ein fast sofortiger, heller Knall, viele
    kurze, unharmonische Töne der Bande, ein hohler Bauch ([body]: Frequenz,
    Lautstärke, Abklingen) und das Echo der Eishalle."""
    rng = random.Random(seed)
    modes = [(rng.uniform(900, 6500), rng.uniform(0.05, 0.16), rng.uniform(70, 190),
              rng.uniform(0, 6)) for _ in range(22)]
    n = int(RATE * seconds)
    dry = []
    for i in range(n):
        t = i / RATE
        click = rng.uniform(-1, 1) * (1.6 * math.exp(-900 * t) + 0.5 * math.exp(-130 * t))
        ring = sum(v * math.exp(-d * t) * math.sin(6.2832 * f * t + o)
                   for f, v, d, o in modes) if t < 0.09 else 0.0
        hollow = sum(v * math.exp(-d * t) * math.sin(6.2832 * f * t) for f, v, d in body)
        # Übersteuern macht den Anschlag hart.
        dry.append(math.tanh(2.2 * (bright * (click + ring) + hollow)))
    out = dry[:]
    for delay, level in ((0.043, echo), (0.071, echo * 0.7), (0.113, echo * 0.45)):
        o = int(delay * RATE)
        soft = 0.0
        for i in range(o, n):
            soft += 0.4 * (dry[i - o] - soft)
            out[i] += level * soft
    fade = int(0.03 * RATE)
    for i in range(fade):
        out[n - 1 - i] *= i / fade
    return out


def _clack(freq, seconds=0.16, decay=75, double=0.0, seed=31):
    """Trockenes „Klack“: wenige kurze, klare Töne wie von hartem
    Kunststoff, kaum Rauschen und kein Bass. Mit [double] schlägt der Puck
    nach so vielen Sekunden ein zweites Mal kurz an."""
    rng = random.Random(seed)
    modes = ((1.0, 1.0, 1.0), (1.58, 0.7, 1.3), (2.41, 0.45, 1.8), (3.73, 0.25, 2.6))

    def tap(pitch, level):
        out = []
        for i in range(int(RATE * seconds)):
            t = i / RATE
            tone = sum(v * math.exp(-decay * d * t) * math.sin(6.2832 * freq * pitch * m * t)
                       for m, v, d in modes)
            click = rng.uniform(-1, 1) * math.exp(-1800 * t)
            out.append(level * math.tanh(1.6 * (tone + 0.8 * click)))
        return out

    if not double:
        return tap(1.0, 0.95)
    return mix((0.0, tap(1.25, 0.5)), (double, tap(1.0, 0.95)))


def puck_wall():
    # Seitliche Bande: helles, kurzes „Klack“
    return _clack(1250, double=0.014)


def puck_back():
    # Hintere Bande: dasselbe tiefer und etwas länger
    return _clack(720, 0.24, 48, double=0.02, seed=32)


def hop():
    # Sprung ohne Puck: leises Federn
    return _spring(0.2, 170, 300, 0.45)


def puck_start():
    # Puck ins Spiel bringen: kurzes „Tock“, dann gleitet er übers Eis
    return mix(
        (0.0, [0.6 * v for v in _crack(0.2, [(330, 0.5, 60)], 0.5, 34, 0.15)]),
        (0.03, _whoosh(0.4, 1800, 3200, 0.2, 35)),
    )


def puck_low():
    return mix(
        (0.0, _crack(0.25, [(300, 0.5, 50)], 0.6, 36)),
        (0.02, _whoosh(0.35, 1500, 3000, 0.3, 37)),
    )


def puck_mid():
    return mix(
        (0.0, _crack(0.35, [(210, 0.7, 34), (470, 0.4, 50)], 0.85, 38)),
        (0.02, _whoosh(0.5, 1200, 4200, 0.45, 39)),
    )


def puck_high():
    # Riesensprung: Schlagschuss mit Wumms, langes Zischen, Funkeln
    return mix(
        (0.0, _crack(0.6, [(75, 1.0, 12), (160, 0.7, 20), (390, 0.4, 40)], 1.1, 40, 0.35)),
        (0.02, _whoosh(0.75, 900, 5500, 0.6, 41)),
        *[(0.22 + 0.06 * k, bell(f, 0.3, 0.16, 11))
          for k, f in enumerate((1318.5, 1568.0, 2093.0, 2637.0))],
    )


def _crowd(seconds, voices, pitch, formants, noise, noise_band, swell, seed):
    """Viele Stimmen, die denselben Vokal rufen, dazu Publikumsrauschen.

    [pitch](rng) liefert (Grundton, Verlauf), der Verlauf rechnet einen
    Anteil von 0 bis 1 in einen Faktor um. [formants]: (Frequenz, Breite,
    Lautstärke). Gerechnet wird mit halber Abtastrate, das reicht für Rufe.
    """
    rng = random.Random(seed)
    rate = RATE // 2
    n = int(rate * seconds)
    out = [0.0] * n

    def gain(f):
        return sum(v / (1 + ((f - c) / b) ** 2) for c, b, v in formants)

    for _ in range(voices):
        base, bend = pitch(rng)
        begin = int(rng.uniform(0, 0.35) ** 1.3 * rate)
        length = int(min(seconds - begin / rate, rng.uniform(0.6, 1.0) * seconds) * rate)
        shift = rng.uniform(0.9, 1.15)
        parts = [(k, gain(k * base / shift) / k ** 0.4)
                 for k in range(1, 40) if k * base < 4200]
        level = rng.uniform(0.5, 1.0)
        vibrato, offset = rng.uniform(4, 7), rng.uniform(0, 6)
        phase = jitter = 0.0
        for i in range(length):
            x = i / length
            jitter += 0.02 * (rng.uniform(-1, 1) - jitter)
            f = base * bend(x) * (
                1 + 0.012 * math.sin(vibrato * 6.283 * i / rate + offset) + 0.15 * jitter)
            phase += 6.2832 * f / rate
            env = level * min(1.0, i / (0.09 * rate)) * min(1.0, (1 - x) / 0.35)
            out[begin + i] += env * sum(a * math.sin(k * phase) for k, a in parts)

    peak = max(abs(v) for v in out)
    out = [v / peak for v in out]
    # Rauschen vieler entfernter Rufe
    low = band = 0.0
    f = 2 * math.sin(math.pi * noise_band / rate)
    for i in range(n):
        low += f * band
        band += f * (rng.uniform(-1, 1) - low - 0.9 * band)
        out[i] = swell(i / n) * (out[i] + noise * band)
    # Auf die volle Abtastrate bringen
    full = []
    for a, b in zip(out, out[1:] + [0.0]):
        full += [a, (a + b) / 2]
    return full


def _loud(samples, peak):
    top = max(abs(v) for v in samples)
    return [math.tanh(1.5 * v / top) / math.tanh(1.5) * peak for v in samples]


def cheer():
    # „Jaaa!“: Stimmen gehen hoch, dazu Klatschen und Pfiffe
    def pitch(rng):
        top = rng.uniform(1.15, 1.5)
        return rng.choice((1, 1, 1.6)) * rng.uniform(190, 330), lambda x: (
            1 + (top - 1) * min(1.0, x * 4) - 0.25 * max(0.0, x - 0.4))

    crowd = _crowd(2.6, 26, pitch, [(780, 160, 1.0), (1250, 200, 0.7), (2700, 350, 0.35)],
                   0.35, 1500, lambda x: min(1.0, x * 9) * min(1.0, (1 - x) / 0.45), 51)
    rng = random.Random(52)
    claps = []
    for _ in range(70):
        start = rng.uniform(0.25, 2.25)
        size = rng.uniform(0.1, 0.28) * min(1.0, (2.6 - start) / 1.2)
        tone = rng.uniform(900, 1700)
        claps.append((start, [size * v for v in _knock(
            [(tone, 0.5, 90), (tone * 1.7, 0.3, 120)], 0.05, 2.0, rng.random())]))
    whistles = [
        (0.35, _spring(0.45, 1700, 2900, 0.12)),
        (0.95, _spring(0.5, 2500, 1900, 0.1)),
    ]
    return _loud(mix((0.0, _loud(crowd, 0.8)), *claps, *whistles), 0.9)


def _voice(base, seconds, seed, vowel):
    """Eine Stimme ruft „Buuh“. Impulse wie von Stimmlippen laufen durch vier
    Resonanzen des Mundraums. [vowel]: 0 klingt nach „u“, 1 nach „o“."""
    rng = random.Random(seed)
    rate = RATE // 2
    size = rng.uniform(0.94, 1.08) * (1.2 if base > 210 else 1.0)
    # Je Resonanz: zwei Filterwerte, Lautstärke, tief?, Gedächtnis
    tubes = []
    for center, width, level in (
        (310 + 130 * vowel, 70, 1.0),
        (720 + 130 * vowel, 90, 0.75),
        (2300, 170, 0.3),
        (3300, 260, 0.18),
    ):
        r = math.exp(-math.pi * width / rate)
        c = center * size
        tubes.append((r, 2 * r * math.cos(6.283 * c / rate), level, c < 500, [0.0, 0.0]))
    n = int(rate * seconds)
    vibrato, offset = rng.uniform(4.5, 6.2), rng.uniform(0, 6)
    phase = jitter = last = 0.0
    strength = 1.0
    out = []
    for i in range(n):
        t = i / rate
        x = i / n
        jitter += 0.02 * (rng.uniform(-1, 1) - jitter)
        # Die Tonhöhe steigt kurz und sinkt dann deutlich ab.
        bend = 0.85 + 0.2 * min(1, t / 0.14) - 0.4 * max(0.0, x - 0.2) ** 1.2
        phase += base * bend / rate * (
            1 + 0.012 * math.sin(6.283 * vibrato * t + offset) + 0.2 * jitter)
        if phase >= 1:
            phase -= 1
            strength = 1 + 0.15 * rng.uniform(-1, 1)
        # Stimmlippen öffnen langsam und schließen schnell.
        if phase < 0.45:
            flow = 0.5 - 0.5 * math.cos(math.pi * phase / 0.45)
        elif phase < 0.62:
            flow = math.cos(math.pi / 2 * (phase - 0.45) / 0.17)
        else:
            flow = 0.0
        source = strength * (flow - last) * 12 + 0.05 * rng.uniform(-1, 1) * flow
        last = flow
        # „B“: Summen bei geschlossenen Lippen, dann platzt der Vokal auf.
        lips = min(1.0, max(0.0, (t - 0.06) / 0.03))
        y = 0.0
        for r, turn, level, deep, past in tubes:
            v = source * (1 - r) + turn * past[0] - r * r * past[1]
            past[1], past[0] = past[0], v
            y += level * v * (0.35 + 0.65 * lips if deep else lips)
        out.append(y * min(1, t / 0.015) * min(1.0, (1 - x) / 0.28))
    peak = max(abs(v) for v in out)
    # Auf die volle Abtastrate bringen
    full = []
    for p, q in zip(out, out[1:] + [0.0]):
        full += [p / peak, (p + q) / 2 / peak]
    return full


def boo():
    # Publikum aus 13 Stimmen, die nacheinander einsetzen: Beginn, Grundton,
    # Dauer, Lautstärke, Vokal. Rauschen darunter klänge nach Wind.
    voices = (
        (0.555, 107.4, 1.102, 0.97, 0.68),
        (0.380, 121.7, 1.067, 0.70, 0.66),
        (0.531, 295.5, 1.474, 0.93, 0.66),
        (0.184, 127.8, 1.253, 0.45, 0.33),
        (0.189, 142.7, 1.026, 0.83, 0.20),
        (0.370, 175.9, 1.083, 0.54, 0.57),
        (0.766, 204.3, 1.459, 0.52, 0.63),
        (0.297, 101.1, 1.551, 0.70, 0.49),
        (0.484, 124.0, 1.239, 0.78, 0.25),
        (0.522, 130.5, 1.432, 0.42, 0.33),
        (0.615, 279.8, 1.161, 1.00, 0.70),
        (0.109, 247.6, 1.544, 0.50, 0.45),
        (0.662, 295.0, 1.354, 0.86, 0.24),
    )
    tracks = []
    for k, (start, base, seconds, level, vowel) in enumerate(voices):
        shout = _voice(base, seconds, 200 + k, vowel)
        # Danach der Hall der Eishalle
        for delay, part in ((0, 1), (0.05, 0.25), (0.11, 0.175), (0.19, 0.1125)):
            tracks.append((start + delay, [level * part * v for v in shout]))
    return _loud(mix(*tracks), 0.9)


def type_key():
    # Schreibmaschine: Typenhebel schlägt aufs Papier, dahinter die Walze
    return mix(
        (0.0, [0.35 * v for v in _clack(1900, 0.05, 120, double=0.008, seed=41)]),
        (0.022, _clack(880, 0.13, 70, double=0.01, seed=42)),
    )


def type_bell():
    # Zeilenende: helle kleine Glocke, dann rutscht der Wagen zurück
    return mix(
        (0.0, bell(2637.0, 0.9, 0.5, 5)),
        (0.16, _whoosh(0.3, 1400, 2600, 0.16, 43)),
    )


if __name__ == "__main__":
    write("correct.wav", correct())
    write("wrong.wav", wrong())
    write("aim.wav", aim())
    write("star.wav", star())
    # Zweiter und dritter Stern: G6 → H6 → D7
    write("star2.wav", star(1975.5))
    write("star3.wav", star(2349.3))
    write("level_done.wav", level_done())
    write("boost.wav", boost())
    write("pour.wav", pour())
    write("tick.wav", tick())
    write("unlock.wav", unlock())
    write("suck.wav", suck())
    write("suck_empty.wav", suck_empty())
    write("puck_wall.wav", puck_wall())
    write("puck_back.wav", puck_back())
    write("hop.wav", hop())
    write("puck_start.wav", puck_start())
    write("puck_low.wav", puck_low())
    write("puck_mid.wav", puck_mid())
    write("puck_high.wav", puck_high())
    write("cheer.wav", cheer())
    write("boo.wav", boo())
    write("type_key.wav", type_key())
    write("type_bell.wav", type_bell())
    print("Sounds erzeugt in", os.path.normpath(OUT))
