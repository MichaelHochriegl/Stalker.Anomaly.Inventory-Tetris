"""Run with blender -b --factory-startup --python-exit-code 1 -P build.py -- it_pack_forager"""
from pathlib import Path
import sys
root=Path(__file__).resolve().parent
slug=sys.argv[sys.argv.index('--')+1]
kind=slug.split('_')[1]
def run(module):
    p=root/(module+'.py')
    exec(compile(p.read_text(),str(p),'exec'),globals())
run('atelier')
fitted='weathered' in args
if fitted:
    run('fittings')
group(slug+'   /   main construction')
run({'pack':'packs','rig':'rigs','pouch':'pouches','hip':'pouches','case':'pouches' if slug=='it_case_hip' else 'cases'}[kind])
if fitted:
    run('wear')
if 'check' not in args:
    run('studio')
