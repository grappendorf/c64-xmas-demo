#!/bin/bash
# Video der Demo aufnehmen (VICE unsichtbar im Hintergrund, in Echtzeit):
#   tools/video.sh [ausgabe.mp4] [sekunden]
#
# Ohne Angaben: xmas64-demo.mp4, 288 Sekunden Emulation (Laden, Intro und ein
# Durchlauf, von der Diskette).
# Benoetigt: x64sc, Xvfb, ffmpeg/ffprobe
#
# Bild (Bildschirmaufnahme) und Ton (WAV aus VICE) starten nicht gleichzeitig,
# enden aber beide in dem Moment, in dem sich VICE beendet. Im Bild ist das der
# Wechsel auf Schwarz. Daran werden die beiden Spuren ausgerichtet.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$(realpath -m "${1:-$ROOT/xmas64-demo.mp4}")
SEC=${2:-288}
IMG=$ROOT/xmas64.d64
SKIP=3                          # Sekunden am Anfang weglassen (VICE startet)
CROP=720:544:0:34                # C64-Bild im VICE-Fenster (ohne Menue/Status)

die() { echo "Fehler: $*" >&2; exit 1; }
for p in x64sc Xvfb ffmpeg ffprobe; do
  command -v "$p" >/dev/null || die "$p nicht gefunden"
done
[ -f "$IMG" ] || die "$IMG fehlt, bitte zuerst: python3 build.py"
[[ $SEC =~ ^[0-9]+$ ]] && [ "$SEC" -ge 20 ] || die "Sekunden: ganze Zahl ab 20"

# Im Projekt statt in /tmp: die Rohaufnahme ist ueber 100 MB gross
TMP=$(mktemp -d "$ROOT/.video-XXXXXX")
XP= VP= GP=
cleanup() {
  for p in $GP $VP $XP; do kill "$p" 2>/dev/null || true; done
  wait 2>/dev/null || true
  rm -rf "$TMP"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

Xvfb -displayfd 3 -screen 0 1024x768x24 3>"$TMP/display" >/dev/null 2>&1 &
XP=$!
for _ in $(seq 50); do [ -s "$TMP/display" ] && break; sleep 0.1; done
[ -s "$TMP/display" ] || die "Xvfb startet nicht"
D=:$(cat "$TMP/display")

cp "$IMG" "$TMP/demo.d64"        # VICE darf auf die Diskette schreiben: nur auf eine Kopie
echo "Aufnahme laeuft, etwa $SEC Sekunden ..."
ffmpeg -nostdin -y -loglevel error -f x11grab -draw_mouse 0 -framerate 25 -video_size 1024x768 \
  -i "$D" -c:v libx264 -preset ultrafast -crf 18 "$TMP/raw.mkv" </dev/null &
GP=$!
DISPLAY=$D x64sc -default -windowxpos 0 -windowypos 0 -VICIImodel 6569 -autostart "$TMP/demo.d64" \
  -limitcycles $((SEC * 985248)) -sounddev wav -soundarg "$TMP/raw.wav" \
  >"$TMP/vice.log" 2>&1 &
VP=$!
wait "$VP" || true              # VICE meldet bei -limitcycles immer einen Fehler
VP=
sleep 2                         # etwas Schwarz am Ende fuer die Ausrichtung
kill -INT "$GP" 2>/dev/null || die "Bildschirmaufnahme ist abgebrochen"
wait "$GP" || true
GP=

[ -s "$TMP/raw.wav" ] || { tail -5 "$TMP/vice.log" >&2; die "VICE hat keinen Ton geschrieben"; }
dur() { ffprobe -v error -show_entries format=duration -of csv=p=0 "$1"; }
ALEN=$(dur "$TMP/raw.wav")
VLEN=$(dur "$TMP/raw.mkv")
FROM=$(LC_ALL=C awk -v v="$VLEN" 'BEGIN { print (v > 8) ? v - 8 : 0 }')
VEND=$(ffmpeg -nostdin -hide_banner -copyts -ss "$FROM" -i "$TMP/raw.mkv" -an \
  -vf "blackdetect=d=0.5:pix_th=0.02:pic_th=0.999" -f null - 2>&1 </dev/null |
  sed -n 's/.*black_start:\([0-9.]*\).*/\1/p' | tail -1)
[ -n "$VEND" ] || die "Ende der Demo im Bild nicht gefunden"

# Der Ton beginnt bei Bildzeit VEND-ALEN; beide Spuren ab derselben Stelle
read -r VSS ASS LEN < <(LC_ALL=C awk -v e="$VEND" -v a="$ALEN" -v s="$SKIP" \
  'BEGIN { o = e - a; v = (o + s > 0) ? o + s : 0; printf "%.3f %.3f %.3f\n", v, v - o, e - v - 0.2 }')
echo "Versatz Bild/Ton: Bild ab $VSS s, Ton ab $ASS s, Laenge $LEN s"

# MP3 statt AAC: der AAC-Encoder von ffmpeg bleibt an der VICE-WAV haengen
ffmpeg -nostdin -y -loglevel error -ss "$VSS" -i "$TMP/raw.mkv" -ss "$ASS" -i "$TMP/raw.wav" \
  -map 0:v -map 1:a -t "$LEN" -vf "crop=$CROP" \
  -c:v libx264 -crf 22 -preset veryfast -pix_fmt yuv420p \
  -c:a libmp3lame -b:a 192k -movflags +faststart "$TMP/fertig.mp4" </dev/null
mv "$TMP/fertig.mp4" "$OUT"
echo "Fertig: $OUT"
