"""Build a fitted study, transparent icon master and verified game preview in one job.

blender -b --factory-startup --python-exit-code 1 -P production.py -- it_pack_trapper STAGE
"""
import os
from pathlib import Path
import runpy
import sys
import traceback
import bpy

root = Path(__file__).resolve().parent
runner = root.parent / 'runner'

def produce(key, stage):
    if not bpy.app.background:
        raise RuntimeError("Run as a separate background job")
    stage.mkdir(exist_ok=True, parents=True)
    (stage/'icons').mkdir(exist_ok=True)
    special = key == 'it_pack_runner'
    sys.argv = ['blender', '--', key, 'weathered', 'production', str(stage)]
    runpy.run_path(str(runner/'build_runner.py' if special else root/'build.py'))
    scene = bpy.context.scene
    # Keep the existing light rig. Only the object contributes to the alpha.
    studio = scene.collection.children[-1]
    for obj in studio.objects:
        if obj.type == 'MESH':
            obj.hide_render = True
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.resolution_x = scene.render.resolution_y = 456
    scene.render.resolution_percentage = 100
    scene.cycles.samples = 6
    scene.view_settings.exposure = .07
    scene.camera = bpy.data.objects['three']
    if special:
        scene.camera.data.lens = 71
    scene.render.filepath = str(stage/'icons'/(key+'.png'))
    bpy.ops.render.render(write_still=True)
    # Restore the saved material and studio state before baking.
    bpy.ops.wm.open_mainfile(filepath=bpy.data.filepath, load_ui=False)
    sys.argv = ['blender', '--', str(stage), 'preview', 'production']
    runpy.run_path(str(runner/'game_runner.py' if special else root/'game_gear.py'))

if __name__ == '__main__':
    try:
        name, destination = sys.argv[sys.argv.index('--')+1:]
        produce(name, Path(destination).resolve())
    except Exception:
        traceback.print_exc()
        sys.stderr.flush()
        os._exit(1)
