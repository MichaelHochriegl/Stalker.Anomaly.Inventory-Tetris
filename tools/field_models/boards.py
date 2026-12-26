"""Render proof sheets using Blender planes, typography and orthographic cameras."""
from pathlib import Path
import bpy,sys,os
root=Path(__file__).resolve().parent
sys.path.insert(0,str(root))
from catalogue import boards
args=sys.argv[sys.argv.index('--')+1:]
game=args[:1]==['game']
if game:
    from catalogue import items
    stage=Path(args[1]).resolve()
    args=args[2:]
    root=root/'weathered'
    gear=[dict(key='it_pack_runner',title='Runner backpack')]+items
    boards=[('Optimized gear    /    '+label,'game_'+view,gear,7)
            for view,label in [('three','Three-quarter view'),('back','Back view')]]
if 'weathered' in args:
    from catalogue import items
    args.remove('weathered')
    root=root/'weathered'
    studies=['it_pack_orderly','it_pack_trapper','it_rig_smersh','it_case_ammo']
    samples=[next(i for i in items if i['key']==key) for key in studies]
    detail=[dict(key='it_pack_freighter',view='clasp',title='Lid strap and buckle'),
            dict(key='it_pack_freighter',view='flap',title='Side pocket and folded flap')]
    boards=[('Weathered gear','studies',samples,2),('Freighter attachments','fittings',detail,2),
            ('Material details','details',[dict(i,view='detail') for i in samples],2)]
out=root/'boards'
out.mkdir(exist_ok=True)
def rgb(code):
    return [((int(code[i:i+2],16)/255+.055)/1.055)**2.4 for i in [0,2,4]]+[1.]
for number,(title,slug,items,cols) in enumerate(boards,1):
    if args and slug not in args:continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene
    s.world=bpy.data.worlds.new('Charcoal')
    s.world.use_nodes=True
    s.world.node_tree.nodes.get('Background').inputs[0].default_value=rgb('171a1c')
    s.render.engine='CYCLES'
    s.cycles.samples=36
    s.cycles.use_adaptive_sampling=False
    s.cycles.filter_width=1.1
    s.cycles.max_bounces=0
    s.cycles.use_denoising=False
    s.view_settings.view_transform='Standard'
    s.render.image_settings.color_mode='RGB'
    s.render.image_settings.file_format='PNG'
    s.render.resolution_percentage=100
    ncol=cols
    size=238 if game else (708 if cols==2 else (504 if cols==3 else 416))
    gutter=16
    step=size+gutter
    width=80+step*cols-gutter
    height=138+((len(items)+cols-1)//cols)*(size+70)+12
    s.render.resolution_x=width;s.render.resolution_y=height
    def add(name,data,x,y,z):
        o=bpy.data.objects.new(name,data);s.collection.objects.link(o)
        o.location=(x,height-y,z)
        return o
    cam=bpy.data.cameras.new('Orthographic')
    cam.type='ORTHO';cam.ortho_scale=max(width,height)
    s.camera=add('Camera',cam,width*.5,height*.5,20)
    def ink(name,code=None,img=None):
        mat=bpy.data.materials.new(name);mat.use_nodes=True
        nt=mat.node_tree;nodes=nt.nodes;nodes.clear()
        e=nodes.new('ShaderNodeEmission')
        if img:
            tex=nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(img))
            nt.links.new(tex.outputs[0],e.inputs[0])
        else:e.inputs[0].default_value=rgb(code)
        nt.links.new(e.outputs[0],nodes.new('ShaderNodeOutputMaterial').inputs[0])
        return mat
    white=ink('Bone','f4f1e7');gold=ink('Ochre','e3ad60')
    grey=ink('Steel','a8b1b2')
    def font(path):
        return bpy.data.fonts.load(path) if Path(path).exists() else bpy.data.fonts[0]
    sans=font('/usr/share/fonts/julietaula-montserrat-fonts/Montserrat-SemiBold.otf')
    mono=font('/usr/share/fonts/adobe-source-code-pro-fonts/SourceCodePro-Medium.otf')
    def caption(text,x,y,size,mat,font=sans,align='LEFT'):
        c=bpy.data.curves.new('Caption','FONT')
        c.body=text;c.font=font;c.size=size;c.align_x=align;c.align_y='CENTER'
        c.materials.append(mat)
        add(text,c,x,y,1)
    caption('INVENTORY TETRIS    /    FIELD KIT',40,36,23,gold,mono)
    caption(title,38,86,52,white)
    label='GAME MESHES' if game else 'BLENDER STUDIES'
    caption(label+'     %02d   /   %02d'%(number,len(boards)),width-40,89,22,grey,mono,'RIGHT')
    for i,it in enumerate(items):
        row,column=divmod(i,cols)
        x=40+column*step;y=138+row*(size+70)
        if slug=='pouches' and row==1:x+=step/2
        if slug=='pouches' and row==2:x=40+(i-7)*step
        if slug=='pouches' and i==7:x=40;y+=size+70
        key=it['key']
        m=bpy.data.meshes.new(key)
        m.from_pydata([(0,-size,0),(size,-size,0),(size,0,0),(0,0,0)],[],[(0,1,2,3)])
        m.update()
        uv=m.uv_layers.new()
        for k,pos in enumerate([(0,0),(1,0),(1,1),(0,1)]):uv.data[k].uv=pos
        source=stage/(key+'-'+slug[5:]+'.png') if game else root/'renders'/(key+'-'+it.get('view','three')+'.png')
        m.materials.append(ink(key,img=source))
        add(key,m,x,y,0)
        caption('%02d'%(i+1),x+1,y+size+27,18 if game else 23,gold,mono)
        caption(it['title'],x+(31 if game else 46),y+size+26,17 if game else 26,white)
    s.render.filepath=str(out/(slug+'.png'))
    bpy.ops.render.render(write_still=True)
print('Proof sheets complete',flush=True)
os._exit(0)
