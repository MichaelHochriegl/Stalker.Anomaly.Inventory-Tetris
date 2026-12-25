#!/bin/bash
# Build the two original Field kit materials. No game assets are inputs.
set -euo pipefail
cd "$(dirname "$0")/.."
for sheet in field equipment; do
    luajit tools/field.lua "$sheet" | magick pam:- -alpha on \
      -define dds:compression=dxt5 -define dds:mipmaps=0 "gamedata/textures/ui/inventory_tetris_${sheet}.dds"
done
