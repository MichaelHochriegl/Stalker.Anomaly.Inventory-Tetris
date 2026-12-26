"""Build the standalone Runner study with Blender 5, in centimetres.
blender -b --factory-startup -P build_runner.py -- save front three harness side detail
Use 'draft' with any camera names to preview at lower resolution.
"""
import bpy, sys, os, random
from math import sin, cos, pi, exp, sqrt, atan2
from mathutils import Vector as V
from pathlib import Path
root=Path(__file__).resolve().parent
if not bpy.app.background:
    raise RuntimeError('Run in a separate Blender background process to protect open scenes.')
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
fitted='weathered' in args
random.seed(54)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.unit_settings.system='METRIC'
sc.unit_settings.length_unit='CENTIMETERS'
sc.unit_settings.scale_length=.01
def group(name):
    global col
    col=bpy.data.collections.new(name)
    sc.collection.children.link(col)
def add(name,data):
    o=bpy.data.objects.new(name,data)
    col.objects.link(o)
    return o
def mesh(name,verts,faces,m,smooth=True):
    data=bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    data.update()
    data.materials.append(m)
    for p in data.polygons:p.use_smooth=smooth
    return add(name,data)
def grid(name,f,nu,nv,m,loop=False,flip=False):
    a=nu if loop else nu+1
    vs=[f(i/nu,j/nv) for j in range(nv+1) for i in range(a)]
    fs=[]
    for j in range(nv):
        for i in range(nu):
            k=i+a*j;l=(i+1)%a+a*j
            face=(k,l,l+a,k+a)
            fs.append(face[::-1] if flip else face)
    return mesh(name,vs,fs,m)
def bevel(o,r):
    mod=o.modifiers.new('Soft edges','BEVEL')
    mod.width=r;mod.segments=3
    mod.harden_normals=True
    o.modifiers.new('Normals','WEIGHTED_NORMAL')
    return o
def thick(o,w):
    md=o.modifiers.new('Edge thickness','SOLIDIFY')
    md.thickness=w;md.offset=0
    return o
def lines(name,paths,r,m,res=1):
    c=bpy.data.curves.new(name,'CURVE')
    c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=res;c.use_fill_caps=True
    for path in paths:
        s=c.splines.new('POLY');s.points.add(len(path)-1)
        for p,q in zip(s.points,path):p.co=(*q,1)
    c.materials.append(m)
    return add(name,c)
def seq(f,n=80,a=0,b=1):return [V(f(a+(b-a)*i/n)) for i in range(n+1)]
def line(name,f,r,m,n=80):return lines(name,[seq(f,n)],r,m)
def sample(f,step):
    ps=seq(f,160);out=[ps[0]];d=step
    for a,b in zip(ps,ps[1:]):
        l=(b-a).length
        while d<=l:
            out.append(a.lerp(b,d/l));d+=step
        d-=l
    return out
def sew(f,m=None,r=.022,step=.34):
    ps=sample(f,step/3)
    if len(ps)>3:lines('Lockstitch',[ps[i:i+3] for i in range(0,len(ps)-2,3)],r,m or thread,0)
def clamp(t):return max(0,min(1,t))
def mix(a,b,t):return a+(b-a)*t
def G(x):return exp(-x*x)
def cat(ps,t):
    v=clamp(t)*(len(ps)-1)
    i=min(int(v),len(ps)-2);a,b,c,d=ps[max(0,i-1)],ps[i],ps[i+1],ps[min(len(ps)-1,i+2)]
    x=v-i
    return b+.5*x*((c-a)+x*((2*a-5*b+4*c-d)+x*(3*(b-c)+d-a)))
def spline(ps):
    pts=list(map(V,ps))
    return lambda t:cat(pts,t)
def rgb(h):return tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
def material(name,colors,rough=.75,metal=0,grain=1,scale=.65):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=rgb(colors[len(colors)//2])
    tree=m.node_tree; nodes=tree.nodes
    def node(k,x,y):
        a=nodes.new('ShaderNode'+k);a.location=(x,y);return a
    def link(a,b):tree.links.new(a,b)
    bs=nodes.get('Principled BSDF');bs.location=(500,0)
    nodes.get('Material Output').location=(820,0)
    bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
    bs.inputs['Specular IOR Level'].default_value=.28
    if len(colors)==1:
        bs.inputs['Base Color'].default_value=rgb(colors[0]);return m
    coord=node('TexCoord',-1200,0).outputs['Object']
    def noise(s,det,y):
        n=node('TexNoise',-970,y)
        n.inputs['Scale'].default_value=s;n.inputs['Detail'].default_value=det
        n.inputs['Roughness'].default_value=.64;link(coord,n.inputs[0]);return n.outputs[0]
    def blend(a,b,t,x,y):
        k=node('MixRGB',x,y);k.inputs[0].default_value=t;link(a,k.inputs[1]);link(b,k.inputs[2])
        return k.outputs[0]
    p=noise(scale,5,440);q=noise(9,2,80);fine=noise(20,1,-250)
    pat=blend(blend(p,q,.34,-660,400),fine,.34,-430,250)
    if name.startswith(('Slate','Storm','Coal','Mud','Spacer')):
        # Tight basket weave
        bands=[]
        for i,axis in enumerate(('X','Z')):
            w=node('TexWave',-960,-540-390*i)
            w.bands_direction=axis
            w.inputs['Scale'].default_value=6.1
            w.inputs['Distortion'].default_value=.52
            link(coord,w.inputs['Vector']);bands.append(w.outputs[0])
        cross=blend(*bands,.5,-680,-670)
        pat=blend(pat,cross,.077,-250,510)
        fine=blend(fine,cross,.54,-610,-340)
    ramp=node('ValToRGB',-170,360);link(pat,ramp.inputs[0]);el=ramp.color_ramp.elements
    el.remove(el[1])
    for i,c in enumerate(colors):
        pos=.31+.38*i/(len(colors)-1)
        e=el.new(pos) if i else el[0];e.position=pos;e.color=rgb(c)
    link(ramp.outputs[0],bs.inputs['Base Color'])
    bump=node('Bump',180,-130);bump.inputs['Strength'].default_value=.52*grain
    bump.inputs['Distance'].default_value=.047*grain
    link(blend(q,fine,.67,-380,-220),bump.inputs['Height']);link(bump.outputs[0],bs.inputs['Normal'])
    return m
blue=material('Slate   /   washed nylon',['604527','312e2c','363d45','3d4958','475360','656666','968472'],scale=1.95)
gusset=material('Storm   /   waxed nylon',['312c27','252a31','343f4c','474e56','6e6658'],scale=1.2)
trim=material('Faded cotton binding',['332e2b','434854','65696c','958773'])
base=material('Mud   /   ballistic base',['191918','262628','36393c','63584a','988464'],scale=.89)
web=material('Coal   /   webbing',['161416','1c1c1d','242326','322f2c','453f38'],grain=.75)
rib=material('Nylon selvage',['242020','343332','49403a'])
thread=material('Dusty thread',['565042','938677','c1b196'])
dark=material('Seam shadow',['101013'])
rubber=material('Phosphate   /   moulded acetal',['181717','2c2b2c','595444'],.42,.09,.3)
steel=material('Blackened zinc',['1c1917','5e574c','b5ad99'],.36,.74,.5)
brass=material('Patinated brass',['563314','b57f35','efcd7e'],.45,.65,.6)
gold=material('Ochre   /   pull tabs',['61401b','b1741b','da9b30','f6c264','ffdb8d'])
meshmat=material('Spacer mesh',['101115','191b1d','343134'])
net=material('Knit',['181818','363538','494544'])
scar=material('Frayed canvas',['554f47','9d9076','d0c0a3'])
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
def box(name,p,axes,dims,m,r=.05):
    a,b,c=[V(u).normalized()*l*.5 for u,l in zip(axes,dims)]
    vs=[V(p)+i*a+j*b+k*c for k in (-1,1) for j in (-1,1) for i in (-1,1)]
    fs=[(0,2,3,1),(4,5,7,6),(0,1,5,4),(1,3,7,5),(3,2,6,7),(2,0,4,6)]
    if a.cross(b).dot(c)<0:fs=[f[::-1] for f in fs]
    ob=mesh(name,vs,fs,m,False)
    return bevel(ob,r) if r else ob
def frame(name,p,u,v,a,b,r,m):
    path=[]
    for i,(l,k) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for j in range(6):
            t=(i+j/5)*pi/2
            path.append(p+u*(l*(a/2-r)+cos(t)*r)+v*(k*(b/2-r)+sin(t)*r))
    lines(name,[path+[path[0]]],r,m,2)

group('01   /   Shell and gussets')
# Loft the cross sections around the cargo, allowing the fabric to bunch near the binding.
def sizes(z):
    w=cat([11.45,12.85,12.7,12.42,12.15,11.98,11.93,11.72,11.52,10.97,10.2,9.3],z/44)
    d=cat([6.7,8.35,8.43,8.36,8.23,8,7.83,7.62,7.5,7.25,7.02,6.6],z/44)
    s=sqrt(max(.000001,1-clamp((z-34)/10)**2-clamp((1.7-z)/1.7)**2))**(.45 if z<2 else 1)
    return w*s,d*s**.80
def gather(x,z):
    return (.115*sin(z*1.25+.62*x+sin(.95*z))+.074*sin(2.85*z-x*1.4+sin(.85*x))
           +.07*sin(3.6*x+z*2.7+sin(2*z))+.19*sin(z*.75-x*.92))
def body(a,z,off=0):
    w,d=sizes(z);u,v=sin(a),-cos(a)
    k=(abs(u)**3.25+abs(v)**3.25)**(-1/3.25)
    x,y=u*k*w,v*k*d
    f=(gather(y+x*.31,z)*(.14+.53*abs(u)+.5*G((z-3)/3))+.11*sin(.82*z+y*.48))*min(1,w/3)
    f+=abs(u)**3*(.25*sin(z*.95+y*.65)*G((z-22)/7)+.21*sin(z*1.25-y*.78)*G((z-36)/6))
    f-=.37*G((z-16.6)/1.8)*abs(u)**4
    f*=1-.88*clamp((z-39)/4)
    return V((x+u*(off+f),y+v*(off+f),z))
grid('Packed shell',lambda a,v:body(a*2*pi,22-22*cos(v*pi)),180,186,blue,True)
grid('Scuffed boot',lambda a,v:body(a*2*pi,v*v*(5.65-.99*cos(a*2*pi)+.32*sin(a*4*pi)),.12),150,44,base,True)
def boot(t,h=0):return body(t*2*pi,5.65-.99*cos(t*2*pi)+.32*sin(t*4*pi)+h,.155)
line('Boot welt',boot,.111,trim,200)
sew(lambda t:boot(t,-.26))
def front(x,z):
    w,d=sizes(z)
    a=atan2(x/w,max(.0001,1-abs(x/w)**3.25)**(1/3.25))
    return body(a,z).y
def radius(x,z):return (abs(x/10.25)**2.85+abs((z-21.4)/17.7)**2.85)**(1/2.85)
foldmap=[
    (-9,15,.53,5,.34,.29),(-9,16.3,.28,4,.28,.18),(-9,14,-.47,3,.32,.38),
    (-8,4.7,.95,3,.34,.43),(-9,7,.18,4,.27,.25),(-8,8.5,.51,4,.43,.33),
    (9,12.9,-.64,4,.29,.26),(9,14.4,.84,3.8,.46,.39),(8,12,.45,3,.37,.31),
    (8,26,-.81,5,.44,.49),(9,23,.64,5.1,.33,.31),(9,25,.89,5,.54,.29),
    (-8,34,-1.34,3,.62,.34),(-6,35,-1.15,3,.23,.26),(5,35,.53,4,.36,.32),
    (-9,24,.4,4,.43,.28),(9,6.6,-.54,5,.41,.38),(-8,28,-.85,3,.35,.3)]
def crease(x,z):
    f=0
    for cx,cz,slope,l,w,h in foldmap:
        a=(x-cx)/l
        if abs(a)>1.85:continue
        d=(z-cz-(x-cx)*slope+.47*a*a)/w
        if abs(d)<5:f+=h*G(a)*(.56*G((d-1.61)*.76)-G(d))
    return f
def face(x,z,o=0):
    q=radius(x,z)
    folds=(.19*sin(1.03*z-.74*x+.6*sin(.97*x))+.20*sin(.8*z+.58*x)+.115*sin(2.2*z+.97*x+sin(x))
           +.048*sin(3.3*z-2.6*x+cos(2*x)))*(.17+.86*q**3)
    t=z-.535*x
    folds+=.13*sin(3*t)*G((t-20)/3)*G((x+7)/3)-.19*(G((t-20.7)/1.65)+G((t-8.5)/1.6))
    folds+=.14*sin(z*.76+x*.87)+.10*cos(z*.53-x*.35)
    folds=(folds*.71+crease(x,z)*.95)*(1-.65*clamp((q-.87)/.12))
    return V((x,front(x,z)-(2.34-1.01*q*q+folds)*clamp((1.06-q)/.074)-o,z))
def panel(a,q=1,o=0):
    u,v=sin(a),cos(a)
    k=q*(abs(u)**2.85+abs(v)**2.85)**(-1/2.85)
    return face(u*10.25*k,21.4+v*17.7*k,o)
grid('Bellows pocket',lambda u,v:panel(2*pi*u,.0001+1.062*v),244,148,blue,True)
line('Recessed seam',lambda t:panel(2*pi*t,1,.005),.134,dark,300)
line('Rolled piping',lambda t:panel(2*pi*t,.994,.064),.099,trim,300)
sew(lambda t:panel(2*pi*t,.973,.036))
for s in [-1,1]:
    def dart(t,off=0):
        z=5.85+28.75*t
        x=s*(7.95-2.05*sin(pi*t)**.77+off)
        return face(x,z,.025)
    line('Curved dart',dart,.061,web)
    sew(lambda t:dart(t,.18),thread,.017)
    def sidewelt(t,o=0):return body(s*(1.16+.065*cos(t*3*pi)+o),3.7+t*34,.045)
    line('Gusset join',sidewelt,.105,trim)
    sew(lambda t:sidewelt(t,.028),thread)
group('02   /   Zips, runners and pull tabs')
# Tape, metal coil, parallel topstitching.
def zipper(path,n):
    grid('Herringbone zip tape',lambda u,v:path(u,(v-.5)*1.12,.045),n,6,web)
    for s in (-1,1):
        line('Rain bead',lambda t:path(t,.53*s,.097),.094,trim,n)
        sew(lambda t:path(t,.72*s,.055),thread,.019)
    line('Chain',lambda t:path(t,0,.097),.135,dark,n)
    for s in (-1,1):
        teeth=[]
        for i in range(n):
            t=(i+.45+.36*s)/n
            teeth.append([path(t,0,.215),path(t+.16/n,.176*s,.145)])
        lines('Coil',teeth,.061,steel,1)
def fzip(t,b=0,h=0):
    a=1.27*(2*t-1)
    return panel(a,.932+b/15,h)
zipper(fzip,176)
for side in [-1,1]:
    def stop(t,b=0,o=0):
        return fzip(.5+side*(.486+.023*t),b*.57,o+.25)
    thick(grid('Zip garage',lambda t,v:stop(t,2*v-1),10,10,trim),.13)
    for t in [.14,.85]:line('Tack',lambda u:stop(t,2*u-1,.089),.042,web)
# Arch following the top and both sides of the main compartment.
def mainzip(t,b=0,h=0):
    a=(2*t-1)*pi/2
    y=-2.37+b
    peak=34+10*sqrt(1-(abs(y)/6.64)**2.5)
    z=19.6+(peak-19.6)*cos(a)
    w,d=sizes(z)
    w*=max(.0001,1-abs(y/d)**3.25)**(1/3.25)
    s=1 if a>=0 else -1
    ang=atan2(s*w/max(.01,sizes(z)[0]),-y/d)
    p=body(ang,z)
    k=clamp((z-36)/7)
    if z>41.8:
        p.x=mix(p.x,a*15.25,clamp((z-41.8)/1.36))
    return V((p.x+s*(.06+h)*min(1,w/5),y,z+k*(h+.091)))
zipper(mainzip,315)
for s in (-1,1):
    box('End stop',mainzip(.5+s*.498,0,.13),(X,Y,Z),(.38,1.22,.91),web,.12)
def pull(path,t,sz,orange):
    p=path(t,0,.28)
    u=(path(t+.001)-path(t-.001)).normalized()
    v=(path(t,.1)-path(t,-.1)).normalized()
    n=(path(t,0,1)-path(t)).normalized()
    box('Slider',p,(u,v,n),(1.2*sz,.74*sz,.36),steel,.14)
    frame('Bridge',p+n*.23,u,n,.85,.39,.092,steel)
    start=p+n*.48
    down=(-Z+.065*X+.09*n).normalized()
    across=down.cross(n).normalized()
    frame('Puller',start+down*.55,down,across,1.32,.68,.102,steel)
    if orange:
        def tab(t,b=0,h=0):
            return start+down*(1.03+t*4.86)+across*(b*(.53+.12*t))+n*(.25+.08*sin(4*t)+h+.16*b*b+.11*t)
        thick(grid('Folded ochre grosgrain',lambda a,b:tab(a,2*b-1),30,10,gold),.13)
        for s in [-1,1]:sew(lambda t:tab(t,s*.71,.086),brass,.031,.225)
        line('Turned hem',lambda t:tab(.965,t*2-1,.085),.085,brass)
        line('Grommet',lambda t:tab(.12+.053*sin(t*2*pi),.47*cos(t*2*pi),.125),.062,brass,32)
        box('Eye',tab(.12,0,.103),(down,across,n),(.38,.38,.04),dark,.018)
    else:
        f=spline([start+down*1.05,start+down*2.1+n*.35,start+down*3.4+n*.42,start+down*3.7+n*.39])
        for s in [-1,1]:line('Cord',lambda t:f(t)+across*s*(.21-.11*t),.088,web)
        box('Cord grip',f(.86),(down,across,n),(1.36,.63,.4),rubber,.17)
pull(fzip,.235,1,True)
for pos in [.212,.242]:pull(mainzip,pos,1,False)

group('03   /   Compression straps')
if fitted:
    from mathutils.bvhtree import BVHTree
    def surface(ob):
        return BVHTree.FromPolygons([v.co for v in ob.data.vertices],[p.vertices[:] for p in ob.data.polygons])
    shell_tree=surface(bpy.data.objects['Packed shell'])
    pocket_tree=surface(bpy.data.objects['Bellows pocket'])
    def strap_contact(name,tree):
        ob=next(o for o in reversed(list(col.objects)) if o.name.startswith(name))
        hits=[i for i,j in surface(ob).overlap(tree)]
        assert hits and min(hits)<12*8 and max(hits)>=12*92,(ob.name,'unseated webbing')
        print('Checked contact',ob.name,flush=True)

def strap(name,f,w=2,mat=web,pitch=.12,stitched=False):
    thick(grid(name,lambda t,v:f(t,v*2-1,0),100,12,mat),.115)
    for s in [-1,1]:
        line('Selvage',lambda t:f(t,s,0),.064,rib,120)
        if stitched:sew(lambda t:f(t,s*.78,.075),thread)
    if pitch:
        n=int(sum((b-a).length for a,b in zip(seq(lambda t:f(t,0,0)),seq(lambda t:f(t,0,0))[1:]))/pitch)
        lines('Woven ribs',[[f(i/n,b,.06) for b in (-.95,-.5,0,.5,.95)] for i in range(n)],.017,rib,0)
def latch(p,u,v,n):
    def at(a,b,c):return p+u*a+v*b+n*c
    def block(a,b,c,l,w,h,r=.07,m=rubber):
        box('Side release',at(a,b,c),(u,v,n),(l,w,h),m,r)
    for side in (-1,1):
        frame('Ladder lock',at(2.02*side,0,.135),u,v,1.18,2.38,.128,rubber)
        block(2.05*side,0,.13,.21,2.38,.26)
        block(1.47*side,0,.17,.27,2.62,.45)
    block(.94,0,.24,1.12,2.64,.57,.17)
    block(-1.07,0,.24,.63,2.61,.56,.14)
    block(-.12,0,.195,2,1.83,.41,.13)
    block(-.025,0,.425,2.08,1.26,.27,.12)
    for s in [-1,1]:
        block(-.12,s*1.122,.18,1.05,.38,.35,.135)
        for i in range(5):block(-.45+.16*i,s*1.324,.19,.076,.07,.29,.034,rib)
    for i in range(3):block(.68+.19*i,0,.54,.083,1.84,.045,.02)
for high in (0,1):
    h=10.76+10.87*high
    slope=.505+.035*high
    # Taut straps bridge gathers in the pocket face.
    def belt(t,b=0,o=0):
        center=mix(-9.45 if high else -7.08,9.12 if high else 9.38,t)
        x=center-.48*b
        z=h+slope*center+.89*b
        p=face(x,z,.195)
        mid=face(x+.48*b,z-.89*b,.205)
        p.y=min(p.y,mid.y+.06*b*b+.06)
        blend=clamp((radius(x,z)-.99)/.074)
        p.y=mix(p.y,front(x,z)-.08,blend)
        if fitted:
            # Sew into the real bellows at both ends. Retain the tension
            # over wrinkles in the middle where the two buckles sit.
            edge=clamp(min(t,1-t)/.11)
            if edge<1:
                origin=V((x,-50,z))
                contact=pocket_tree.ray_cast(origin,Y)[0]
                if contact is None: contact=shell_tree.ray_cast(origin,Y)[0]
                p.y=mix(contact.y+.082,p.y,edge**.62)
        return p-Y*o
    strap('Compression',belt,stitched=fitted)
    if fitted:strap_contact('Compression',pocket_tree)
    for t in [.055,.946]:
        for off in (-.035,.035):
            line('Bar tack',lambda k:belt(t+off,k*1.85-.925,.108),.041,rib)
        for s in (-1,1):sew(lambda k:belt(t+.068*(k-.5),s*(k*1.65-.825),.112),thread,.026,.23)
    t=.717 if high else .698
    u=(belt(t+.1)-belt(t-.1)).normalized()
    v=(belt(t,1)-belt(t,-1)).normalized()
    n=u.cross(v).normalized();v=n.cross(u)
    latch(belt(t,0,.23),u,v,n)
    if fitted:
        for sign in (-1,1):
            # Return the webbing through both ladder bars, flush with the tape.
            bar=belt(t,0,.23)+u*(sign*2.08)+n*.135
            def return_loop(k,b):
                return bar+v*((b-.5)*1.78)+u*(sign*.255*sin(k*pi))-n*(.288*cos(k*pi))
            thick(grid('Buckle return',return_loop,12,5,web),.114)
            end=t+sign*.161
            thick(grid('Folded tape',lambda a,b:return_loop(1,b).lerp(
                belt(end,b*1.78-.89,.066),a),12,5,web),.107)
    frame('Keeper',belt(t-.202,0,.024),v,n,2.19,.39,.105,rubber)
    frame('Keeper',belt(t-.215,0,.024),v,n,2.19,.39,.105,rubber)
group('04   /   Stretch pockets')
for s in [-1,1]:
    def pocket(t,v,o=0):
        a=s*(1.145+t*1.085)
        z=3.45+.72*cos(t*5)+v*(12.67+1.93*t-.67*sin(t*4))
        dist=.22+sin(pi*t)**.62*(.38+1.65*sin(v*pi*.87)**.56+.09*sin(t*31+v*4))
        if fitted:
            edge=clamp(min(t,1-t,v)*16)
            dist=mix(-.087,dist,edge**.65)
        return body(a,z,dist+o)
    grid('Elastic sleeve',lambda t,v:pocket(t,v),54,60,meshmat,False,s<0)
    # Interlaced diamond mesh
    paths=[]
    for sl in (-1,1):
        for i in range(-39,40):
            pts=[]
            for j in range(161):
                t=j/160;v=(i+sl*t*18)/19
                if 0<=v<=1:pts.append(pocket(t,v,.06))
            if len(pts)>1:paths.append(pts)
    lines('Knitted lattice',paths,.044,net,0)
    for v in (0,1):
        line('Elastic cord',lambda t:pocket(t,v,.09),.204,web)
    grid('Bound lip',lambda t,v:pocket(t,.941+.059*v,.12),66,6,rib)
    sew(lambda t:pocket(t,.95,.16),trim)
    for t in (0,1):line('Side tape',lambda v:pocket(t,v,.11),.205,trim)
    # Anchor loop on the side gusset
    def loop(t,b=0,o=0):
        embed=.25*clamp(1-min(t,1-t)*9) if fitted else 0
        return body(s*(1.49+.125*b),19.6+t*7.7,.16+.52*sin(pi*t)**2+o-embed)
    strap('Utility loop',loop,2,web,.16,True)
    if fitted:strap_contact('Utility loop',shell_tree)
    # reinforce the loop with an antique metal keeper
    frame('Keeper',loop(.27,0,.135),Y,Z,2.52,1.08,.12,steel)
    line('Keeper bar',lambda t:loop(.27,t*2-1,.24),.135,steel)
    for t in [.13,.87]:line('Tack',lambda u:loop(t,u*2-1,.095),.08,rib)
group('05   /   Suspension')
# Ventilation channels
for s in [-1,1]:
    def pad(t,b=0,o=0):
        z=3.8+32.95*t
        x=s*(4.93+.33*cos(t*pi*3)+b*(4.05-.43*sin(t*pi)+.35*cos(t*4*pi)))
        y=-front(x,z)
        puff=sin(t*pi)**.27*max(0,1-b*b)**.4
        return V((x,y+.16+o+puff*(1.42-.77*G((t-.28-b*.039)/.023)-.77*G((t-.71+b*.032)/.019)),z))
    grid('Ventilated back pad',lambda t,v:pad(t,2*v-1),114,42,meshmat,False,s<0)
    for b in [-1,1]:
        line('Pad edge',lambda t:pad(t,b),.21,web)
        sew(lambda t:pad(t,b*.96,.059),trim)
    for t in [0,1]:line('Pad edge',lambda v:pad(t,2*v-1),.2,web)
    for i in range(10):
        line('Air channel',lambda t:pad(.02+.96*t,(i-4.5)/5.5,.025),.044,net,95)
    spine=spline([(s*4.9,5.1,38.5),(s*5.7,7.1,41.25),(s*7.35,11.86,42.23),
                  (s*8.46,15.77,39.56),(s*9.56,17.41,33.2),(s*10.4,17.65,26.8),
                  (s*11.7,16.78,22.2),(s*12.98,15.02,18.55)])
    def harness(t,b=0,o=0):
        p=spine(t)
        along=(spine(t+.001)-spine(t-.001)).normalized()
        across=V((1,.13*s*t,.10*s*sin(t*pi)))
        norm=across.cross(along).normalized()
        across=along.cross(norm).normalized()
        width=2.19+1.04*sin(t*pi)**.7-.64*t**5
        return p+across*b*width+norm*(o+.16*cos(b*2)+.052*sin(t*34+4*b))
    grid('Foam lining',lambda t,v:harness(t,2*v-1,-.48),92,22,meshmat)
    thick(grid('Anatomical shoulder strap',lambda t,v:harness(t,2*v-1,.04+.42*(1-(v*2-1)**2)),98,28,gusset,False,True),.96)
    for b in (-1,1):
        line('Bound edge',lambda t:harness(t,b,-.06),.255,web,125)
        sew(lambda t:harness(t,b*.86,.69))
    def rail(t,b=0,o=0):
        rise=1.04
        if fitted:
            rise=.91-.092*clamp(1-min(t,1-t)*24)
        return harness(.225+t*.75,b*.292,rise+o+.14*sin(4*pi*t)**2)
    strap('Shoulder daisy chain',rail,2,web,.15,True)
    for t in (.04,.28,.52,.76,.98):
        line('Sewn keeper',lambda v:rail(t,v*2-1,.08),.09,web)
    frame('Strap adjuster',V((s*13,15.16,18.15)),X,V((0,.6,.8)),2.78,2.55,.19,rubber)
    line('Tension bar',lambda v:V((s*13+2.6*(v-.5),15.16,18.15)),.217,rubber)
    tail=spline([(s*10.58,5.3,4.2),(s*12.87,9.24,6.6),(s*13.32,12.8,11.8),(s*13.06,15.4,18.3),
                 (s*13.72,15.42,16.2),(s*14.23,14.4,12.44),(s*14.25,12.61,9.3+s*.73)])
    def adjust(t,b=0,o=0):return tail(t)+X*b*1.08+Y*o
    strap('Adjustable tail',adjust,2,web,.13)
    box('Tail stop',tail(.977),(X,Y,Z),(2.28,.34,.7),rubber,.105)
# Carry handle
def handle(t,b=0,o=0):
    a=t*pi
    return V((-(4.38+o+.35*b)*cos(a),2.88+1.14*b+.4*sin(a),41.55+(6.85+o+.56*b)*sin(a)))
strap('Grab handle',handle,2,web,.112,True)
for b in (-1,1):
    line('Grab binding',lambda t:handle(t,b),.14,web)
for s in (-1,1):
    for i in range(4):line('Reinforcement',lambda t:handle(.047+.005*i if s<0 else .953-.005*i,t*2-1,.11),.057,rib)

group('06   /   Wear')
def fray(cx,cz,angle,sz):
    def point(t,u,o):
        x=cx+sz*(cos(angle)*t-sin(angle)*u)
        z=cz+sz*(sin(angle)*t+cos(angle)*u)
        return face(x,z,o)
    def edge(t):return .052*sin(9*t)+.06*sin(17*t)+.031*sin(29*t)
    grid('Split',lambda t,b:point(2*t-1,edge(2*t-1)+(b-.5)*.21*sin(pi*t),.04),48,5,web)
    paths=[]
    for i in range(72):
        t=random.uniform(-1,1);s=random.choice([-1,1]);d=random.uniform(.04,.37)*(1-.55*abs(t))
        paths.append([point(t,edge(t)+s*.074,.05),point(t+.03,edge(t)+s*d*.78,.105),point(t+random.uniform(-.13,.14),edge(t)+s*d,.059)])
    lines('Loose fibres',paths,.016,scar,0)
    for i in range(6):
        t=random.uniform(-.9,.9)
        line('Warp',lambda b:point(t+b*.081,edge(t)+.32*(b-.5),.09+.045*sin(pi*b)),.019,thread,7)
fray(-5.52,25.92,.59,1.66)
fray(-7.31,13.07,-.82,1.19)
fray(5.47,6.51,.21,.76)
if fitted:
    slug='it_pack_runner'
    kind='pack'
    wear=root.parent/'field_models'/'wear.py'
    exec(compile(wear.read_text(),str(wear),'exec'),globals())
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
light('Window',(-56,-39,76),35,131000,(1,.90,.79))
light('Fill',(51,-39,45),45,32000,(.92,.93,1))
light('Edge',(22,39,69),38,119000,(1,.88,.71))
light('Softbox',(14,-69,25),56,18500,(.94,.97,1))
light('Bounce',(-53,46,36),36,55000,(.84,.9,1))
cams={}
def camera(name,p,target,lens):
    d=bpy.data.cameras.new(name);d.lens=lens;d.clip_end=1600
    cam=add(name,d);aim(cam,p,target);cams[name]=cam
camera('front',(0,-124,43),(0,0,23.6),76)
camera('three',(-79,-105,60),(0,1.5,23),79)
camera('side',(122,-26,49),(0,3.8,23.6),75)
camera('harness',(68,118,62),(0,4,23.6),80)
camera('detail',(-16,-49,41),(-1,-9.6,28.25),62)
camera('top',(59,-74,122),(0,3.8,25),86)
sc.camera=cams['three']
# One pivot for posing the complete assembly separate from the studio.
pivot=add('Runner',None)
col.objects.unlink(pivot)
sc.collection.objects.link(pivot)
for coll in sc.collection.children:
    if coll != col:
        for obj in coll.objects:obj.parent=pivot
sc.render.engine='CYCLES';sc.cycles.samples=6 if 'draft' in args else 28
sc.cycles.max_bounces=4;sc.cycles.diffuse_bounces=2;sc.cycles.use_denoising=True
sc.render.resolution_x=1088;sc.render.resolution_y=1360
sc.render.resolution_percentage=46 if 'draft' in args else 100
sc.render.image_settings.file_format='PNG'
sc.view_settings.look='AgX - Medium High Contrast'
sc.view_settings.exposure=-.43
sc.render.filepath='//renders/runner_'
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.region_3d.view_distance=83
            space.region_3d.view_location=(0,2,23)
            space.region_3d.view_rotation=sc.camera.rotation_euler.to_quaternion()
            space.shading.color_type='MATERIAL'
            space.overlay.show_overlays=False
            space.clip_end=2000
sc.render.use_file_extension=True
out=Path('/tmp') if 'draft' in args else root/'renders'
out.mkdir(parents=True,exist_ok=True)
if 'production' in args:
    scene_dir=Path(args[args.index('production')+1])/'scenes'
    scene_dir.mkdir(exist_ok=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(scene_dir/'it_pack_runner.blend'),compress=True,relative_remap=False)
elif 'save' in args:
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'Runner.blend'),compress=True,relative_remap=False)
for k in args:
    if k in cams:
        sc.camera=cams[k]
        sc.render.filepath=str(out/('runner_'+k+('_draft' if 'draft' in args else '')+'.png'))
        bpy.ops.render.render(write_still=True)
print('Runner completed',flush=True)
# Background batch ends after all synchronous saves, even on headless PulseAudio systems.
if bpy.app.background and 'production' not in args:
    sys.stdout.flush()
    os._exit(0)
