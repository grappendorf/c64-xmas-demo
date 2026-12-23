#!/bin/bash
# Screenshots der ganzen Demo: tools/timeline.sh <outdir> <sek1> <sek2> ...
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$1; shift
for t in "$@"; do
  "$ROOT/tools/shot.sh" $t $OUT/t_$t.png "$ROOT/xmas64.prg"
done
