#!/bin/zsh
# Renders a composition in frame chunks (video only), then its audio, and joins them
# losslessly: a long render never holds all its frames in the temp folder at once
# (a full disk stopped the clip 05 renders). Usage: tools/render_chunked.sh <Composition-ID> <out.mp4> <frames>
set -euo pipefail
cd "$(dirname "$0")/.."
ID=$1
OUT=$2
CHUNK=1000
# Finished parts stay until the join succeeds, so a failed run resumes where it stopped.
WORK="out/render_parts/$ID"
mkdir -p "$WORK"
FRAMES=$3
echo "$ID: $FRAMES frames"
: > "$WORK/list.txt"
for (( start=0; start<FRAMES; start+=CHUNK )); do
  end=$(( start+CHUNK-1 < FRAMES-1 ? start+CHUNK-1 : FRAMES-1 ))
  part="$WORK/part_$(printf %05d $start).mp4"
  if [[ ! -s "$part" ]]; then
    npx remotion render "$ID" "$part.tmp.mp4" --frames=$start-$end --muted --crf=14 --image-format=jpeg --jpeg-quality=100 --log=error
    mv "$part.tmp.mp4" "$part"
  fi
  echo "file '$PWD/$part'" >> "$WORK/list.txt"
  echo "  frames $start-$end done"
done
[[ -s "$WORK/audio.m4a" ]] || npx remotion render "$ID" "$WORK/audio.m4a" --codec=aac --log=error
ffmpeg -hide_banner -loglevel error -y -f concat -safe 0 -i "$WORK/list.txt" -i "$WORK/audio.m4a" -map 0:v -map 1:a -c copy -movflags +faststart "$OUT"
rm -rf "${WORK:?}"
echo "$OUT"
