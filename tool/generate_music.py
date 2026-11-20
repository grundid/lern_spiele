"""Komponiert die Hintergrundmusik des Spiels (nur Standardbibliothek).

Aufruf aus dem Projektordner:  python3 tool/generate_music.py

Ergebnis: assets/music/space_loop.m4a, eine nahtlose Schleife von gut einer
Minute. Die Musik wird zuerst als WAV berechnet und dann mit `afconvert`
(macOS) nach AAC umgewandelt; ohne afconvert bleibt die WAV-Datei liegen.

Aufbau (Am – F – C – G, 100 BPM, 3 × 8 Takte):
  A: Flächenklang, Bass, Arpeggio mit Echo, leiser Shaker
  B: dazu Melodie und weiche Kick
  C: ruhiger: Melodie als Glocke eine Oktave höher, keine Kick
Alle Noten werden in einen Ringpuffer geschrieben – was über das Ende
hinausklingt, landet am Anfang. Dadurch ist die Schleife nahtlos.
"""

import math
import os
import random
import shutil
import struct
import subprocess
import tempfile
import wave

RATE = 44100
BPM = 100
BEAT = 60 / BPM
BAR = 4 * BEAT
BARS = 24
N = int(round(BAR * BARS * RATE))
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "music")

TAU = 2 * math.pi


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


# Akkorde als MIDI-Noten (Grundton zuerst)
AM = [57, 60, 64]
F = [53, 57, 60]
C = [48, 52, 55]
G = [55, 59, 62]
PROGRESSION = [AM, F, C, G, AM, F, C, G]

# Melodie über 8 Takte: (Takt, Schlag, Dauer in Schlägen, MIDI-Note)
MELODY = [
    (0, 0, 1.5, 76), (0, 1.5, 0.5, 74), (0, 2, 1, 72), (0, 3, 1, 76),
    (1, 0, 1.5, 77), (1, 1.5, 0.5, 76), (1, 2, 2, 72),
    (2, 0, 1, 79), (2, 1, 1, 76), (2, 2, 1, 79), (2, 3, 1, 81),
    (3, 0, 3, 79), (3, 3, 1, 74),
    (4, 0, 1.5, 76), (4, 1.5, 0.5, 79), (4, 2, 1, 81), (4, 3, 1, 79),
    (5, 0, 1, 77), (5, 1, 1, 76), (5, 2, 2, 72),
    (6, 0, 1, 74), (6, 1, 1, 76), (6, 2, 1, 79), (6, 3, 1, 76),
    (7, 0, 2, 74), (7, 2, 2, 71),
]


def add(buf, start_sec, samples):
    """Samples ab start_sec in den Ringpuffer addieren."""
    o = int(round(start_sec * RATE))
    for i, v in enumerate(samples):
        buf[(o + i) % N] += v


def pad_note(freq, seconds, volume):
    """Weicher Flächenklang: zwei leicht verstimmte Stimmen, langsamer Anstieg."""
    out = []
    total = int((seconds + 1.2) * RATE)
    for i in range(total):
        t = i / RATE
        if t < 0.5:
            env = t / 0.5
        elif t < seconds:
            env = 1.0
        else:
            env = max(0.0, 1 - (t - seconds) / 1.2)
        s = 0.0
        for detune in (0.997, 1.003):
            f = freq * detune
            s += math.sin(TAU * f * t) + 0.25 * math.sin(TAU * 2 * f * t)
        out.append(volume * env * s / 2.5)
    return out


def pluck(freq, seconds, volume, decay, harmonics=(1.0, 0.3, 0.1)):
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        env = min(1.0, t / 0.005) * math.exp(-decay * t)
        s = sum(a * math.sin(TAU * freq * (k + 1) * t)
                for k, a in enumerate(harmonics))
        out.append(volume * env * s)
    return out


def lead(freq, seconds, volume):
    """Weiche Melodiestimme (Dreieck-artig) mit leichtem Vibrato."""
    out = []
    phase = 0.0
    total = int((seconds + 0.25) * RATE)
    for i in range(total):
        t = i / RATE
        vib = 1 + 0.004 * math.sin(TAU * 5.5 * t) * min(1.0, t / 0.3)
        phase += TAU * freq * vib / RATE
        if t < 0.03:
            env = t / 0.03
        elif t < seconds:
            env = 1.0 - 0.25 * (t / max(seconds, 0.01))
        else:
            env = 0.75 * max(0.0, 1 - (t - seconds) / 0.25)
        s = math.sin(phase) + math.sin(3 * phase) / 9 + math.sin(5 * phase) / 25
        out.append(volume * env * s)
    return out


def kick(volume):
    out = []
    phase = 0.0
    for i in range(int(0.35 * RATE)):
        t = i / RATE
        f = 50 + 90 * math.exp(-t * 30)
        phase += TAU * f / RATE
        out.append(volume * math.exp(-t * 9) * math.sin(phase))
    return out


def shaker(volume, rng):
    out = []
    hp_prev = 0.0
    x_prev = 0.0
    for i in range(int(0.08 * RATE)):
        t = i / RATE
        x = rng.uniform(-1, 1)
        hp = 0.85 * (hp_prev + x - x_prev)  # Hochpass: nur das „Zischen“
        hp_prev, x_prev = hp, x
        out.append(volume * math.exp(-t * 60) * hp)
    return out


def echo(buf, delay_sec, feedback, rounds=3):
    """Echo im Ringpuffer (mehrfach, damit auch der Übergang am Ende passt)."""
    d = int(round(delay_sec * RATE))
    dry = buf[:]
    wet = [0.0] * N
    for _ in range(rounds):
        nxt = [0.0] * N
        for i in range(N):
            nxt[i] = feedback * (dry[(i - d) % N] + wet[(i - d) % N])
        wet = nxt
    return [a + b for a, b in zip(dry, wet)]


def lowpass(buf, alpha):
    out = [0.0] * N
    y = 0.0
    for _ in range(2):  # zweimal herum, damit der Filter am Anfang eingeschwungen ist
        for i in range(N):
            y += alpha * (buf[i] - y)
            out[i] = y
    return out


def compose():
    rng = random.Random(11)
    pads = [0.0] * N
    arps = [0.0] * N
    rest = [0.0] * N

    for bar in range(BARS):
        section = bar // 8  # 0 = A, 1 = B, 2 = C
        chord = PROGRESSION[bar % 8]
        t0 = bar * BAR

        # Flächenklang eine Oktave über den Akkordnoten
        for n in chord:
            add(pads, t0, pad_note(midi(n + 12), BAR, 0.11))

        # Bass: Grundton auf 1 und 3, leiser Achtelauftakt
        root = midi(chord[0] - 12)
        for beat, vol in ((0, 0.32), (2, 0.26), (3.5, 0.14)):
            add(rest, t0 + beat * BEAT,
                pluck(root, BEAT * 1.6, vol, 3.5, (1.0, 0.35, 0.08)))

        # Arpeggio in Sechzehnteln über zwei Oktaven, glockig
        tones = [n + 12 for n in chord] + [n + 24 for n in chord]
        pattern = [0, 1, 2, 3, 4, 3, 2, 1]
        arp_vol = 0.07 if section == 2 else 0.09
        for k in range(16):
            n = tones[pattern[k % 8]]
            accent = 1.0 if k % 4 == 0 else 0.7
            add(arps, t0 + k * BEAT / 4,
                pluck(midi(n), 0.4, arp_vol * accent, 9, (1.0, 0.0, 0.18)))

        # Shaker auf den Off-Beats
        for e in range(8):
            if e % 2 == 1:
                add(rest, t0 + e * BEAT / 2, shaker(0.05, rng))

        # Kick nur im Teil B
        if section == 1:
            for beat in (0, 2):
                add(rest, t0 + beat * BEAT, kick(0.35))

    # Melodie: B als weiche Melodiestimme, C als Glocke eine Oktave höher
    for section, bar0 in ((1, 8), (2, 16)):
        for bar, beat, dur, n in MELODY:
            start = (bar0 + bar) * BAR + beat * BEAT
            if section == 1:
                add(rest, start, lead(midi(n), dur * BEAT * 0.95, 0.13))
            else:
                add(rest, start,
                    pluck(midi(n + 12), dur * BEAT + 0.6, 0.08, 4,
                          (1.0, 0.0, 0.25, 0.0, 0.08)))

    pads = lowpass(pads, 0.18)
    arps = echo(arps, 3 * BEAT / 4, 0.33)
    mix = [a + b + c for a, b, c in zip(pads, arps, rest)]
    peak = max(abs(s) for s in mix)
    return [0.85 * s / peak for s in mix]


def write_wav(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s * 32000)) for s in samples))


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    samples = compose()
    target = os.path.normpath(os.path.join(OUT_DIR, "space_loop.m4a"))
    if shutil.which("afconvert"):
        with tempfile.TemporaryDirectory() as tmp:
            wav = os.path.join(tmp, "space_loop.wav")
            write_wav(wav, samples)
            subprocess.run(
                ["afconvert", wav, target, "-f", "m4af", "-d", "aac", "-b", "96000"],
                check=True,
            )
        print("Musik erzeugt:", target)
    else:
        wav = os.path.normpath(os.path.join(OUT_DIR, "space_loop.wav"))
        write_wav(wav, samples)
        print("afconvert fehlt – WAV erzeugt:", wav)
