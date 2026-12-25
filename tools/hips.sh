#!/bin/bash
# Pack the three new hip pouches. The Field uses its original case sprite.
set -eu
cd "$(dirname "$0")/.."
sprites=()
sprite() {
    sprites+=( '(' tools/hips.png -crop "$1" +repage -resize "$2" -background none -gravity center -extent "$3" ')' -gravity northwest -geometry "$4" -composite )
}
sprite 1254x427+0+0   94x44 100x50 +0+0
sprite 1254x410+0+430 144x44 150x50 +100+0
sprite 1254x414+0+840 144x44 150x50 +250+0
MAGICK_THREAD_LIMIT=1 magick -size 512x64 xc:none "${sprites[@]}" -background '#39332a' -alpha background \
    -define dds:cluster-fit=true -define dds:weight-by-alpha=true \
    -define dds:compression=dxt5 -define dds:mipmaps=0 "${1:-gamedata/textures/ui}/inventory_tetris_hips.dds"
