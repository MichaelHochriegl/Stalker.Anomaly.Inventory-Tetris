#!/bin/bash
# Rebuild the backpack texture with a transparent gutter at 50 px/cell.
set -eu
cd "$(dirname "$0")/.."
sprites=()
sprite() {
    local w=$((50*$2)) h=$((50*$3))
    sprites+=( '(' tools/backpacks.png -crop "$1" +repage -resize "$((w-8))x$((h-8))" -background none -gravity center -extent "${w}x${h}" ')' -gravity northwest -geometry "+$((50*$4))+$((50*$5))" -composite )
}
sprite 312x442+64+0    2 2 0 0
sprite 420x432+456+9   2 2 2 0
sprite 400x440+910+2   2 2 4 0
sprite 392x444+1356+0  2 2 6 0
sprite 398x402+24+471  2 2 0 2
sprite 424x442+452+445 3 3 2 2
sprite 232x442+995+445 2 4 6 2
MAGICK_THREAD_LIMIT=1 magick -size 512x512 xc:none "${sprites[@]}" -background '#39332a' -alpha background \
    -define dds:cluster-fit=true -define dds:weight-by-alpha=true \
    -define dds:compression=dxt5 -define dds:mipmaps=0 "${1:-gamedata/textures/ui}/inventory_tetris_backpacks.dds"
