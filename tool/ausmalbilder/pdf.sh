#!/bin/bash
# Erzeugt Buchstabenblätter als PDF (macOS, braucht Google Chrome).
# Aufruf: ./pdf.sh "AELMO" "AE" ordner   → Blätter für A, E, L, M, O; A und E gelten als geübt.
# Alles in eine Datei; vierter Wert: "sw" für Schwarz-Weiß-Druck, "bunt" für ausgemalt.
set -e
cd "$(dirname "$0")"; hier=$PWD
neu=$1; geuebt=$2; ziel=$(cd "$3" && pwd); art=${4:-blatt}
zusatz=""; [ "$art" = bunt ] && zusatz=_ausgemalt; [ "$art" = sw ] && zusatz=_schwarzweiss
name="$ziel/blaetter_$neu$zusatz.pdf"
profil=$(mktemp -d); trap 'rm -rf "$profil"' EXIT
perl -e 'alarm 50; exec @ARGV' "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu \
  --user-data-dir="$profil" --allow-file-access-from-files --no-pdf-header-footer --virtual-time-budget=15000 \
  --enable-logging=stderr --v=0 --print-to-pdf="$name" "file://$hier/blatt.html#$neu/$geuebt/$art" 2>&1 | grep -oE 'FELDER [^"]*".*"|FELDER.*klein.*\]|Uncaught.*' || true
echo "$name"
