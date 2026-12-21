#!/usr/bin/env bash
# Convert any audio file into the format the firmware plays: 22050 Hz, mono, 16-bit WAV.
# Usage: tools/convert_sound.sh input.mp3 firmware/sounds/name.wav
set -euo pipefail
if [ $# -ne 2 ]; then
  echo "usage: $0 <input> <output.wav>" >&2
  exit 1
fi
ffmpeg -y -i "$1" -ac 1 -ar 22050 -sample_fmt s16 -af "loudnorm=I=-14:TP=-1" "$2"
