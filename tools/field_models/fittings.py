"""Conform flap, fastener and strap geometry in each panel's local frame."""
from mathutils.bvhtree import BVHTree

def tree(ob):
    return BVHTree.FromPolygons([ob.matrix_basis @ v.co for v in ob.data.vertices],
                                [p.vertices[:] for p in ob.data.polygons])

def surface(*panels):
    trees=[tree(ob) for ob in panels]
    def front(x,z):
        hits=[b.ray_cast(V((x,-120,z)),Y)[0] for b in trees]
        if not any(p is not None for p in hits):
            raise ValueError(f'No cloth under fitting at {x}, {z}')
        return min(p.y for p in hits if p is not None)
    return front

def cover(fn,width,end,m,trim=None,outer=None):
    """Continue the front flap over the crown and into a sewn rear hinge."""
    x,y,z,w,d,h=fn.bounds
    body=tree(fn.shell)
    base=surface(fn.shell)
    extra=bool(outer)
    shoulder=z+h*.73
    def cover_point(u,t,offset=0):
        b=2*u-1
        fall=clamp((t-.52)/.48)
        xx=x+b*width*.5*(1-.092*fall**5)
        if t<.52:
            # Follow an arc from the back over the rounded shoulder. Project
            # radially onto the actual fabric, including compression creases.
            a=mix(-math.atan(.31*d/(.27*h)),pi*.5,t/.52)
            direction=Z*cos(a)-Y*sin(a)
            point=body.ray_cast(V((xx,y,shoulder)),direction)[0]
            if point is None:
                raise ValueError(f'Missing flap support on {slug}')
            recess=.265*clamp(1-t/.048)**2
            q=point+direction*(.136+offset-recess)
            if extra:
                q.y-=3.9*(t/.52)**3
            return q
        zz=mix(shoulder,z+h*end,fall)+min(1.48,h*.075)*abs(b)**4*fall**4
        yy=base(xx,zz)
        if extra:
            yy=min(yy-3.90,outer.bounds[1]-outer.bounds[4]*.5-.14)
        return V((xx,yy-.136-.047*fall-.023*sin(7*b+fall*2)*fall-offset,zz))
    # For long flaps the front starts higher than the usual short closure.
    if end>.60:
        shoulder=z+h*(end+.16)
    cloth=thick(grid('Weather flap',cover_point,48,64,m),.226)
    for side in [0,1]:
        line('Flap binding',lambda t:cover_point(side,t),.123,trim or m,116)
        sew(lambda t:cover_point(.028 if not side else .972,.029+.946*t,.13),thread,.023)
    line('Flap edge',lambda t:cover_point(t,1),.124,trim or m)
    # A few broken fibres at the exposed bound corners, not uniform fuzz.
    fibres=[]
    rng=random.Random(int(831*x+239*z))
    for k in range(22):
        u=rng.choice([.12,.86])+rng.uniform(-.082,.082)
        a=cover_point(u,1,.088)
        b=cover_point(u+.019,.998,.12)
        fibres.append([a,a.lerp(b,.55)-Z*rng.uniform(.048,.175)-Y*.051,b])
    lines('Worn binding',fibres,.011,scar,0)
    for t in [.066,.098,.971]:
        sew(lambda u:cover_point(.026+.948*u,t,.132),thread,.026)
    cloth['construction']='Turned over crown, root let into shell'
    return surface(fn.shell,cloth,*([outer.shell] if outer else []))

def fixed_stud(face,x,z,r,m=aged):
    y=face(x,z)
    rod((x,y+.2,z),(x,y-.17,z),r*.78,hide,'Snap backing')
    stud(x,y-.116,z,r,m)

def fastening(face,x,z,w,h,m,style):
    # A loaded strap bridges the flap edge and lies flat under the buckle.
    # Feather both stitched ends into the actual support instead of leaving
    # a gap between a flat strap and a rolled shoulder.
    top=z+h*.5
    bottom=z-h*.5
    buckle_half=min(h*.21,2.38 if style=='clip' else w*.52)
    y=min(face(x+w*u,z+buckle_half*v) for u in (-.39,0,.39) for v in (-1,0,1))-.19
    def pt(t,b=0,o=0):
        zz=mix(bottom,top,t)
        xx=x+b*w*.5
        yy=face(xx,zz)
        # Bridge sharp steps between lid and shell with tension.
        tangent=min([yy]+[face(xx,zz+dq)+abs(dq)*.52
                            for dq in (-.48,-.22,.22,.48) if bottom<zz+dq<top])
        tangent=mix(yy,tangent,clamp(min(t,1-t)*h/.72))
        near=clamp(1-(abs(zz-z)-buckle_half)/.57)
        if style=='tongue': near=0
        recess=.115*clamp(1-min(t,1-t)*h/min(.49,h*.126))**2
        return V((xx,mix(tangent-.097,y,near)+recess-o,zz))
    strap=thick(grid('Bound strap',lambda t,b:pt(t,b*2-1),72,10,m),.221)
    strap['construction']='Recessed ends, box stitch and cross stitch'
    for s in (-1,1):
        line('Strap piping',lambda t:pt(t,s),.103,m)
        sew(lambda t:pt(.029+.942*t,s*.79,.12),thread,.023,.276)
    for sign in (-1,1):
        low=.029 if sign<0 else .971-min(w*.83/h,.175)
        high=low+min(w*.83/h,.175)
        for t in [low,high]:
            sew(lambda b:pt(t,b*1.6-.8,.127),thread,.028,.212)
        for k in (-1,1):
            sew(lambda t:pt(mix(low,high,t),k*(t*1.6-.8),.129),thread,.022,.251)
    if style=='clip':
        latch(V((x,y-.09,z)),Z,X,-Y)
        # Thread a doubled strip around the two outer ladder bars.
        for sign in (-1,1):
            def loop(t,b):
                a=t*pi
                return V((x+(b-.5)*min(1.75,w*.79),y-.23+.24*cos(a),
                          z+sign*(2.14+.26*sin(a))))
            thick(grid('Buckle return',loop,12,4,m),.109)
            def fold(t,b):
                a=pt(.5+sign*min(.389,3.54/h),b*1.52-.76,.085)
                return loop(1,b).lerp(a,t)-Y*(.069*sin(t*pi))
            thick(grid('Folded webbing',fold,12,4,m),.149)
            sew(lambda u:fold(.81,u)-Y*.089,thread,.026,.188)
    elif style=='slider':
        c=V((x,y-.26,z))
        frame('Cast slider',c,X,Z,w+.6,1.82,.193,steel)
        rod(c-X*(w*.595),c+X*(w*.595),.148,steel)
        block(c-Y*.082,w-.1,.22,.59,m,.093,'Folded tail')
    elif style=='brass':
        clasp(x,y,z,w)
    elif style=='toggle':
        rod((x-w*.94,y-.5,z-.11),(x+w*.94,y-.5,z+.11),.33,wood,'Wooden toggle')
        for s in (-1,1):
            path([(x+s*.21,y,z+.72),(x+s*.24,y-.86,z+.1),(x+s*.16,y-.82,z-.33),(x+s*.15,y,z-.68)],.105,khaki)
    for t in (0,1):
        for b in (-.75,0,.75):
            p=pt(t,b)
            assert p.y>=face(p.x,p.z)-.112,(slug,p)
    print('Seated strap',x,z,style,flush=True)

def field_cross(face,x,z,size):
    # The patch and its stitches bend over the same panel.
    a=size/6
    def patch(i,j):
        xx=x+a*i
        zz=z+a*j
        return V((xx,face(xx,zz)-.192,zz))
    # Share vertices through the centre so the applique is one piece.
    verts=[]
    ids={}
    faces=[]
    def corner(i,j):
        if (i,j) not in ids:
            ids[i,j]=len(verts)
            verts.append(patch(i/10,j/10))
        return ids[i,j]
    for i in range(-30,30):
        for j in range(-30,30):
            if -10<=i<10 or -10<=j<10:
                faces.append((corner(i,j),corner(i+1,j),corner(i+1,j+1),corner(i,j+1)))
    thick(mesh('Medical patch',verts,faces,cream),.149)
    path_points=[(-1,-3),(1,-3),(1,-1),(3,-1),(3,1),(1,1),(1,3),(-1,3),(-1,1),(-3,1),(-3,-1),(-1,-1)]
    for i,(u,v) in enumerate(path_points):
        s,t=path_points[(i+1)%12]
        sew(lambda a:patch(.95*mix(u,s,a),.95*mix(v,t,a))-Y*.088,thread,.035,.275)
