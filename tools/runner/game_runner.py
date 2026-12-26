"""Bake and export the original Runner study. Run in Blender 5 background mode with Runner.blend."""
import os
import sys
import math
import struct
import subprocess
from pathlib import Path
import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Run as a Blender background job with Runner.blend")
root = Path(__file__).resolve().parent
stage = Path(sys.argv[sys.argv.index('--')+1]).resolve()
stage.mkdir(parents=True, exist_ok=True)
draft = 'draft' in sys.argv
scene = bpy.context.scene
objects = bpy.data.objects
studio = scene.collection.children[-1]
# Separate projection groups so rays on the lower shell cannot pick up the
# back straps or the front pocket. Object-space fabric patterns stay fixed.
def assign(collection, first, last, layer):
    parts = list(scene.collection.children[collection].objects)
    names = [obj.name for obj in parts]
    for obj in parts[names.index(first):names.index(last)+1 if last else None]:
        obj.location.x = layer*75

assign(0,'Bellows pocket','Lockstitch.002',1)
assign(0,'Curved dart.001','Lockstitch.004',1)
assign(1,'Herringbone zip tape','Tack.003',1)
assign(1,'Slider','Eye',1)
assign(2,'Compression',None,1)
assign(5,'Split',None,1)
for suffix,end in [('', 'Side tape.001'),('.001','Side tape.003')]:
    assign(3,'Elastic sleeve'+suffix,end,2)
    assign(4,'Ventilated back pad'+suffix,'Air channel.'+('009' if not suffix else '019'),3)
    assign(4,'Foam lining'+suffix,'Tension bar'+suffix,4)
    assign(4,'Adjustable tail'+suffix,'Tail stop'+suffix,5)
assign(4,'Grab handle',None,6)
high = list(objects['Runner'].children)
studio.hide_render = True

# Resample the original surface grids. Coordinates are in cm, UV rectangles
# in pixels. Duplicate the wrap column for the UV seam only.
verts, offsets, faces, coords = [], [], [], []
def vertex(p,layer,uv):
    verts.append(p + Vector((layer*75,0,0)))
    offsets.append(layer*75)
    coords.append((uv[0]/2048,uv[1]/2048))
    return len(verts)-1

def source(name, cols, rows, ring=False):
    data = objects[name].data
    stride = cols if ring else cols+1
    assert len(data.vertices)==stride*(rows+1),name
    return lambda u,v:data.vertices[round(v*rows)*stride+round(u*cols)%stride].co.copy()

def patch(fn,layer,nu,nv,uv,flip=False):
    ids = [[vertex(fn(i/nu,j/nv),layer,uv(i/nu,j/nv))
            for i in range(nu+1)] for j in range(nv+1)]
    for j in range(nv):
        for i in range(nu):
            quad = (ids[j][i],ids[j][i+1],ids[j+1][i+1],ids[j+1][i])
            faces.append(quad[::-1] if flip else quad)
    return ids

def rect(x,y,w,h):
    return lambda u,v:(x+w*u,y+h*v)

shell = source('Packed shell',180,186,True)
def shell_point(u,v):
    p = shell((u+.5)%1, (4+v*178)/186)
    if p.z<5.6:
        p += Vector((p.x,p.y,0)).normalized()*.12
    return p
def shell_uv(u,v):
    # Allocate more of the strip to the long vertical faces.
    return (10+1440*u,10+1048*(.28*v+.36*(1-math.cos(v*math.pi))))
body = patch(shell_point,0,36,29,shell_uv)
for row,top in [(body[0],False),(body[-1],True)]:
    for i in range(36):
        mid = vertex(Vector((0,0,44 if top else 0)),0,(30+i*40,1066 if top else 3))
        faces.append((row[i],row[i+1],mid) if top else (row[i+1],row[i],mid))

panel = source('Bellows pocket',244,148,True)
def panel_point(u,v):
    p = panel(u,(7+round(v*141))/148)
    if v==1:
        p.y+=.46
    return p
def panel_uv(u,v):
    p=panel_point(u,v)
    return (1754+p.x*25.6,534+(p.z-21.4)*26.8)
pocket=patch(panel_point,1,48,18,panel_uv)
center=vertex(Vector((0,-10.4,21.4)),1,(1754,534))
for i in range(48):
    faces.append((center,pocket[0][i+1],pocket[0][i]))

# Back pads and pocket rims tuck into the shell. Two-sided ribbons follow
# the curve of the adjustment tails. Closed shoulder pads have a foam back.
two_sided=[]
for idx,suffix in enumerate(['','.001']):
    sleeve=source('Elastic sleeve'+suffix,54,60)
    pad=source('Ventilated back pad'+suffix,114,42)
    def side(u,v):
        p=sleeve(u,v)
        if u in (0,1) or v==0:
            p-=Vector((p.x,p.y,0)).normalized()*.55
        return p
    def cushion(u,v):
        p=pad(u,v)
        if u in (0,1) or v in (0,1):
            p.y-=.53
        return p
    sleeve_start=len(faces)
    patch(side,2,14,10,rect(1100+idx*470,1090,440,423),not idx)
    two_sided.extend(range(sleeve_start,len(faces)))
    patch(cushion,3,19,6,rect(12+idx*1016,1752,984,278),not idx)
    outer=source('Anatomical shoulder strap'+suffix,98,28)
    inner=source('Foam lining'+suffix,92,22)
    def padded(u,v):
        a,b = outer(u,v),inner(u,v)
        return a+(a-b).normalized()*.41
    y=1092+idx*320
    a=patch(padded,4,24,4,rect(12,y,1056,149),True)
    b=patch(inner,4,24,4,rect(12,y+166,1056,127))
    for j in (0,-1):
        for i in range(24):
            q=(a[j][i],a[j][i+1],b[j][i+1],b[j][i])
            # Use edge colours for the narrow return, without crossing UV islands.
            ids=[]
            for k,src in enumerate(q):
                c=coords[q[min(k,3-k)]]
                ids.append(vertex(verts[src]-Vector((300,0,0)),4,
                                  (2048*c[0],2048*c[1]+(k>=2)*(-5 if j==0 else 5))))
            faces.append(ids if j==0 else ids[::-1])
    for i in (0,-1):
        q=(a[0][i],b[0][i],b[-1][i],a[-1][i])
        ids=[vertex(verts[k]-Vector((300,0,0)),4,(12+(i!=0)*1056+(-5 if i==0 else 5)*(j in (1,2)),y+149*(j>=2)))
             for j,k in enumerate(q)]
        faces.append(ids if i==0 else ids[::-1])
    # Dark tension bars join the webbing to each shoulder strap.
    sign=1 if idx else -1
    corners=[Vector((sign*13+1.42*x,15.10+.47*h+.3*y,18.27+.54*h-.28*y))
             for h in (-1,1) for y in (-1,1) for x in (-1,1)]
    for q in [(0,2,3,1),(4,5,7,6),(0,1,5,4),(1,3,7,5),(3,2,6,7),(2,0,4,6)]:
        # Separate the six faces for flat normals and non-degenerate UVs.
        ids=[]
        for k,uvpos in zip(q,[(100,1670),(154,1670),(154,1695),(100,1695)]):
            ids.append(vertex(corners[k],4,(uvpos[0]+1820,uvpos[1])))
        faces.append(ids)
    tail=source('Adjustable tail'+suffix,100,12)
    start=len(faces)
    patch(tail,5,21,2,rect(1100,1533+idx*65,920,52))
    two_sided.extend(range(start,len(faces)))
start=len(faces)
patch(source('Grab handle',100,12),6,20,2,rect(1100,1670,800,60))
two_sided.extend(range(start,len(faces)))

data=bpy.data.meshes.new('Runner world mesh')
data.from_pydata(verts,[],faces)
data.update()
low=bpy.data.objects.new('it_pack_runner',data)
scene.collection.objects.link(low)
uv=data.uv_layers.new(name='Atlas')
for poly in data.polygons:
    poly.use_smooth=True
    for i in poly.loop_indices:
        uv.data[i].uv=coords[data.loops[i].vertex_index]
print('Low faces',len(faces),flush=True)

# Bake the high model's colour with short-range cavity occlusion. No studio
# shadows, highlights or fixed light direction are transferred to the game.
for mat in bpy.data.materials:
    if not mat.use_nodes or mat.name=='Ash grey':continue
    nodes=mat.node_tree.nodes
    bs=nodes.get('Principled BSDF')
    if not bs:continue
    links=mat.node_tree.links
    cavity=nodes.new('ShaderNodeAmbientOcclusion')
    cavity.inputs['Distance'].default_value=1.65
    cavity.samples=4
    shade=nodes.new('ShaderNodeMixRGB')
    shade.blend_type='MULTIPLY'
    shade.inputs[0].default_value=.52 if "production" in sys.argv else .68
    base=bs.inputs['Base Color']
    if base.links:
        links.new(base.links[0].from_socket,shade.inputs[1])
    else:
        shade.inputs[1].default_value=base.default_value
    links.new(cavity.outputs['Color'],shade.inputs[2])
    emit=nodes.new('ShaderNodeEmission')
    emit.inputs[1].default_value=1.38
    links.new(shade.outputs[0],emit.inputs[0])
    links.new(emit.outputs[0],nodes.get('Material Output').inputs[0])
size=1024 if draft else 2048
image=bpy.data.images.new('it_pack_runner',size,size,alpha=False)
mat=bpy.data.materials.new('Runner')
mat.use_nodes=True
data.materials.append(mat)
nodes=mat.node_tree.nodes
tex=nodes.new('ShaderNodeTexImage')
tex.image=image
nodes.active=tex
scene.render.engine='CYCLES'
scene.cycles.samples=2 if draft else 6
bpy.ops.object.select_all(action='DESELECT')
for ob in high:
    ob.select_set(True)
bpy.context.view_layer.objects.active=objects['Packed shell']
bpy.ops.object.convert(target='MESH')
bpy.ops.object.join()
low.select_set(True)
bpy.context.view_layer.objects.active=low
bpy.ops.object.bake(type='EMIT',use_selected_to_active=True,cage_extrusion=1.55,
                    max_ray_distance=3.6,margin=6 if draft else 11,margin_type='EXTEND')
image.filepath_raw=str(stage/'it_pack_runner.png')
image.file_format='PNG'
image.save()
print('Atlas ready',flush=True)

for v,dx in zip(data.vertices,offsets):
    v.co.x-=dx
    # Fold the harness close to the back so the dropped bag sits on the floor.
    if v.co.y>9:
        v.co.y=9+(v.co.y-9)*.39
data.update()
# Tiny ladder-lock bars share a dark fabric swatch on the shoulder lining.
for loop in data.loops:
    uvpoint=uv.data[loop.index].uv
    if 1918/2048<uvpoint.x and 1668/2048<uvpoint.y<1697/2048 and offsets[loop.vertex_index]==300:
        uvpoint.x-=1820/2048
mat.node_tree.links.new(tex.outputs[0],nodes.get('Principled BSDF').inputs['Base Color'])
nodes.get('Principled BSDF').inputs['Roughness'].default_value=.78
for o in bpy.context.selected_objects:
    if o!=low:
        bpy.data.objects.remove(o,do_unlink=True)
studio.hide_render=False
print('Baked',flush=True)

def preview():
    scene.cycles.samples=6
    scene.render.resolution_percentage=52
    for name in ('three','front','harness','side'):
        scene.camera=objects[name]
        scene.render.filepath=str(stage/(name+'.png'))
        bpy.ops.render.render(write_still=True)

if draft:
    preview()
    sys.stdout.flush()
    os._exit(0)

# X-Ray OGF v4, rigid skeleton (one bone, one non-progressive skinned child).
def pack(fmt,*values):
    return struct.pack('<'+fmt,*values)

def chunk(key,payload):
    return pack('II',key,len(payload))+payload

def export():
    # cm -> metres. The bag lies on its harness, with the cargo face up.
    positions=[Vector((v.co.x,12.85-v.co.y,v.co.z-22))*.01 for v in data.vertices]
    lo=Vector(min(p[i] for p in positions) for i in range(3))
    hi=Vector(max(p[i] for p in positions) for i in range(3))
    center=(lo+hi)*.5
    half=(hi-lo)*.5
    def header(kind):
        return chunk(1,pack('BBH10f',4,kind,0,*lo,*hi,*center,half.length))
    data.calc_tangents()
    def axes(p):
        return (p.x,-p.y,p.z)
    vertices={}
    indices=[]
    reverse=set(two_sided)
    for tri in data.loop_triangles:
        # Flip winding for the change of handedness. Flip texture V too.
        for back in range(2 if tri.polygon_index in reverse else 1):
            for i in (tri.loops if back else tri.loops[::-1]):
                loop=data.loops[i]
                uvpoint=uv.data[i].uv
                n=-loop.normal if back else loop.normal
                record=pack('14fI',*positions[loop.vertex_index],*axes(n),
                            *axes(loop.tangent),*axes(-loop.bitangent),uvpoint.x,1-uvpoint.y,0)
                indices.append(vertices.setdefault(record,len(vertices)))
    child=(header(5)+chunk(2,b'inventory_tetris\\it_pack_runner\0models\\model\0')
           +chunk(3,pack('II',1,len(vertices))+b''.join(vertices))
           +chunk(4,pack('I',len(indices))+pack(f'{len(indices)}H',*indices)))
    rotation=(1,0,0,0,1,0,0,0,1)
    bone=pack('I',1)+b'link\0\0'+pack('15f',*rotation,*center,*half)
    # IK data v1. A fixed joint and cloth box exclude the free strap ends.
    mass_center=(0,.111,0)
    physics=(pack('I',1)+b'objects\\clothes\0'+pack('HH',1,0)
             +pack('15f',*rotation,*mass_center,.126,.111,.202)
             +pack('4f',*center,half.length)
             +pack('8f',*center,0,1,0,2*half.y,.21)
             +pack('I',0)+pack('4f',0,0,1,1)*3+pack('2fI3f',1,1,0,0,0,0)
             +pack('10f',0,0,0,0,0,0,10,*mass_center))
    assert len(physics)==248
    visual=header(10)+chunk(9,chunk(0,child))+chunk(13,bone)+chunk(16,physics)
    (stage/'it_pack_runner.ogf').write_bytes(visual)
    print('OGF vertices, triangles, bounds',len(vertices),len(indices)//3,lo,hi,flush=True)

export()
if 'production' in sys.argv:
    key='it_pack_runner'
    subprocess.run(['magick',str(stage/(key+'.png')),'-alpha','off',
                    '-define','dds:compression=dxt1','-define','dds:cluster-fit=true',
                    '-define','dds:mipmaps=11',str(stage/(key+'.dds'))],check=True)
    # Inspect the real texture and compressed shell at the game scale.
    tex.image=bpy.data.images.load(str(stage/(key+'.dds')))
    assert tuple(tex.image.size)==(2048,2048)
    scene.cycles.samples=4
    scene.render.resolution_x=scene.render.resolution_y=460
    scene.render.resolution_percentage=100
    for target,camera in [('three','three'),('back','harness')]:
        scene.camera=objects[camera]
        scene.camera.data.lens=71
        scene.render.filepath=str(stage/(key+'-'+target+'.png'))
        bpy.ops.render.render(write_still=True)
    print('COMPLETE',key,flush=True)
else:
    preview()
sys.stdout.flush()
os._exit(0)
