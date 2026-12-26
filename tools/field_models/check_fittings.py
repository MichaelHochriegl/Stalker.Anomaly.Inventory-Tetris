"""Build the alternate recipes in memory, without overwriting scenes or renders."""
from pathlib import Path
import runpy
import sys
import os

import bpy

if not bpy.app.background:
    raise RuntimeError("Run as a Blender background job")

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root))
from catalogue import items

flaps = straps = 0
for item in items:
    key = item['key']
    sys.argv = ['blender', '--', key, 'weathered', 'check']
    recipe = runpy.run_path(str(root/'build.py'))
    bpy.context.view_layer.update()
    tree = recipe['tree']
    shells = [tree(o) for o in bpy.context.scene.objects if o.name.startswith('Canvas shell')]
    lids = []
    for obj in bpy.context.scene.objects:
        if obj.name.startswith('Weather flap'):
            assert 'construction' in obj, (key, obj.name)
            lid = tree(obj)
            assert any(lid.overlap(shell) for shell in shells), (key, obj.name, 'detached flap')
            lids.append(lid)
            flaps += 1
    for obj in bpy.context.scene.objects:
        if obj.get('construction', '').startswith('Recessed'):
            strap = tree(obj)
            hits = [a for body in shells+lids for a, _ in strap.overlap(body)]
            # The first and last three rows of the 72 × 10 strap grid must
            # each enter the cloth. A crossing at the buckle alone cannot pass.
            assert hits and min(hits)<30 and max(hits)>=690, (key, obj.name, 'loose tab')
            straps += 1
    print('Checked', key, flush=True)

print(f'Validated {len(items)} recipes, {flaps} folded flaps, {straps} anchored straps', flush=True)
os._exit(0)
