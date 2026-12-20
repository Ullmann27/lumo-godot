#!/bin/bash
# Godot export and Cycles stills/turntable. Requires oidnDenoise 2.3.3, ImageMagick, ffmpeg.
set -euo pipefail
out=${1:?output directory}
mkdir -p "$out/clean"
script=$(dirname "$0")/comet27.py
clean() {
  convert "$1" -endian LSB -depth 32 -define quantum:format=floating-point "$out/color.pfm"
  oidnDenoise -d cpu --threads 4 --ldr "$out/color.pfm" --srgb -o "$out/clean.pfm"
  convert "$out/clean.pfm" -set colorspace sRGB -depth 8 "PNG24:$2"
}
/usr/bin/blender -b --factory-startup --python-exit-code 1 --python "$script" -- --out "$out" --width 2560 --samples 24 --export --render 1 43
for i in 001 043; do clean "$out/Comet_$i.png" "$out/clean/Comet_$i.png"; done
/usr/bin/blender -b --factory-startup --python-exit-code 1 --python "$script" -- --out "$out" --width 960 --samples 5 --movie
for i in "$out"/rot/*.png; do clean "$i" "$out/clean/$(basename "$i")"; done
ffmpeg -v error -y -framerate 24 -i "$out/clean/frame_%04d.png" -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart "$out/Comet_R_27.mp4"
