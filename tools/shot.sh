#!/bin/bash
# Screenshot nach N Sekunden Emulation: tools/shot.sh <sekunden> <out.png> [prg] [wav]
SEC=$1; OUT=$2; PRG=${3:-xmas64.prg}; WAV=$4
CYC=$(python3 -c "print(int($SEC*985248))")
SND="-sounddev dummy"
[ -n "$WAV" ] && SND="-sounddev wav -soundarg $WAV"
timeout 300 xvfb-run -a x64sc -default -warp -autostartprgmode 1 -autostart "$PRG" \
  -limitcycles $CYC -exitscreenshot "$OUT" $SND >/dev/null 2>&1
