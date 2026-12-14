#!/bin/bash
# Build the film and a lightweight silent README loop headlessly.
set -euo pipefail
out=$(realpath -m "${1:-$(dirname "$0")/../../docs}")
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export work
if [[ -n "${TRAILER_PLATES:-}" ]]; then
  # Optional absolute directory of previously captured themes for re-edits.
  for theme in tokyo-night gruvbox flexoki-light catppuccin; do
    ln -s "$TRAILER_PLATES/$theme" "$work/$theme"
  done
else
  for theme in tokyo-night gruvbox flexoki-light catppuccin; do
    tools/trailer/capture.sh "$work" "$theme"
  done
fi
python3 -B tools/trailer/score.py "$work/score.wav"
seq 0 240 1680 | xargs -P 2 -n 1 bash -c '
  echo "Rendering frames $1 through $(($1+239))"
  python3 -B tools/trailer/cut.py "$work" "$1" "$(($1+240))"
' _
cd "$work"
printf "file '%s'\n" part*.mp4 >parts.txt
ffmpeg -v error -f concat -safe 0 -i parts.txt -i score.wav -c:v copy \
  -af volume=-4dB -c:a aac -b:a 224k -movflags +faststart \
  -metadata title='Omarchy TV | Night Drive' demo.mp4
ffmpeg -v error -i demo.mp4 -filter_complex \
  "[0:v]trim=start=0.52:end=7.86,setpts=PTS-STARTPTS,fps=10,scale=704:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=192:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
  -loop 0 demo.gif
test "$(ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 demo.mp4)" = 1920
ffmpeg -v error -xerror -i demo.mp4 -i demo.gif -map 0 -map 1:v -f null -
mkdir -p "$out"
cp demo.mp4 demo.gif "$out/"
