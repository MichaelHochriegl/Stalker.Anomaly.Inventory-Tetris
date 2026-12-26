"""Weather layers for the second Field kit studies. Scene units are centimetres."""
# Muted dyes and old brass. Retain the original weave and bump detail.
def dye(mat,colors):
    ramp=next(n for n in mat.node_tree.nodes if n.type=='VALTORGB')
    palette=colors.split()
    assert len(palette)==len(ramp.color_ramp.elements)
    for elem,color in zip(ramp.color_ramp.elements,palette):
        elem.color=rgb(color)
    mat.diffuse_color=rgb(palette[len(palette)//2])

runner_gear=slug=='it_pack_runner'
if runner_gear:
    dye(blue,'443725 2c2b28 30383e 384755 495560 636867 8a7a65')
    dye(gusset,'24211d 1e2529 303a45 424b52 686157')
    dye(gold,'534027 836126 ab7d30 c59e57 d9bd79')
else:
    dye(red,'261b18 352021 482626 5b302f 6c3b39 814e45 987463')
    dye(rust,'271d19 392121 462626 5d322f 73423d 905852 b38974')
    dye(cream,'584633 807262 9e927c b6ab90 cbbfa2')
    dye(tan,'332a1f 4d402d 675a43 887655 998567 ab9a7a b8ab8d')
    dye(khaki,'302b20 413b2b 574e37 6c6147 817258 958465 a1977e')
    dye(leather,'1e1411 302018 422c20 513427 69472f 81583c 996f50')
    dye(aged,'301f16 54402b 7d6036 947948 bea067')
    dye(moss,'1f241d 2b3026 383e2c 454b34 555b44 686c51 837859')
    dye(drab,'251f19 2a2a20 3b3d2c 464933 58573e 69644f 807359')
dye(thread,'4b4232 796d57 a49273')
if kind=='case' and slug!='it_case_hip':
    dye(ox,'301e17 42241d 602d24 793d30 8d523d a67150')
    dye(olive,'1d241f 282e24 353d2b 494e35 5c614d 786e51')
    dye(yellow,'52422b 785727 9e7b3b bb964f d7ba7d')

def patinate(m):
    nt=m.node_tree
    bs=nt.nodes.get('Principled BSDF')
    if not bs or not bs.inputs['Base Color'].links:return
    fabric=m.name.startswith(('Canvas','Slate','Storm','Coal','Mud','Spacer','Frayed'))
    skin=not runner_gear and m in (leather,hide)
    painted=m.name.startswith(('Old enamel','Gunmetal','Red lacquer','Sand finish','Enamel /'))
    alloy=m in (steel,brass) or (not runner_gear and m in (silver,aged))
    stencil=m.name=='Faded yellow'
    plastic=m==rubber
    if not (skin or fabric or painted or alloy or plastic or stencil):return
    nodes=nt.nodes
    def node(k,x,y):
        n=nodes.new('ShaderNode'+k)
        n.location=(x,y)
        return n
    def bind(v,socket):
        if isinstance(v,str):socket.default_value=rgb(v)
        elif isinstance(v,(float,int)):socket.default_value=v
        else:nt.links.new(v,socket)
    def mathop(op,a,b,x,y):
        n=node('Math',x,y)
        n.operation=op
        bind(a,n.inputs[0]);bind(b,n.inputs[1])
        return n.outputs[0]
    def scale(a,b,x,y):
        return mathop('MULTIPLY',a,b,x,y)
    def addval(a,b,x,y):
        return mathop('ADD',a,b,x,y)
    def smooth(signal,lo,hi,x,y):
        n=node('MapRange',x,y);n.clamp=True
        n.interpolation_type='SMOOTHSTEP'
        bind(signal,n.inputs[0]);bind(lo,n.inputs[1]);bind(hi,n.inputs[2])
        return n.outputs[0]
    def blend(a,b,t,x,y,mode='MIX'):
        n=node('MixRGB',x,y);n.blend_type=mode
        for i,k in enumerate((t,a,b)):bind(k,n.inputs[i])
        return n.outputs[0]
    bs.location=(3210,460)
    nodes.get('Material Output').location=(3540,460)
    geom=node('NewGeometry',-1520,-1730)
    coord=geom.outputs['Position']
    def noise(s,de,y,position=coord):
        n=node('TexNoise',-1150,y)
        bind(position,n.inputs[0]);n.inputs['Scale'].default_value=s
        n.inputs['Detail'].default_value=de;n.inputs['Roughness'].default_value=.676
        return n.outputs[0]
    def vector(v,y):
        n=node('VectorMath',-1410,y);n.operation='MULTIPLY'
        bind(coord,n.inputs[0]);n.inputs[1].default_value=v
        return n.outputs[0]
    def zpart(v,y):
        n=node('SeparateXYZ',-1100,y)
        bind(v,n.inputs[0])
        return n.outputs['Z']
    pigment=bs.inputs['Base Color'].links[0].from_socket
    coarse=noise(.145,5,-1390)
    fleck=noise(1.76,5,-1800)
    fine=noise(9.7,3,-2210)
    runs=noise(.63,6,-2630,vector((1.2,1.2,.183),-2590))
    altitude=zpart(coord,-3080)
    slope=zpart(geom.outputs['Normal'],-3260)
    # Intersect a broken tide line with gravity-driven runs and soil splatter.
    span={'pack':8.6,'rig':5.4,'case':3.5}.get(kind,3.8)
    waterline=addval(scale(altitude,1/span,-740,-3000),scale(coarse,4.7,-740,-2800),-510,-3000)
    grime=smooth(addval(waterline,scale(fleck,1.68,-490,-2730),-275,-2920),4.61,3.17,-40,-2880)
    dried=smooth(addval(waterline,scale(fleck,1.44,-490,-3330),-275,-3300),4.71,3.84,-40,-3250)
    leak=smooth(addval(scale(runs,.58,-760,-2390),scale(coarse,.42,-760,-2190),-520,-2300),.532,.694,-280,-2280)
    stains=smooth(coarse,.32,.615,-520,-1500)
    col=blend(pigment,'534532',scale(stains,.38,120,-1580),640,380,'MULTIPLY')
    col=blend(col,'362b21',scale(leak,.66 if painted else .47,240,-2330),890,380,'MULTIPLY')
    # Irregular fading on upward-facing fabric and chafing along raised folds.
    top=smooth(slope,.08,.91,-710,-3500)
    cloud=smooth(coarse,.43,.664,-750,-1280)
    fade=scale(cloud,addval(.073,scale(top,.18,-92,-3520),162,-3510),422,-3510)
    col=blend(col,'968165' if skin else '978e74',fade,1130,380)
    edge=mathop('SUBTRACT',geom.outputs['Pointiness'],.5,-690,-1840)
    chips=addval(scale(edge,2.32 if painted else 1.65,-404,-1840),fleck,-139,-1830)
    # Scattered flaking and worn enamel at the lip of the tin.
    if m.name=='Old enamel / olive' and slug=='it_case_ammo':
        # The edges where the can rubs other gear are most exposed.
        xyz=node('SeparateXYZ',-1100,-4130)
        bind(coord,xyz.inputs[0])
        def absdist(v,x,y):
            return mathop('ABSOLUTE',v,0,x,y)
        lip=absdist(addval(altitude,-17.07,-720,-3790),-490,-3800)
        vertical=smooth(absdist(xyz.outputs[0],-716,-4270),8.9,10.36,-466,-4270)
        vertical=scale(vertical,smooth(absdist(xyz.outputs[1],-710,-4570),5.86,7.37,-453,-4550),-196,-4380)
        edge_band=smooth(lip,1.08,.32,-185,-4090)
        chips=addval(chips,scale(addval(vertical,edge_band,92,-4150),.089,346,-4190),639,-4210)
    if stencil:
        flake=smooth(addval(fine,scale(fleck,.62,315,-2170),570,-2040),.912,1.03,820,-1950)
        col=blend(col,"353829",flake,1500,410)
    elif alloy or painted or plastic:
        patch=smooth(chips,.658 if painted else .652,.718,103,-1790)
        exposed=smooth(chips,.704 if painted else .712,.775,350,-1790)
        patina=blend('361f14','8a4c26',smooth(coarse,.41,.62,330,-1430),580,-1460)
        oxide='605240' if plastic else patina
        col=blend(col,oxide,scale(patch,.79 if painted else .48,748,-1810),1350,380)
        metal_color='858078' if painted else ('736e60' if plastic else 'aca18e')
        col=blend(col,metal_color,scale(exposed,.87 if painted else .44,996,-1770),1570,380)
        if painted:
            bind(addval(.49,scale(patch,.27,1930,-995),2270,-1010),bs.inputs['Roughness'])
    else:
        rubbed=smooth(chips,.605,.765,260,-1720)
        col=blend(col,'aa8358' if skin else '9c8966',scale(rubbed,.325 if skin else .13,727,-1670),1400,380)
        if skin:
            cracks=node('TexVoronoi',-485,-3780)
            cracks.feature='DISTANCE_TO_EDGE'
            bind(vector((1.15,1.1,.42),-3780),cracks.inputs[0])
            cracks.inputs['Scale'].default_value=3.72
            fissures=smooth(cracks.outputs[0],.053,.009,122,-3780)
            col=blend(col,'37251a',scale(fissures,rubbed,561,-3730),1650,380,'MULTIPLY')
    dust=blend('413424','786346',smooth(fine,.31,.681,1307,-2530),1590,-2410)
    col=blend(col,dust,scale(dried,.45,1730,-2160),1940,380)
    # Granular earth across the base. Dark wet soil collects inside old dry traces.
    soil=blend('211d16','5e4932',smooth(fleck,.36,.665,1244,-2760),1724,-2720)
    col=blend(col,soil,scale(grime,.88,1880,-2380),2200,380)
    spots=smooth(addval(fine,scale(fleck,.61,1047,-3060),1300,-3040),1.03,1.145,1524,-3050)
    col=blend(col,'281f18',scale(spots,addval(.28,scale(dried,.72,1880,-3180),2110,-3150),2380,-2810),2440,380)
    # A thin band of dirt at seams. Short range keeps studio lighting out of it.
    ao=node('AmbientOcclusion',1860,-570)
    ao.inputs['Distance'].default_value=.82
    ao.samples=4
    col=blend(col,'392c1f',scale(smooth(ao.outputs['AO'],.99,.40,2110,-590),.56,2410,-630),2690,380,'MULTIPLY')
    bind(col,bs.inputs['Base Color'])
    bump=node('Bump',2780,-550)
    bump.inputs['Strength'].default_value=.38
    bump.inputs['Distance'].default_value=.092 if painted else .045
    bind(scale(fleck,patch if painted else grime,2400,-955),bump.inputs['Height'])
    if bs.inputs['Normal'].links:bind(bs.inputs['Normal'].links[0].from_socket,bump.inputs['Normal'])
    bind(bump.outputs[0],bs.inputs['Normal'])

for mat in list(bpy.data.materials):
    if mat.users:patinate(mat)
