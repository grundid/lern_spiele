"""Erzeugt die Sound-Effekte des Spiels als WAV-Dateien (nur Standardbibliothek).

Aufruf aus dem Projektordner:  python3 tool/generate_sounds.py
Die Dateien landen in assets/sounds/.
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


def star():
    return bell(1568.0, 0.45, 0.5, 8)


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


if __name__ == "__main__":
    write("correct.wav", correct())
    write("wrong.wav", wrong())
    write("aim.wav", aim())
    write("star.wav", star())
    write("level_done.wav", level_done())
    write("boost.wav", boost())
    write("pour.wav", pour())
    write("tick.wav", tick())
    write("unlock.wav", unlock())
    write("suck.wav", suck())
    write("suck_empty.wav", suck_empty())
    print("Sounds erzeugt in", os.path.normpath(OUT))
