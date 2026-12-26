# Weathered world models

Use Blender 5.3 with Cycles, ImageMagick 7 and Python 3.9 or newer. Run the following in Bash from the repository root. Start in a fresh staging directory to protect previous scenes and hand edits.

## Build one item

```sh
stage=$(mktemp -d)
art=tools/field_models
export MAGICK_THREAD_LIMIT=1
blender -b --factory-startup --python-exit-code 1 -P "$art/production.py" -- it_pack_runner "$stage"
```

[production.py](../production.py) selects the Runner or shared gear recipe, creates the editable scene in `$stage/scenes/`, renders a transparent study in `$stage/icons/` and writes the optimized OGF, DDS and two previews in `$stage`. Use any section ID in [WORLD_ASSETS](../../package.py) to build another item.

## Build and check all 42 items

```sh
set -e
stage=$(mktemp -d)
art=tools/field_models
export MAGICK_THREAD_LIMIT=1
blender -b --factory-startup --python-exit-code 1 -P "$art/check_fittings.py"
for key in $(python3 -c 'from tools.package import WORLD_ASSETS; print(*WORLD_ASSETS)'); do
    blender -b --factory-startup --python-exit-code 1 -P "$art/production.py" -- "$key" "$stage"
done
blender -b --factory-startup --python-exit-code 1 -P "$art/seat.py" -- "$stage"
blender -b --factory-startup --python-exit-code 1 -P "$art/boards.py" -- game "$stage"
```

[fittings.py](../fittings.py) fits each flap over its pocket and seats the strap ends against the cloth. [wear.py](../wear.py) adds fading, soil, edge wear and corrosion. The construction check covers the 41 shared recipes. The Runner checks its own straps during generation. [seat.py](../seat.py) checks for disconnected parts in all 42 exported meshes.

Inspect the local sheets in `tools/field_models/weathered/boards/` before copying the OGF and DDS pairs to the paths in `WORLD_ASSETS`. Keep the [illustrated inventory icons](../README.md) in place. Run `python3 tools/package.py --check` to validate the runtime assets and archive layout.
