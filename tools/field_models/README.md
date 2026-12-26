# Inventory Tetris field kit

The mod ships 42 world meshes under `gamedata/meshes/dynamics/inventory_tetris/` and their textures under `gamedata/textures/inventory_tetris/`. The [weathered gear instructions](weathered/README.md) cover the current models, including the Runner.

The shipping inventory icons use the original illustrated sheets in [tools](../). Rebuild them with [backpacks.sh](../backpacks.sh), [rigs15.sh](../rigs15.sh), [pouches.sh](../pouches.sh), [cases.sh](../cases.sh) and [hips.sh](../hips.sh). The 3D model pipeline can also render icons for comparison. Keep those separate from the illustrated set.

## Local studies

The scripts generate the editable Blender scenes, renders and preview boards locally. Git ignores these outputs. Back up any hand edits separately before regenerating a scene.

For a clean, unweathered study, run these commands from `tools/field_models/` using Blender 5.3 with Cycles.

```sh
blender -b --factory-startup --python-exit-code 1 -P build.py -- it_pack_forager
```

This writes the scene under `scenes/` and its camera views under `renders/`. Append `draft three` for one preview in `/tmp/it-models/drafts` without saving the scene. The [catalogue](catalogue.py) maps 41 item definitions to the source sheets, including the Field hip pouch under `it_case_hip`. The [Runner](../runner/build_runner.py) uses a separate generator.
