"""Geometry and textile shaders adapted from our Runner study. All dimensions in cm."""
import bpy, sys, os, random
from math import sin, cos, pi, exp, sqrt, atan2
from mathutils import Vector as V
from pathlib import Path
root=Path(__file__).resolve().parent
if not bpy.app.background:
    raise RuntimeError('Run in a separate Blender background process to protect open scenes.')
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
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
    mod.width=r;mod.segments=5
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
    if name.startswith(('Canvas','Slate','Storm','Coal','Mud','Spacer')):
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
        pos=.245+.51*i/(len(colors)-1)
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

import math
from mathutils import Matrix
from functools import partial
def cloth(name,palette,scale=1.86):
    return material('Canvas / '+name,palette.split(),scale=scale)
tobacco=cloth('Tobacco','342619 4c3928 634931 735639 84674a 9b8261 bba788')
moss=cloth('Marsh','26271e 343526 41442d 50543b 5e6249 75735a 948268')
pine=cloth('Pine','1b1b16 242721 2e3627 38402f 484d38 5b5841 856e4c')
drab=cloth('Olive','31261a 373428 454332 53523d 666249 7d7357 9f8c64')
tan=cloth('Sand','453626 685333 88704c a68a61 b19973 cab590 d5c19d')
khaki=cloth('Webbing','3d3021 544533 66573d 7e6d4e 92805e ac966e c6af8a')
charcoal=cloth('Anthracite','201e19 252625 313335 393c3d 444649 5c5955 756754')
red=cloth('Oxblood','3a1c17 4d241f 602725 782d2a 8e3932 a94b3d bf8d69')
rust=cloth('Red oxide','4f2319 6d271d 8b3024 a43528 b94732 c46347 d49e67')
cream=cloth('Ivory','66513b 98866e c5b493 d9ceae e9dbbc')
leather=material('Oil tan hide','220f08 342016 4f3222 623e28 764e31 94684a c0905a'.split(),.53,0,.8,1.9)
hide=material('Dark hide','211711 2b1d16 402b1d 4b3426 5a4130 7d5640 ad805d'.split(),.54,0,.74,1.9)
aged=material('Burnished brass','3c2a15 72552c 9a7641 b8965e cfb487'.split(),.39,.68,.56,1.45)
silver=material('Worn alloy','464340 76706b 989894 b6b5b1 e1d7bc'.split(),.36,.74,.5,1.2)
wood=material('Horn','462e1c 8c6237 b99258 d9bc8b'.split(),.46,0,.62)
camo=cloth('Woodland','261f18 353e28 494f36 5a5539 212c20 383c24 5a6242 7a7650 28291d',.25)
ramp=next(n for n in camo.node_tree.nodes if n.type=='VALTORGB')
ramp.color_ramp.interpolation='CONSTANT'
mixes=[n for n in camo.node_tree.nodes if n.type=='MIX_RGB']
for n in mixes[:2]:n.inputs[0].default_value=.06
def block(p,w,d,h,m,r=.15,name='Panel'):
    return box(name,p,(X,Y,Z),(w,d,h),m,r)
def rod(p,q,r,m,name='Pin',steps=24):
    p,q=V(p),V(q)
    axis=(q-p).normalized()
    x=axis.orthogonal().normalized();y=axis.cross(x)
    ring=[(x*cos(i*2*pi/steps)+y*sin(i*2*pi/steps))*r for i in range(steps)]
    vert=[pos+u for pos in (p,q) for u in ring]
    fs=[(i,(i+1)%steps,(i+1)%steps+steps,i+steps) for i in range(steps)]
    fs.extend([tuple(reversed(range(steps))),tuple(range(steps,2*steps))])
    return bevel(mesh(name,vert,fs,m,False),min(r*.19,(q-p).length*.22))
def stud(x,y,z,r=.55,m=aged):
    for rad,dy,dp,mat in [(1.13,.0,.085,hide),(1,.07,.155,m),(.74,.13,.175,m)]:
        rod((x,y-dy,z),(x,y-dp,z),rad*r,mat,'Snap')
def path(ps,r,m,name='Binding',n=56):return line(name,spline(ps),r,m,n)
def turn(start,center,angle,axis='Z'):
    c=V(center);mx=Matrix.Translation(c)@Matrix.Rotation(angle,4,axis)@Matrix.Translation(-c)
    for ob in list(col.objects)[start:]:
        ob.matrix_world=mx@ob.matrix_basis
def sgn(t):return 1 if t>=0 else -1
def sp(t,p):return sgn(t)*abs(t)**p
def curve(a,p):
    x=sin(a);y=-cos(a)
    k=(abs(x)**p+abs(y)**p)**(-1/p)
    return x*k,y*k

def sack(x,y,z,w,d,h,m,p=4.2,cap=4.4,wear=1,shape=None,detail=1):
    """Loft a packed fabric panel. z is its lower edge."""
    phase=random.random()*17
    def at(a,t,o=0):
        u,v=curve(a,p)
        level=t*h
        end=abs(t*2-1)
        k=max(1.e-36,1-end**cap)**(1/cap)
        i,j=u*w*.5*k,v*d*.5*k
        edge=(.16+.85*(abs(u*v))**2+.38*end**4)
        l=i+j*.75+phase
        wrinkle=(.18*sin(level*1.5+l*.67+sin(l+level*.38))+.115*sin(level*2.7-l*1.45+sin(level*.85))+.068*sin(l*3.1+level*3.5)+.2*sin(level*.76-l*.48))
        wrinkle+=.28*sin(l*.96+level*.72)*G((level-h*.15)/3)
        # A few deeper creases under tension across the bias.
        fold=level-.31*l-.17*h+.41*sin(l*.61+phase)
        wrinkle+=.39*sin(fold*3.1)*G(fold/1.49)+.23*sin((level+.4*l)*2.1)*G((level+.4*l-h*.72)/2)
        f=wrinkle*wear*edge*k*min(1,w/9,d/4)+o
        if shape:i,j,level=shape(i,j,level,t,a)
        return V((x+i+f*sin(a),y+j-f*cos(a),z+level))
    nu=int(max(52,min(156,(w+d)*3.2))*detail);nv=int(max(36,min(146,h*3.75))*detail)
    at.shell=grid('Canvas shell',lambda a,v:at(a*pi*2,.5-.5*cos(v*pi)),nu,nv,m,True)
    at.bounds=(x,y,z,w,d,h)
    return at

def rim(fn,t,m=hide,r=.085,stitch=True):
    line('Rolled rim',lambda u:fn(u*pi*2,t,.028),r,m,156)
    if stitch:sew(lambda u:fn(u*pi*2,t-.021,.05),thread,.021)
def belt(fn,t,width,m=hide,bound=True):
    def f(u,b):return fn(u*2*pi,t+width*b,.115)
    thick(grid('Wraparound band',lambda u,v:f(u,v-.5),128,6,m,True),.13)
    for s in (-1,1):
        line('Reinforced edge',lambda u:f(u,s*.5),.084,m,144)
        if bound:sew(lambda u:fn(u*2*pi,t+width*s*.37,.21),thread,.024)
def zipline(fn,t=.7,a=0,b=2*pi,slide=.08,m=steel):
    u=lambda v:t+v
    def f(x,o=0,y=.1):return fn(mix(a,b,x),u(o),y)
    thick(grid('Zip tape',lambda x,v:f(x,(v-.5)*.064),118,5,web),.06)
    for s in [-1,1]:
        line('Sealed tape',lambda x:f(x,s*.03,.13),.062,web,146)
        sew(lambda x:f(x,s*.042,.06))
    line('Zip coil',lambda x:f(x,0,.17),.115,steel,160)
    ps=sample(lambda x:f(x,0,.25),.162)
    lines('Metal teeth',[[q-Z*.092,q+Z*.092] for q in ps],.048,m,0)
    q=f(slide,0,.33);u=(f(slide+.003)-f(slide-.003)).normalized()
    n=u.cross(Z).normalized()
    box('Slider',q,(u,n,Z),(.99,.33,.68),m,.12)
    frame('Puller',q+n*.23-Z*.69,u,Z,.48,1.55,.085,m)
    path([q+n*.24-Z*1.2,q+n*.32-Z*1.7,q+n*.28-Z*2.76+u*.36],.145,web)
def tape(ps,width,m,axis=X,depth=.17,edge=True,pad=0,stitch=True):
    f=spline(ps)
    def pt(t,b=0,o=0):
        v=(f(t+.001)-f(t-.001)).normalized()
        n=axis.cross(v).normalized()
        across=v.cross(n).normalized()
        return f(t)+across*width*.5*b+n*(o+pad*(1-b*b))
    thick(grid('Bound strap',lambda t,b:pt(t,b*2-1),60,8,m),depth)
    if edge:
        for s in (-1,1):
            line('Strap piping',lambda t:pt(t,s),depth*.52,m)
            if stitch:
                for side in (-1,1):sew(lambda t:pt(t,s*.795,side*depth*.57),thread,.021,.34)
    return pt

def vertical(x,y,z,height,w,m=hide,stitch=True):
    block((x,y,z),w,.22,height,m,.105,'Strap')
    if stitch:
        for s in [-1,1]:sew(lambda t:(x+w*.37*s,y-.12,z+(t-.5)*height),thread,.022)
def clasp(x,y,z,w=2,m=aged):
    frame('Buckle',V((x,y-.25,z)),X,Z,w+.53,w*.97,.135,m)
    rod((x-w*.61,y-.22,z),(x+w*.61,y-.22,z),.121,m)
    rod((x,y-.33,z),(x+.11,y-.46,z+w*.44),.085,m)
    for i in range(3):
        q=z-w*(.79+.42*i)
        rod((x,y-.08,q),(x,y-.16,q),.115,dark)
def tab(x,y,z,w,h,m=hide,style='brass'):
    vertical(x,y,z,w=w,height=h,m=m)
    if style=='brass':clasp(x,y,z+.04*h,w)
    if style=='snap':stud(x,y-.15,z-h*.31,min(w*.27,.59))
    if style=='clip':latch(V((x,y-.17,z)),Z,X,-Y)
    if style=='toggle':
        rod((x-w*.94,y-.5,z-.11),(x+w*.94,y-.5,z+.11),.33,wood,'Wooden toggle')
        for s in [-1,1]:path([(x+s*.21,y,z+.72),(x+s*.24,y-.86,z+.1),(x+s*.16,y-.82,z-.33),(x+s*.15,y,z-.68)],.105,khaki)
def cross(x,y,z,size,m=cream):
    shape=[(-1,-3),(1,-3),(1,-1),(3,-1),(3,1),(1,1),(1,3),(-1,3),(-1,1),(-3,1),(-3,-1),(-1,-1)]
    vertices=[(x+i*size/6,y,z+j*size/6) for i,j in shape]
    thick(mesh('Medical patch',vertices,[tuple(range(12))],m,False),.14)
    for i,a in enumerate(vertices):
        b=vertices[(i+1)%12]
        sew(lambda t:V(a).lerp(V(b),t)-Y*.081,thread,.026)
def flap(x,y,top,w,h,m,trim=None):
    """Rounded flap draped over a pocket. y is the outer face."""
    def f(u,t,o=0):
        b=2*u-1
        z=top-t*h+.15*cos(b*2.3)+(.17*h)*abs(b)**4*t**4
        return V((x+b*w*.5*(1-.09*t**6),y+1.35*(1-t)**5+.38*b**4+.085*sin(4*b+2*t)+.06*cos(8*b-t)-o,z))
    thick(grid('Weather flap',f,48,30,m),.18)
    line('Flap edge',lambda t:f(t,1),.115,trim or m)
    sew(lambda t:f(t,.948,.112))
    for a in [0,1]:
        line('Flap binding',lambda t:f(a,t),.096,trim or m)
        sew(lambda t:f(.024 if not a else .976,t,.12))
def pocket(x,y,z,w,h,d,m,style='snap',band=None,topmat=None):
    # y is rear attachment plane
    fn=sack(x,y-d*.47,z,w,d,h,m,4.7,5.3,.73)
    rim(fn,.11,m,.076,False)
    front=y-d-.045
    if fitted:
        face=cover(fn,w*.931,.55,topmat or m)
        if style=='snap':
            fixed_stud(face,x,z+h*.655,min(.61,w*.087))
            if kind=='rig':
                fastening(face,x,z+h*.547,1.02,1.82,hide,'tongue')
                fixed_stud(face,x,z+h*.516,.164,aged)
        elif style in ('brass','clip','toggle','pair'):
            for shift in ([-w*.267,w*.267] if style=='pair' else [0]):
                fastening(face,x+shift,z+h*.49,1.6 if shift else min(2.15,w*.28),
                          h*.766,band or (leather if shift else hide),'brass' if shift else style)
        return fn
    flap(x,front,z+h*.978,w*.96,h*.425,topmat or m)
    if style in ('brass','clip','toggle'):
        tab(x,front-.22,z+h*.49,min(2.15,w*.28),h*.80,band or hide,style)
    if style=='snap':
        stud(x,front-.21,z+h*.655,min(.61,w*.087))
    if style=='pair':
        for s in (-1,1):tab(x+s*w*.267,front-.24,z+h*.50,1.6,h*.79,band or leather,'brass')
    return fn
def carry(x,y,z,w=12,h=4,m=hide):
    tape([(x-w*.5,y,z-.9),(x-w*.45,y,z+h*.67),(x-w*.32,y,z+h),(x+w*.32,y,z+h),(x+w*.45,y,z+h*.67),(x+w*.5,y,z-.9)],2.26,m,Y,.38)
def panel(x,y,z,w,h,m):
    block((x,y,z),w,.22,h,m,.11,'Reinforcement')
    for s in [-1,1]:
        sew(lambda t:(x+.45*w*s,y-.126,z+.84*h*(t-.5)))
        sew(lambda t:(x+.9*w*(t-.5),y-.126,z+.42*h*s))
def molle(x,y,z,w,m,n=5):
    for i in range(n):
        xx=x-w*.5+(i+.5)*w/n;span=w/n
        tape([(xx-span*.51,y+.18,z),(xx-span*.40,y-.095,z),(xx,y-.22,z),(xx+span*.40,y-.095,z),(xx+span*.51,y+.18,z)],1.86,m,Z,.13,False)
        sew(lambda t:(xx-span*.39,y-.17,z+1.61*(t-.5)),thread,.03,.22)
def mounting(w,d,h,m,y=0,z=0):
    for s in [-1,1]:
        x=s*w*.247
        panel(x,-(y+d*.5),z+h*.5,2.38,h*.88,m)
        stud(x,-(y+d*.5)-.16,z+h*.174,.47,steel)
    # Turn press studs and straps around the rear centre.
def mounts(w,d,h,m,y=0,z=0):
    start=len(col.objects);mounting(w,d,h,m,y,z)
    turn(start,(0,0,0),pi)
def harness(w,d,h,m,band,rigid=False):
    for s in (-1,1):
        x=s*w*.245
        if rigid or m!=tobacco:
            pad=sack(x,d*.49,h*.083,w*.395,2.45,h*.785,meshmat,3.8,5.8,.4,detail=.62)
            for b in (-1,1):line('Pad seam',lambda t:pad(pi+b*.61,.03+.94*t,.04),.101,rib)
            for j in range(4):line('Quilt',lambda t:pad(pi-.86+t*1.72,.24+j*.172,.045),.069,rib)
        z=h*.943;back=d*.5
        ps=[(x*.69,back*.62,z-2.8),(x*.78,back+2,z+.22),(x,back+7.6,z+.59),
            (x*1.17,back+11,z-3),(x*1.31,back+12.6,h*.66),(x*1.46,back+11.1,h*.45)]
        pt=tape(ps,min(w*.20,6.65),m,X,.91,True,.34)
        tape([pt(i/10,0,.565) for i in range(1,11)],2,band,X,.18,True)
        a=pt(1,0,0)
        frame('Ladder lock',a-Z*.69,X,Z,3,2.48,.21,steel if not rigid else rubber)
        tape([(x*1.54,back*.54,h*.116),(x*1.67,back+3,h*.19),(x*1.53,back+9.3,h*.33),a-V((0,.25,.58)),a+V((0,.17,.1)),a+V((.15,1,-1.7)),a+V((s*.55,0,-6.2))],2.22,band,X,.18)
    carry(0,d*.219,h-.57,min(w*.36,12),4.72,band)


def ribbing(x,y,z,w,h,m):
    vertical(x,y,z,h,w,m)
    paths=[]
    for i in range(int(h/.124)):
        p=z-h*.5+.124*i+.05
        paths.append([(x-.46*w,y-.113,p),(x+.46*w,y-.113,p)])
    lines('Heavy weave',paths,.024,m,0)
    for s in (-1,1):
        for k in (-1,1):
            sew(lambda t:(x+w*.37*(2*t-1),y-.149,z+s*(h*.5-.78)+k*1.14*(t-.5)),thread,.03,.24)
def rear_panel(w,d,h,m,z=0):
    # Webbing keepers and snap-down tails.
    start=len(col.objects)
    for i in (-1,1):
        xx=i*w*.246
        vertical(xx,-d*.5-.12,z+h*.5, h*.86, min(2.84,w*.31),m)
        stud(xx,-d*.5-.245,z+h*.174,min(.475,w*.051),steel)
    for k in (.35,.605,.765):
        block((0,-d*.5-.34,z+h*k),w*.823,.24,min(h*.114,1.97),m,.096,'Belt keeper')
        for s in (-1,1):
            sew(lambda t:(w*.76*(t-.5),-d*.5-.472,z+h*k+s*min(h*.046,.77)))
    turn(start,(0,0,0),pi)

def softzip(x,y,z,w,d,h,m,band,sl=.19):
    # Rotate the loft into the plane of the face for a continuous zipper.
    n=len(col.objects)
    fn=sack(x,y,z-d*.5,w,h,d,m,4.76,4.8,1.1)
    rim(fn,.755,band,.129)
    rim(fn,.212,band,.091)
    zipline(fn,.53,-1.92,1.92,sl)
    turn(n,(x,y,z),-pi/2,'X')
    return fn

def sleeve_pouch(x,y,z,w,h,d,m,strapmat,style):
    # Single shaped magazine sleeve, rolled edge and stitched webbing closure.
    fn=sack(x,y,z,w,d,h,m,5.25,5.9,1.03)
    for sign in (-1,1):
        ang=sign*1.08
        line('Seam',lambda t:fn(ang,.061+.875*t,.055),.067,m)
        sew(lambda t:fn(ang-.068*sign,.072+.86*t,.073))
    rim(fn,.079,m,.064,False)
    ys=y-d*.5-.13
    end=.46 if style=='snap' else .57
    if fitted:
        face=cover(fn,w*.916,end,m)
        if style=='snap':
            fixed_stud(face,x,z+h*.594,.87,steel)
        elif style=='cartridge':
            fixed_stud(face,x,z+h*.68,.7)
        elif style!='none':
            fastening(face,x,z+h*.477,min(2.39,w*.365),h*.735,strapmat,style)
        return fn
    def lid(u,t,o=0):
        b=u*2-1
        a=clamp(t/.39)*pi*.5
        yy=ys+(1-sin(a))*d*.98+.13*b*b+.06*sin(4*b+t*6)-o
        zz=z+h*(1.015-(1-end)*max(0,t-.39)/.61)+.47*sin(a*2)-.08*b*b+1.12*abs(b)**4*t**4-1.42*max(0,1-t/.145)**2
        return V((x+b*w*.462*(1-.149*t**7),yy,zz))
    thick(grid('Foldover flap',lid,36,52,m),.24)
    for sign in (-1,1):
        line('Lid binding',lambda t:lid(.5+.5*sign,t),.114,m)
        sew(lambda t:lid(.5+.452*sign,.39+.55*t,.154))
    line('Curved edge',lambda t:lid(t,1),.124,m)
    sew(lambda t:lid(.045+.91*t,.971,.154))
    if style=='snap':
        stud(x,ys-.26,z+h*.594,.87,steel)
    elif style!='none':
        sw=min(2.39,w*.365)
        ribbing(x,ys-.316,z+h*.477,sw,h*.784,strapmat)
        if style=='clip':
            latch(V((x,ys-.53,z+h*.48)),Z,X,-Y)
        else:
            c=V((x,ys-.58,z+h*.498))
            frame('Cast slider',c,X,Z,sw+.6,1.82,.193,steel)
            rod(c-X*(sw*.595),c+X*(sw*.595),.148,steel)
            block(c-Y*.082,sw-.1,.22,.59,strapmat,.093,'Folded tail')
    return fn
