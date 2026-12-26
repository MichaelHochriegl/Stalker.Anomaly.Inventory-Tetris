if fitted: root=root/'weathered'
group('Studio   /   cameras and lights')
floor=material('Ash grey',['474643','504f4c','555552'],grain=.15,scale=.13)
def cove(t,v):
    a=2*pi*t
    r=176+76*sin(v*pi/2)
    return (r*sin(a),r*cos(a),76*(1-cos(v*pi/2))+.01+130*v**7)
grid('Backdrop',cove,120,40,floor,True)
mesh('Studio floor',[(-8000,-8000,-.015),(8000,-8000,-.015),(8000,8000,-.015),(-8000,8000,-.015)],[(0,1,2,3)],floor,False)
sc.world=bpy.data.worlds.new('Soft fill');sc.world.use_nodes=True
sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.49,.51,.55,1)
sc.world.node_tree.nodes['Background'].inputs[1].default_value=.35
bs_floor=floor.node_tree.nodes.get('Principled BSDF')
bs_floor.inputs['Emission Color'].default_value=(.092,.1,.112,1)
geo=floor.node_tree.nodes.new('ShaderNodeNewGeometry')
geo.location=(-400,-920)
dist=floor.node_tree.nodes.new('ShaderNodeVectorMath')
dist.operation='LENGTH';dist.location=(-200,-900)
ramp=floor.node_tree.nodes.new('ShaderNodeMapRange')
ramp.location=(20,-900)
ramp.inputs['From Min'].default_value=22
ramp.inputs['From Max'].default_value=180
floor.node_tree.links.new(geo.outputs['Position'],dist.inputs[0])
floor.node_tree.links.new(dist.outputs['Value'],ramp.inputs['Value'])
floor.node_tree.links.new(ramp.outputs[0],bs_floor.inputs['Emission Strength'])
def aim(o,p,q):o.location=p;o.rotation_euler=(V(q)-V(p)).to_track_quat('-Z','Y').to_euler()
def light(name,p,size,power,rgb):
    d=bpy.data.lights.new(name,'AREA');d.shape='DISK';d.size=size;d.energy=power;d.color=rgb
    o=add(name,d);aim(o,p,(0,0,20))
light('Window',(-56,-39,76),35,142000,(1,.90,.79))
light('Fill',(51,-39,45),45,28500,(.92,.93,1))
light('Edge',(22,39,69),38,119000,(1,.88,.71))
light('Softbox',(14,-69,25),56,12800,(.94,.97,1))
light('Bounce',(-53,46,36),36,55000,(.84,.9,1))
cams={}
def camera(name,p,target,lens):
    d=bpy.data.cameras.new(name);d.lens=lens;d.clip_end=1600
    cam=add(name,d);aim(cam,p,target);cams[name]=cam

sc.render.engine='CYCLES'
sc.cycles.max_bounces=4
sc.cycles.diffuse_bounces=2
sc.cycles.use_denoising=True
sc.view_settings.look='AgX - Medium High Contrast'
sc.view_settings.exposure=-.63
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGB'
sc.render.resolution_percentage=100
sc.render.resolution_x=sc.render.resolution_y=920
sc.render.filepath='//../renders/'+slug+'-'
sc.cycles.samples=14
bpy.context.view_layer.update()
pieces=[o for c in sc.collection.children if c !=col for o in c.objects]
graph=bpy.context.evaluated_depsgraph_get()
points=[]
for obj in pieces:
    ev=obj.evaluated_get(graph)
    if obj.type=='MESH':
        points.extend(ev.matrix_world@v.co for v in ev.data.vertices[:][::max(1,len(ev.data.vertices)//360)])
    elif obj.type=='CURVE':
        geom=ev.to_mesh()
        if geom:
            points.extend(ev.matrix_world@v.co for v in geom.vertices[:][::max(1,len(geom.vertices)//260)])
            ev.to_mesh_clear()
def bounds(v):
    return [V(f(p[i] for p in v) for i in range(3)) for f in (min,max)]
lo,hi=bounds(points)
pivot=add(slug,None)
col.objects.unlink(pivot)
sc.collection.objects.link(pivot)
for obj in pieces:obj.parent=pivot
scale=44/max(hi-lo)
pivot.scale=(scale,)*3
pivot.location=V((-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z))*scale
points=[p*scale+pivot.location for p in points]
# Frame with the true perspective extents, including loose webbing.
for key,vec in [('three',(-.57,-1,.37)),('front',(.04,-1,.124)),('back',(.68,1,.48))]:
    if slug.startswith('it_case_') and slug!='it_case_hip':
        vec={'front':(.04,-1,.29),'three':(.51,-1,.565),'back':(-.74,1,.68)}[key]
    axis=V(vec).normalized()
    right=Z.cross(axis).normalized();up=axis.cross(right)
    distance=145
    target=V((0,0,(hi.z-lo.z)*scale*.49))
    for _ in range(2):
        ps=[p-target for p in points]
        xr=[p.dot(right)*distance/(distance-p.dot(axis)) for p in ps]
        yr=[p.dot(up)*distance/(distance-p.dot(axis)) for p in ps]
        target+=right*((max(xr)+min(xr))*.5)+up*((max(yr)+min(yr))*.5)
    span=max(max(xr)-min(xr),max(yr)-min(yr))
    camera(key,target+axis*distance,target,36*distance/(span*1.16))
if fitted:
    def macro(key,point,offset,span):
        target=V(point)*scale+pivot.location
        vector=V(offset).normalized()
        camera(key,target+vector*102*scale,target,36*102/span)
    if slug=='it_pack_freighter':
        macro('clasp',(-13,-14,54.1),(-.98,-1,.38),16.7)
        macro('flap',(-20.45,-1.7,30.7),(-1,-.82,.38),20)
    if slug=='it_pack_orderly':
        macro('detail',(-6.1,-13,32.5),(-.55,-1,.32),21.1)
    if slug=='it_pack_trapper':
        macro('detail',(-7,-12.1,29),(-.54,-1,.48),20.2)
    if slug=='it_rig_smersh':
        macro('detail',(-12.2,-5.7,13.4),(-.48,-1,.54),23)
    if slug=='it_case_ammo':
        macro('detail',(0,-7.2,15.87),(.58,-1,.44),15.6)
sc.camera=cams['three']
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.region_3d.view_distance=84
            space.region_3d.view_location=(0,0,22)
            space.region_3d.view_rotation=sc.camera.rotation_euler.to_quaternion()
            space.shading.color_type='MATERIAL'
            space.overlay.show_overlays=False
            space.clip_end=2000
# Keep the item at physical size and scale the rig of lights instead.
for obj in col.objects:
    obj.location/=scale
    if obj.type=='LIGHT':
        obj.data.energy/=scale**2
        obj.data.size/=scale
    elif obj.type=='MESH':
        obj.scale/=scale
pivot.location/=scale
pivot.scale=(1,1,1)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_location/=scale
            area.spaces.active.region_3d.view_distance/=scale
bpy.context.view_layer.update()
print('Study',slug,len(pieces),'objects',hi-lo,flush=True)
draft='draft' in args
out=Path('/tmp/it-models/drafts') if draft else root/'renders'
out.mkdir(parents=True,exist_ok=True)
if not draft:
    if 'production' in args:
        root=Path(args[args.index('production')+1])
    (root/'scenes').mkdir(exist_ok=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'scenes'/(slug+'.blend')),compress=True,relative_remap=False)
if 'production' not in args:
    for key in cams:
        if key not in args and any(a in cams for a in args):continue
        sc.camera=cams[key]
        sc.render.resolution_x=sc.render.resolution_y=440 if draft else (880 if key=='three' else 676)
        sc.cycles.samples=4 if draft else (10 if key=='three' else 6)
        if fitted and not draft:
            sc.render.resolution_x=sc.render.resolution_y=1180 if key=='three' else 900
            sc.cycles.samples=16 if key=='three' else 12
        sc.render.filepath=str(out/(slug+'-'+key+'.png'))
        bpy.ops.render.render(write_still=True)
    print('COMPLETE',slug,flush=True)
    os._exit(0)
