"""Reduce a field study, bake its details and write one rigid X-Ray visual."""
import math
import os
from pathlib import Path
import struct
import subprocess
import sys

import bmesh
import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Run as a separate background job")
args = sys.argv[sys.argv.index('--')+1:]
stage = Path(args[0]).resolve()
stage.mkdir(parents=True, exist_ok=True)
key = Path(bpy.data.filepath).stem
scene = bpy.context.scene
studio = scene.collection.children[-1]
high = list(bpy.data.objects[key].children)
pack_item = key.startswith('it_pack_')
rig = key.startswith('it_rig_')
hard = key.startswith('it_case_') and key not in ('it_case_hip', 'it_case_medical', 'it_case_docs')
upright = (hard and key != 'it_case_armor') or key == 'it_rig_hunter'
size = 2048 if pack_item else 1024
shells = [o for o in high if o.name.startswith('Canvas shell')]

def simplify(o):
    """Keep structural parts. Surface trim, markings and fasteners project onto these."""
    name = o.name.split('.')[0]
    extent = max(o.dimensions)
    if o.type == 'CURVE':
        return {'Hemp cord': 155, 'Aluminium upright': 150, 'Folding handle': 120,
                'Recessed handle': 120, 'Brass belt buckle': 112, 'Closure': 72}.get(name)
    if name == 'Canvas shell':
        # Divide the shell budget by apparent size, including the small lumbar pads.
        weights = [max(p.dimensions)**.84 for p in shells]
        return int(min(2100 if pack_item or rig else 1400, (3950 if pack_item else (2690 if rig else 1930))*weights[shells.index(o)]/sum(weights)))
    if name in ('Weather flap','Foldover flap'):
        return 72 if pack_item or rig else 108
    if name == 'Bound strap':
        return min(70, max(16 if o.get('construction') else 6, int(1.55*extent)))
    if name in ('Waist webbing','Wool bedroll'):
        return 104 if name=='Waist webbing' else 400
    if name in ('Wraparound band','Bedroll strap'):
        return 54
    if name in ('Side release','Snap','Rivet','Slot','Tooth','Slider','Zip tooth',
                'Stencil band','Zip tape','Padded strap keeper','Folded tail'):
        return None
    if len(o.data.vertices)==8:
        if min(o.dimensions)<.10 or extent < 1:
            return None
        return 12
    if len(o.data.vertices)==48:
        if name == 'Pin' and (extent<2.1 or sorted(o.dimensions)[1]<.62):
            return None
        return {'Blanket end':76,'Leather spine':44,'Grip':28,'Hinge knuckle':16}.get(name,20)
    return None

def reduce_geometry():
    # Decimate the mid-surfaces before adding thickness to straps and flaps.
    copies=[]
    for src in high:
        budget=simplify(src)
        if not budget:
            continue
        o=src.copy()
        scene.collection.objects.link(o)
        copies.append(o)
        name=o.name.split('.')[0]
        if o.type=='CURVE':
            o.data=src.data.copy()
            o.data.bevel_resolution=0
            if name=='Hemp cord':
                o.data.bevel_depth*=1.22
            bm=bpy.context.evaluated_depsgraph_get()
            mesh=o.evaluated_get(bm).to_mesh()
            count=len(mesh.loop_triangles)
            o.evaluated_get(bm).to_mesh_clear()
        else:
            count=len(o.data.loop_triangles)
        if count==12:
            if o.modifiers and o.modifiers[0].width>=.38:
                o.modifiers[0].segments=2 if o.modifiers[0].width>=1.1 else 1
            else:
                o.modifiers.clear()
            continue
        if name=='Canvas shell':
            # The loft ends converge in the study. Weld and cap the poles
            # before reduction so a boundary cannot retreat into the panel.
            o.data=src.data.copy()
            bm=bmesh.new()
            bm.from_mesh(o.data)
            bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.006)
            bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary])
            bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
            bm.to_mesh(o.data)
            bm.free()
            smooth=o.modifiers.new('Soften small creases','SMOOTH')
            smooth.factor=.66
            smooth.iterations=4
        if o.modifiers and o.modifiers[0].type=='BEVEL':
            o.modifiers.clear()
        if count>budget:
            dec=o.modifiers.new('Silhouette','DECIMATE')
            dec.ratio=budget/count
            dec.use_collapse_triangulate=True
            if o.modifiers[0].type=='SOLIDIFY':
                o.modifiers.move(len(o.modifiers)-1,0)
    graph=bpy.context.evaluated_depsgraph_get()
    result=bmesh.new()
    for o in copies:
        ev=o.evaluated_get(graph)
        geo=ev.to_mesh()
        geo.transform(ev.matrix_world)
        result.from_mesh(geo)
        ev.to_mesh_clear()
    for o in copies:
        bpy.data.objects.remove(o,do_unlink=True)
    bmesh.ops.remove_doubles(result, verts=list(result.verts),dist=.0002)
    bmesh.ops.triangulate(result,faces=list(result.faces))
    bmesh.ops.delete(result,geom=[f for f in result.faces if f.calc_area()<1e-7],context='FACES')
    bmesh.ops.recalc_face_normals(result,faces=list(result.faces))
    for f in result.faces:
        f.smooth=True
        f.material_index=0
    for e in result.edges:
        e.smooth=e.calc_face_angle(2)<.83
    mesh=bpy.data.meshes.new(key)
    result.to_mesh(mesh)
    result.free()
    mesh.update()
    print('Reduced',key,len(mesh.loop_triangles),flush=True)
    return mesh

def atlas(data):
    low=bpy.data.objects.new('World',data)
    scene.collection.objects.link(low)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=low
    low.select_set(True)
    data.uv_layers.new(name='Atlas')
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.07, island_margin=4/size, margin_method='FRACTION',
                             area_weight=.4, correct_aspect=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    print('Unwrapped',flush=True)
    return low

data=reduce_geometry()
low=atlas(data)
studio.hide_render=True

# Bake the high model's colour with short-range cavity occlusion. No studio
# shadows, highlights or fixed light direction are transferred to the game.
for mat in bpy.data.materials:
    if not mat.use_nodes or mat.name=='Ash grey' or not mat.users:continue
    nodes=mat.node_tree.nodes
    bs=nodes.get('Principled BSDF')
    if not bs:continue
    links=mat.node_tree.links
    cavity=nodes.new('ShaderNodeAmbientOcclusion')
    cavity.inputs['Distance'].default_value=1.65
    cavity.samples=3
    shade=nodes.new('ShaderNodeMixRGB')
    shade.blend_type='MULTIPLY'
    shade.inputs[0].default_value=.52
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
image=bpy.data.images.new(key,size,size,alpha=False)
mat=bpy.data.materials.new('World')
mat.use_nodes=True
data.materials.append(mat)
nodes=mat.node_tree.nodes
tex=nodes.new('ShaderNodeTexImage')
tex.image=image
nodes.active=tex
scene.render.engine='CYCLES'
scene.cycles.samples=4
bpy.ops.object.select_all(action='DESELECT')
for ob in high:
    ob.select_set(True)
bpy.context.view_layer.objects.active=high[0]
bpy.ops.object.convert(target='MESH')
bpy.ops.object.join()
low.select_set(True)
bpy.context.view_layer.objects.active=low
bpy.ops.object.bake(type='EMIT',use_selected_to_active=True,cage_extrusion=0.86 if pack_item else .71,
                    max_ray_distance=2.15,margin=4,margin_type='EXTEND')
image.filepath_raw=str(stage/(key+'.png'))
image.file_format='PNG'
image.save()
print('Atlas ready',flush=True)


def pack(fmt,*values):
    return struct.pack('<'+fmt,*values)

def chunk(number,payload):
    return pack('II',number,len(payload))+payload

def export():
    # Keep the case base down. Lay fabric items and the tall armour case on
    # their backs. Fold the soft harness closer to the body for a ground drop.
    def axes(p):
        return (p.x,p.z,p.y) if upright else (p.x,-p.y,p.z)
    if rig and not upright:
        for v in data.vertices:
            v.co.y*=.60
    if pack_item:
        rear=max(v.co.y for v in data.vertices)-12
        for v in data.vertices:
            if v.co.y>rear:
                v.co.y=rear+(v.co.y-rear)*.39
    if 'production' in args:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        from seat import seat
        seat(data)
    data.update()
    points=[Vector(axes(v.co))*.01 for v in data.vertices]
    lo,hi=[Vector(fn(p[i] for p in points) for i in range(3)) for fn in (min,max)]
    origin=Vector(((hi.x+lo.x)*.5,lo.y,(hi.z+lo.z)*.5))
    lo-=origin
    hi-=origin
    center=(lo+hi)*.5
    half=(hi-lo)*.5
    def header(kind):
        return chunk(1,pack('BBH10f',4,kind,0,*lo,*hi,*center,half.length))
    data.calc_tangents()
    uv=data.uv_layers.active.data
    vertices={}
    indices=[]
    for tri in data.loop_triangles:
        # Mirrored coordinates reverse winding. The texture V axis also flips.
        for i in tri.loops[::-1]:
            loop=data.loops[i]
            n=loop.normal
            t=loop.tangent
            b=-loop.bitangent
            if min(t.length,b.length)<.9:
                t=n.orthogonal().normalized()
                b=t.cross(n)
            u,v=uv[i].uv
            record=pack('14fI',*(points[loop.vertex_index]-origin),*axes(n),
                        *axes(t),*axes(b),max(0,min(1,u)),max(0,min(1,1-v)),0)
            indices.append(vertices.setdefault(record,len(vertices)))
    assert 0<len(indices)<=24000 and len(vertices)<=65535
    child=(header(5)+chunk(2,b'inventory_tetris\\'+key.encode()+b'\0models\\model\0')
           +chunk(3,pack('II',1,len(vertices))+b''.join(vertices))
           +chunk(4,pack('I',len(indices))+pack(f'{len(indices)}H',*indices)))
    rotation=(1,0,0,0,1,0,0,0,1)
    bone=pack('I',1)+b'link\0\0'+pack('15f',*rotation,*center,*half)
    material=b'objects\\metal_box' if hard else b'objects\\clothes'
    fit=(.96,.97,.94) if hard else (.88,.92,.84)
    box=Vector(a*b for a,b in zip(half,fit))
    mass_center=(0,box.y,0)
    physics=(pack('I',1)+material+b'\0'+pack('HH',1,0)
             +pack('15f',*rotation,*mass_center,*box)
             +pack('4f',*center,half.length)
             +pack('8f',*center,0,1,0,2*half.y,max(half.x,half.z))
             +pack('I',0)+pack('4f',0,0,1,1)*3+pack('2fI3f',1,1,0,0,0,0)
             +pack('10f',0,0,0,0,0,0,10,*mass_center))
    visual=header(10)+chunk(9,chunk(0,child))+chunk(13,bone)+chunk(16,physics)
    (stage/(key+'.ogf')).write_bytes(visual)
    print('OGF',key,len(vertices),len(indices)//3,hi-lo,flush=True)
    return origin

origin=export()
subprocess.run(['magick',str(stage/(key+'.png')),'-alpha','off',
                    '-define','dds:compression=dxt1','-define','dds:cluster-fit=true',
                    '-define',f'dds:mipmaps={size.bit_length()-1}',str(stage/(key+'.dds'))],check=True)
if 'preview' in args:
    # Decode the shipped buffers and feed them back to the original studio.
    sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
    from package import ogf_chunks
    root=ogf_chunks((stage/(key+'.ogf')).read_bytes())
    ch=ogf_chunks(ogf_chunks(root[9])[0])
    rows=list(struct.iter_unpack('<14fI',ch[3][8:]))
    indices=list(struct.iter_unpack('<3H',ch[4][4:]))
    for o in bpy.context.selected_objects:
        if o!=low:
            bpy.data.objects.remove(o,do_unlink=True)
    def inverse(p):
        return (p[0],p[2],p[1]) if upright else (p[0],-p[1],p[2])
    mesh=bpy.data.meshes.new('Round trip')
    mesh.from_pydata([inverse((Vector(p[:3])+origin)*100) for p in rows],[],[f[::-1] for f in indices])
    uv=mesh.uv_layers.new()
    for loop in mesh.loops:
        p=rows[loop.vertex_index]
        uv.data[loop.index].uv=(p[12],1-p[13])
    for f in mesh.polygons:
        f.use_smooth=True
    mesh.normals_split_custom_set_from_vertices([inverse(p[3:6]) for p in rows])
    mesh.materials.append(mat)
    low.data=mesh
    tex.image=bpy.data.images.load(str(stage/(key+'.dds')))
    assert tuple(tex.image.size)==(size,size)
    mat.node_tree.links.new(tex.outputs[0],nodes.get('Principled BSDF').inputs['Base Color'])
    nodes.get('Principled BSDF').inputs['Roughness'].default_value=.78
    studio.hide_render=False
    scene.cycles.samples=4
    scene.render.resolution_percentage=56
    scene.render.resolution_x=scene.render.resolution_y=820
    for angle in ('three','back'):
        scene.camera=bpy.data.objects[angle]
        scene.render.filepath=str(stage/(key+'-'+angle+'.png'))
        bpy.ops.render.render(write_still=True)
print('COMPLETE',key,flush=True)
os._exit(0)
