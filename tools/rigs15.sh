#!/bin/bash
# Build the twelve-rig atlas at 50 px/cell.
set -eu
cd "$(dirname "$0")/.."
sprites=()
sprite() {
    local width=$((50*$2)) height=$((50*$3))
    sprites+=( '(' tools/rigs15.png -crop "$1" +repage -resize "$((width-6))x$((height-6))" -background none -gravity center -extent "${width}x${height}" ')' -gravity northwest -geometry "+$((50*$4))+$((50*$5))" -composite )
}
# Source rectangle, packed size, destination cell
sprite 262x384+62+6    2 2 0 0  # Cut-down satchel
sprite 180x383+499+7   1 3 2 0  # Marsh straps
sprite 370x347+797+24  2 2 3 0  # Issue chest panel
sprite 380x170+1200+181 2 2 5 0 # Hunter's belt
sprite 367x382+1605+6  2 3 7 0  # Twin drum sling
sprite 372x367+10+413  2 3 0 3  # Type 56
sprite 332x365+420+415 2 3 2 3  # Scout webbing
sprite 361x367+803+409 2 3 4 3  # Field Mk II
sprite 369x370+1204+406 2 3 6 3 # Gunner's harness
sprite 364x366+1609+406 3 3 0 6 # Assault Mk II
# Patrol and Smersh-AK retain the original artwork and scale.
sprites+=( '(' tools/rigs.png -crop 2x2@ +repage -delete 1,2 -resize 96x146 -background none -gravity center -extent 100x150 +append ')' -gravity northwest -geometry +150+300 -composite )
# Keep nearly invisible edge colors from tinting the shared 4x4 DXT5 palette.
MAGICK_THREAD_LIMIT=1 magick -size 512x512 xc:none "${sprites[@]}" -background '#39332a' -alpha background \
    -define dds:cluster-fit=true -define dds:weight-by-alpha=true \
    -define dds:compression=dxt5 -define dds:mipmaps=0 "${1:-gamedata/textures/ui}/inventory_tetris_rigs.dds"
