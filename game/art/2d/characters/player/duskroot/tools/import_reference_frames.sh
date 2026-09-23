#!/usr/bin/env bash
set -euo pipefail

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
character_root=$(CDPATH= cd -- "$script_dir/.." && pwd)
game_root=$(CDPATH= cd -- "$character_root/../../../../.." && pwd)
reference_root="$game_root/art/references/character/Idle"
variant_root="$character_root/variants/default"

directions=(south south-east east north-east north north-west west south-west)
mkdir -p "$variant_root/idle"

for direction in "${directions[@]}"; do
  cp "$reference_root/rotations/$direction.png" "$variant_root/idle/$direction.png"
done

mkdir -p "$variant_root/walk/north"
cp "$reference_root/animations/Walk/north"/frame_*.png "$variant_root/walk/north/"

for direction in south south-east east north-east north-west west south-west; do
  mkdir -p "$variant_root/walk/$direction"
  source_gif="$reference_root/animations/new generated/Idle_custom-The_character_performs_a_rhyth_${direction}.gif"
  ffmpeg -hide_banner -loglevel error -y -i "$source_gif" -vsync 0 -pix_fmt rgba -start_number 0 "$variant_root/walk/$direction/frame_%03d.png"
done

# Run reuses the walk frames verbatim and reads as faster through its manifest
# fps alone. It must stay after the walk blocks above, which produce its source.
for direction in "${directions[@]}"; do
  mkdir -p "$variant_root/run/$direction"
  cp "$variant_root/walk/$direction"/frame_*.png "$variant_root/run/$direction/"
done

jump_reference_root="$game_root/art/references/character/Jump/animations"
for direction in "${directions[@]}"; do
  mkdir -p "$variant_root/jump/$direction"
  jump_gif="$jump_reference_root/Idle_custom-The_character_crouches_slightl_${direction}.gif"
  ffmpeg -hide_banner -loglevel error -y -i "$jump_gif" -vsync 0 -pix_fmt rgba -start_number 0 "$variant_root/jump/$direction/frame_%03d.png"
done

mkdir -p "$variant_root/sit"
for direction in "${directions[@]}"; do
  cp "$game_root/art/references/character/Sit/rotations/$direction.png" "$variant_root/sit/$direction.png"
done

# The two authored Sleep directions. generate_sleep_rotations.py derives the
# other six from these, so it has to run after this block.
sleep_reference_root="$game_root/art/references/character/Sleep/animations"
mkdir -p "$variant_root/sleep/south-east"
cp "$sleep_reference_root/south-east"/frame_*.png "$variant_root/sleep/south-east/"
mkdir -p "$variant_root/sleep/west"
ffmpeg -hide_banner -loglevel error -y -i "$sleep_reference_root/sleeping_on_the_grou_custom-The_small_dark_bear-like_fig_west.gif" -vsync 0 -pix_fmt rgba -start_number 0 "$variant_root/sleep/west/frame_%03d.png"
