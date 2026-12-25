#!/bin/bash
# Build the thirteen 50-pixel-per-cell sprites, with a transparent inset.
set -eu
cd "$(dirname "$0")/.."
source_image=tools/cases.png
sprites=()
sprite() {
    sprites+=( '(' "$source_image" -crop "$1" +repage -trim +repage -resize "$2" -background none -gravity center -extent "$3" ')' -gravity northwest -geometry "$4" -composite )
}
sprite 415x426+0+0    94x94   100x100 +0+0
sprite 340x426+420+0  94x94   100x100 +100+0
sprite 550x426+762+0  144x94  150x100 +200+0
sprite 630x408+0+436  94x44   100x50  +0+100
sprite 670x408+640+436 94x94  100x100 +100+100
sprite 489x340+0+850  144x94  150x100 +200+100
sprite 822x340+490+850 244x94 250x100 +0+200
source_image=tools/cases11.png
sprite 624x610+0+0    144x94  150x100 +0+300
sprite 630x610+624+0  144x94  150x100 +150+300
sprite 660x644+0+610  94x44   100x50  +300+300
sprite 594x644+660+610 94x94  100x100 +400+300
source_image=tools/cases12.png
sprite 390x617+115+0  94x144  100x150 +350+0
sprite 300x587+774+26 44x94   50x100  +450+0
# Keep nearly invisible edge colors from tinting the shared 4x4 DXT5 palette.
MAGICK_THREAD_LIMIT=1 magick -size 512x512 xc:none "${sprites[@]}" -background '#39332a' -alpha background \
    -define dds:cluster-fit=true -define dds:weight-by-alpha=true \
    -define dds:compression=dxt5 -define dds:mipmaps=0 "${1:-gamedata/textures/ui}/inventory_tetris_cases.dds"
