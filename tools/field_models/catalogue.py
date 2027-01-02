"""Read the same source rectangles and names as the game inventory atlases."""
import re
from pathlib import Path
import xml.etree.ElementTree as ET
root=Path(__file__).resolve().parent
tools=root.parent
configs=tools.parent/'gamedata/configs'
labels={}
for f in (configs/'text/eng').glob('st_inventory_tetris*.xml'):
    for el in ET.parse(f).findall('string'):
        labels[el.get('id')]=el.findtext('text')
def read(kind):
    src=(tools/(kind+'.sh')).read_text()
    return [tuple(map(int,[x,y,w,h])) for w,h,x,y in re.findall(r'^sprite (\d+)x(\d+)\+(\d+)\+(\d+)',src,re.M)]
dims={'rigs':(1254,1254),'rigs15':(1983,793),'backpacks':(1774,887),'cases':(1312,1199),'cases11':(1254,1254),'cases12':(1254,1254),'hips':(1254,1254),'pouches':(1774,887),'pack_pouches':(1536,1024)}
items=[]
def series(category,kind,ids,source,crops):
    assert len(ids.split())==len(crops)
    for name,crop in zip(ids.split(),crops):
        key='it_'+kind+'_'+name
        label='st_it_'+name if kind=='rig' else 'st_'+key
        items.append(dict(key=key,title=labels[label],group=category,source=source,crop=crop,dim=dims[source]))
series('Backpacks','pack','forager courier trapper orderly freighter marksman','backpacks',read('backpacks')[1:])
series('Rigs','rig','cutaway marsh issue hunter drum type56 scout field_mk2 gunner assault_mk2','rigs15',read('rigs15'))
series('Rigs','rig','patrol smersh','rigs',[(0,0,627,627),(627,627,627,627)])
series('Expansion pouches','pouch','small medium large tall advanced medical utility','pouches',read('pouches')[:7])
series('Expansion pouches','pouch','ration salvage','pack_pouches',read('pouches')[7:])
cases=read('cases')
series('Hip pouches','hip','light cartridge','hips',read('hips')[:2])
series('Hip pouches','case','hip','cases11',cases[9:10])
series('Hip pouches','hip','trail','hips',read('hips')[2:])
series('Cases','case','medical ammo ammo_large food_small food weapon weapon_large','cases',cases[:7])
series('Cases','case','magazine parts pistol','cases11',cases[7:9]+cases[10:11])
series('Cases','case','armor docs','cases12',cases[11:])
expected=set()
for suffix in ['','_backpacks','_pouches','_cases']:
    expected.update(re.findall(r'^\[(it_(?:pack|rig|pouch|case|hip)_\w+)\]',(configs/f'mod_system_inventory_tetris{suffix}.ltx').read_text(),re.M))
assert len(items)==43 and {i['key'] for i in items}==expected-{'it_pack_runner'}
groups=list(dict.fromkeys(i['group'] for i in items))
boards=[('Backpacks','packs',items[:6],3),('Rigs','rigs',items[6:18],4),('Expansion and hip pouches','pouches',items[18:31],4),('Cases','cases',items[31:],4)]


if __name__ == '__main__':
    import json
    (root/'items.js').write_text('const items = '+json.dumps(items,ensure_ascii=False,indent=2)+';\n',encoding='utf-8')
