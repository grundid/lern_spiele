"""Schneidet die Fotos für das Schiebepuzzle einfach quadratisch zu.

Aufruf aus dem Projektordner:
    python3 tool/crop_puzzle_images.py QUELLORDNER

Das Quadrat nimmt die volle Bildhöhe; waagerecht sitzt es mittig oder an
der unten angegebenen Stelle (Anteil der Bildbreite, 0 = ganz links,
1 = ganz rechts). Ergebnis: assets/pictures/NAME.jpg mit 1280×1280 px.
Die Foto-Metadaten (EXIF, z. B. Ort und Kamera) werden entfernt.

Nur Standardbibliothek + sips (macOS).
"""

import os
import subprocess
import sys

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "pictures")
SIZE = 1280

# Quelle (Datei im Quellordner) → (Zielname, waagerechte Lage des Quadrats)
IMAGES = {
    "01_holstentor.jpg": ("holstentor", 0.5),
    "02_brandenburger_tor.jpg": ("brandenburger_tor", 0.5),
    "03_neuschwanstein.jpg": ("neuschwanstein", 0.5),
    "04_koelner_dom.jpg": ("koelner_dom", 0.5),
    "05_bamberg.jpg": ("bamberg", 0.35),  # Rathaus sitzt links der Mitte
    "06_rothenburg.jpg": ("rothenburg", 0.5),
    "07_speicherstadt.jpg": ("speicherstadt", 0.7),  # Speicher rechts
    "gundelsheim.jpg": ("gundelsheim", 0.29),  # Schloss Horneck ganz im Bild
    "08_koenigssee.jpg": ("koenigssee", 0.5),
    "09_eibsee.jpg": ("eibsee", 0.5),
    "14_bastei.jpg": ("bastei", 0.5),
    "11_loreley.jpg": ("loreley", 0.35),  # Burg Katz links
    "12_mosel.jpg": ("mosel", 0.5),
    "13_heide.jpg": ("heide", 0.5),
    "10_heidelberg.jpg": ("heidelberg", 0.5),
}


def size_of(path):
    out = subprocess.run(
        ["sips", "-g", "pixelWidth", "-g", "pixelHeight", path],
        check=True, capture_output=True, text=True,
    ).stdout
    return (int(out.split("pixelWidth:")[1].split()[0]),
            int(out.split("pixelHeight:")[1].split()[0]))


def strip_metadata(path):
    """Entfernt APP1–APP15-Segmente (EXIF, XMP, …) aus einer JPEG-Datei."""
    data = open(path, "rb").read()
    assert data[:2] == b"\xff\xd8", "keine JPEG-Datei"
    out = bytearray(data[:2])
    i = 2
    while i < len(data):
        if data[i] != 0xFF:
            raise ValueError("unerwartetes JPEG-Format")
        marker = data[i + 1]
        if marker == 0xDA:  # Start of Scan: Rest unverändert übernehmen
            out += data[i:]
            break
        length = int.from_bytes(data[i + 2:i + 4], "big")
        segment = data[i:i + 2 + length]
        if not (0xE1 <= marker <= 0xEF):  # APP0 (JFIF) und Bilddaten behalten
            out += segment
        i += 2 + length
    open(path, "wb").write(bytes(out))


def main(src_dir):
    os.makedirs(OUT_DIR, exist_ok=True)
    for src_name, (name, pos) in IMAGES.items():
        src = os.path.join(src_dir, src_name)
        w, h = size_of(src)
        side = min(w, h)
        x = round((w - side) * pos)
        y = (h - side) // 2
        dst = os.path.normpath(os.path.join(OUT_DIR, name + ".jpg"))
        subprocess.run(
            ["sips", "--cropToHeightWidth", str(side), str(side),
             "--cropOffset", str(y), str(x), src, "--out", dst],
            check=True, capture_output=True,
        )
        subprocess.run(
            ["sips", "-z", str(SIZE), str(SIZE), "-s", "formatOptions", "80",
             dst], check=True, capture_output=True,
        )
        strip_metadata(dst)
        print(f"{name:18} {w}×{h} → Quadrat {side}² ab x={x} "
              f"→ {os.path.getsize(dst) // 1024} KB")


if __name__ == "__main__":
    main(sys.argv[1])
