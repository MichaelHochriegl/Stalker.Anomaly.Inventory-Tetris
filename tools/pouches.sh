#!/bin/bash
# Compile nine cutouts from both source sheets into a 50 px/cell Anomaly atlas.
set -eu
cd "$(dirname "$0")/.."
sprites=()
sheet=tools/pouches.png
sprite() {
    sprites+=( '(' "$sheet" -crop "$1" +repage -resize "$2" -background none -gravity center -extent "$3" ')' -gravity northwest -geometry "$4" -composite )
}
sprite 178x317+139+72 44x94 50x100 +0+0
sprite 350x330+487+65 94x94 100x100 +50+0
sprite 364x357+928+49 94x94 100x100 +150+0
sprite 159x430+1471+5 44x94 50x100 +250+0
sprite 316x390+65+475 94x144 100x150 +300+0
sprite 367x349+486+496 94x94 100x100 +0+100
sprite 362x356+931+493 94x94 100x100 +100+100
sheet=tools/pack_pouches.png
sprite 740x1024+0+0 94x144 100x150 +200+100
sprite 796x1024+740+0 94x144 100x150 +400+0
# Keep nearly invisible edge colors from tinting the shared 4x4 DXT5 palette.
MAGICK_THREAD_LIMIT=1 magick -size 512x256 xc:none "${sprites[@]}" -background '#39332a' -alpha background \
    -define dds:cluster-fit=true -define dds:weight-by-alpha=true \
    -define dds:compression=dxt5 -define dds:mipmaps=0 "${1:-gamedata/textures/ui}/inventory_tetris_pouches.dds"
