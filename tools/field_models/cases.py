
name=slug[8:]
def enamel(name,col,metal=.38):
    m=material(name,col.split(),.48,metal,.58,1.08)
    nt=m.node_tree; link=nt.links.new
    def node(k,x,y):
        a=nt.nodes.new('ShaderNode'+k);a.location=(x,y);return a
    # Patchy exposed metal collects near bevels. Break up scuffs with two
    # scales of pitting and chipped edges rather than painting on a reflection.
    bs=nt.nodes.get('Principled BSDF')
    geom=node('NewGeometry',-1000,-1140)
    coord=node('TexCoord',-1200,-620)
    vec=coord.outputs['Object']
    chip=node('TexNoise',-955,-564)
    chip.inputs['Scale'].default_value=2.14
    chip.inputs['Detail'].default_value=4.2
    chip.inputs['Roughness'].default_value=.69
    link(vec,chip.inputs[0])
    def op(mode,a,b,x,y):
        n=node('Math',x,y);n.operation=mode
        for i,k in enumerate([a,b]):
            if isinstance(k,(float,int)):n.inputs[i].default_value=k
            else:link(k,n.inputs[i])
        return n.outputs[0]
    curvature=op('SUBTRACT',geom.outputs['Pointiness'],.5,-720,-1060)
    boost=op('MULTIPLY',curvature,2.1,-540,-1050)
    signal=op('ADD',boost,chip.outputs[0],-340,-610)
    ramp=node('ValToRGB',-110,-680)
    link(signal,ramp.inputs[0]);ramp.color_ramp.elements[0].position=.70;ramp.color_ramp.elements[1].position=.792
    layer=node('MixRGB',172,310)
    link(ramp.outputs[0],layer.inputs[0]);link(bs.inputs['Base Color'].links[0].from_socket,layer.inputs[1])
    layer.inputs[2].default_value=rgb('b1a58d' if metal>.36 else '877968')
    link(layer.outputs[0],bs.inputs['Base Color'])
    return m
olive=enamel('Old enamel / olive','2c241e 353426 494a34 5c5941 716a51 93795e')
slate=enamel('Blue cooler','272a2e 324356 485969 516777 818885',.17)
ox=enamel('Red lacquer','331f18 63291b 9e4025 b55332 ca6940 d38c5b')
chalk=enamel('Aged cream','745946 a59581 c9b9a2 e1d7bc e4dfca',.15)
mustard=enamel('Enamel / ochre','4c381d 785329 946d31 af884b c4a278')
gun=enamel('Gunmetal','211e1a 27272a 35363a 404142 554d43 7a6852',.59)
bronz=enamel('Sand finish','443322 65513a 82684d 967b5b b19872',.24)
poly=enamel('Graphite resin','19191b 1c1e20 28282a 333438 4b4c4a 625d52',.16)
safety=material('Orange tab',['923811','c5551b','e78a3b'],.44)
yellow=material('Faded yellow',['69512e','967328','c09635','deb54b','f2d783'],.7)
white=material('Painted mark',['716757','a39888','cbc4ae','ebe4d4'],.71)
def screw(x,y,z,r=.29,m=steel):
    rod((x,y+.03,z),(x,y-.095,z),r,m,'Rivet')
    box('Slot',(x,y-.1,z),(X+Z,Y,X-Z),(1.21*r,.019,.15*r),dark,.008)
def lock(x,y,z,m=silver,under=steel,k=1,button=None):
    def b(u,v,t,w,d,h,mat,r=.11):
        block((x+k*u,y-k*v,z+k*t),w*k,d*k,h*k,mat,r*k,'Clasp')
    b(0,.27,-.63,3.54,.56,6.69,under,.27)
    if fitted:
        # Back the latch against the tub and support both pivot pins.
        b(0,-.32,-.63,3.25,.84,6.36,under)
        b(0,.70,-.31,1.56,.64,2.77,under)
    for i in [-1,1]:
        for j in [-1,1]:screw(x+1.24*i*k,y-.579*k,z+(2.61*j-.63)*k,.239*k,m)
    for j in [-1.22,.84]:
        rod((x-1.42*k,y-.78*k,z+j*k),(x+1.42*k,y-.78*k,z+j*k),.373*k,m)
    frame('Over-centre clasp',V((x,y-.932*k,z-.34*k)),X,Z,2.08*k,2.93*k,.169*k,m)
    b(0,1.07,-1.55,1.78,.44,3.55,m,.19)
    b(0,1.22,-3.04,1.86,.48,.41,m)
    if button:b(0,1.34,-1.61,1.38,.22,.96,button)
def hinge(x,y,z,w=4):
    block((x,y+(.02 if fitted else .26),z),w,1.0 if fitted else .52,4.52,gun,.23,'Hinge leaves')
    for j in range(5):
        rod((x+w*(j/5-.5),y+.66,z),(x+w*((j+.94)/5-.5),y+.66,z),.38,silver if j%2 else steel,'Hinge knuckle')
    for i in [-1,1]:
        for j in [-1,1]:rod((x+w*.31*i,y+.41,z+1.49*j),(x+w*.31*i,y+.64,z+1.49*j),.21,steel)
def grip(x,y,z,w,h,m=steel,up=True):
    us=1 if up else -1
    for s in [-1,1]:
        a=x+w*.5*s
        if up:
            block((a,y,z+.13),3.1,3.48,.46,m,.21,'Pivot mount')
            for j in [-1,1]:rod((a,y+j*1.25,z+.22),(a,y+j*1.25,z+.45),.244,silver)
        else:
            block((a,y+.58,z),3.42,1.38,2.69,m,.34,'Mount')
            for j in [-1,1]:screw(a+1.19*j,y-.14,z,.248)
        rod((a-1.09,y,z+.49*us),(a+1.09,y,z+.49*us),.49,steel)
        rod((a,y,z),(a,y,z+h*us),.49,m)
    rod((x-w*.5-.16,y,z+h*us),(x+w*.5+.16,y,z+h*us),.524,m)
    rod((x-w*.38,y,z+h*us),(x+w*.38,y,z+h*us),.715,web if m==silver else m,'Grip')
    for j in range(12):
        a=x+w*.061*(j-5.5)
        rod((a-.055,y,z+h*us),(a+.055,y,z+h*us),.738,rubber)
def mark(x,y,z,poly,m=white):
    thick(mesh('Stencil',[(x+u,y,z+v) for u,v in poly],[tuple(range(len(poly)))],m,False),.024)
def stencil(name,y,z):
    if name=='ammo':
        for x in [-1.24,1.24]:
            mark(x,y,z,[(-.81,-3),(.81,-3),(.81,.25),(.48,.86),(-.48,.86),(-.81,.25)],yellow)
            mark(x,y,z,[(-.51,1.04),(.51,1.04),(.43,2.35),(0,3.32),(-.43,2.35)],yellow)
            block((x,y,z-3.31),1.69,.048,.29,yellow,.018)
    elif name=='magazine':
        for x in [-5.1,0,5.1]:
            for dx,w in [(-.97,.41),(0,1.16),(.97,.41)]:
                grid('Magazine stencil',lambda t,b:(x+dx+w*(b-.5)-2.89*t*t,y,z+4.1-7.62*t-.19*dx*t),22,1,yellow)
            block((x,y,z+4.45),2.65,.042,.41,yellow,.013)
    elif name=='parts':
        grid('Gear emblem',lambda t,b:((2.3+b*1.45)*sin(2*pi*t),y,z+(2.3+b*1.45)*cos(2*pi*t)),60,1,white,True)
        for i in range(8):
            v=V((sin(i*pi/4),0,cos(i*pi/4)))
            box('Tooth',V((0,y,z))+v*4,(v,Y,v.cross(Y)),(1.46,.026,1.62),white,.012)
    elif name=='armor':
        for s in [-1,1]:
            mark(0,y,z,[(s*a,b) for a,b in [(1.56,5.36),(2.39,5.36),(2.67,3.3),(4,1.47),(4,-4.43),(2.66,-4.43),(2.66,1.58),(.17,1.58),(.17,2.28),(1.48,2.54)]])
        for j in range(3):block((0,y,z-3.54+1.88*j),4.63,.045,1.48,white,.02)
    elif name.startswith('food'):
        s=.67 if name=='food_small' else 1.12
        block((0,y,z-.98*s),.49*s,.06,4.09*s,white,.029)
        block((0,y,z+.99*s),1.72*s,.073,.77*s,white,.021)
        for j in range(4):block(((j-1.5)*.49*s,y,z+2.18*s),.218*s,.056,1.83*s,white,.026)
def patina(w,d,h,m):
    # Fine scratches broken up along impact-prone edges.
    cuts=[]
    for i in range(132):
        s=random.choice([-1,1]);a=random.uniform(-1,1)
        if i%2:
            x=a*(w*.5-1.95);z=random.choice([1.51,h*.47])+random.uniform(-.35,.35)
        else:
            x=s*(w*.5-random.uniform(1.74,2.95));z=random.uniform(1.46,h*.76)
        q=V((x,-d*.5-.017,z))
        v=V((random.uniform(-.66,.66),0,random.uniform(-.36,.36)))
        cuts.append([q,q+v*.49+Z*.046,q+v])
    lines('Paint wear',cuts,.017,m,0)
def tin(kind,w,d,h,m,lid,depth,r,clasps,gripwidth=0):
    seam=h-depth
    block((0,0,seam/2),w,d,seam,m,r,'Lower tub')
    block((0,0,seam-.42),w+.18,d+.18,.81,m,.26,'Folded rim')
    block((0,0,seam+.096),w+.33,d+.33,.243,rubber,.113,'Dust seal')
    block((0,0,seam+.44),w+.65,d+.65,.56,lid,.216,'Lid bead')
    block((0,0,seam+depth*.5+.18),w+.39,d+.39,depth-.36,lid,min(r,depth*.37),'Lid')
    block((0,0,.33),w+.04,d+.04,.67,m,.3,'Base flange')
    for x in clasps:lock(x,-d*.5-.34,seam,silver if kind!='magazine' else steel,gun,.734 if h<=15 else 1)
    for s in [-1,1]:
        hinge(w*.32*s,d*.5+.31,seam)
        if kind!='food_small':
            for j in [-1,1]:
                block((s*(w*.5-1.72),j*(d*.5-1.72),.04),2.85,2.85,.56,web,.26,'Foot')
    if gripwidth:grip(0,0,h,gripwidth,4.52,silver if kind!='parts' else gun)
    patina(w,d,h,steel)
    return seam

if name=='medical':
    softzip(0,0,11.86,23,11,23.72,rust,web,.907)
    sack(0,-5.34,2,20.78,2.11,19.74,red,5,6.8,.69)
    cross(0,-6.69,12.27,10.48)
    carry(0,0,23.34,12,4.35,web)
    rear_panel(22.5,10.86,19,web,z=2.37)
elif name=='docs':
    for i in range(8):
        start=len(col.objects)
        block((.08*i,(i-3.5)*.25,9.89),9.21,.159,18.85+.22*(i%4),cream if i%2 else tan,.063,'Folded papers')
        turn(start,(0,0,9.6),.017*(i-4),'Y')
    for s in (-1,1):
        block((0,1.42*s,9.21),10.99,.53,18.47,leather,.246,'Cover')
        for side in (-1,1):
            sew(lambda t:(5.03*side,s*1.707,.46+17.6*t),tan,.036,.375)
            sew(lambda t:(-5.02+10.06*t,s*1.707,9.21+8.77*side),tan,.036,.375)
    rod((-5.1,0,.1),(-5.1,0,18.42),1.6,hide,'Leather spine')
    tape([(2.69,-1.84,8.38),(5.15,-1.86,8.38),(5.86,-1.42,8.38),(5.86,1.42,8.38),(5.14,1.9,8.38),(2.45,1.91,8.38)],2.61,leather,Z,.26)
    stud(3.83,-2.14,8.38,.81)
elif name=='ammo':
    tin(name,21,15,21,olive,olive,4.2,1.11,[0],12)
    stencil(name,-7.535,7.85)
elif name=='ammo_large':
    tin(name,46,26,24,olive,olive,5.4,1.6,[-14,14])
    for s in [-1,1]:
        block((s*14,0,24),3.24,26.42,1.83,olive,.49,'Lid runner')
        for j in [-1,1]:
            block((s*20.78,j*11.05,12.19),4.74,4.92,24.38,olive,.88,'Corner buffer')
            screw(s*20.81,j*13.53,21.74,.65)
        start=len(col.objects)
        grip(s*13.96,-14.14,13,9,4,steel,False)
        turn(start,(0,0,0),pi)
    block((0,-13.02,8.11),39.16,.06,2.18,yellow,.025,'Stencil band')
    for t in [-8.65,0,8.65]:block((t,-13.37,9.48),2.46,1.51,14.46,olive,.51,'Draw rib')
elif name=='magazine':
    tin(name,40,22,22,olive,olive,3.72,1.05,[0])
    for s in [-1,1]:
        block((s*12.98,0,22),1.87,22.15,.84,olive,.36)
        for j in [-1,1]:
            block((s*18.72,j*10.08,9.39),2.56,2.41,18.7,olive,.38)
            for z in [2,16]:screw(s*18.71,-11.33,z,.385)
    frame('Recessed handle',V((0,0,22.49)),X,Y,14,9.25,.58,steel)
    rod((-5,4.59,22.55),(5,4.59,22.55),.814,gun)
    for s in [-1,1]:block((6*s,-4.58,22.36),2.21,2.2,.96,gun,.31)
    stencil(name,-11.043,8.11)
elif name=='food_small':
    tin(name,23,14,10.26,mustard,silver,3.31,2.21,[-6.56,6.56])
    stencil(name,-7.04,3.62)
elif name=='food':
    tin(name,32,22,22,slate,chalk,4.65,2.45,[],18)
    for s in [-1,1]:
        block((s*10.6,-10.98,8.41),1.15,.87,13.61,slate,.421)
        q=V((s*16.36,0,17.42))
        frame('Closure',q,Y,Z,7.37,4.5,.4,steel)
        block(q,1.83,6.59,2.22,slate,.73)
    block((0,-11.28,17.15),6.42,.82,2.23,chalk,.34)
    stencil(name,-11.04,8.35)
elif name=='parts':
    seam=tin(name,41,20,20.5,gun,ox,5.67,1.73,[-13.23,13.23],17)
    block((0,0,seam-1.7),41.21,20.19,3.35,ox,.68,'Tool tray')
    for s in [-1,1]:
        for j in [-1,1]:block((s*18.91,j*8.46,5.56),3.85,3.85,10.86,gun,.91)
    stencil(name,-10.04,6.27)


elif name in ['weapon','weapon_large','pistol']:
    pistol=name=='pistol'
    long=name=='weapon_large'
    w,d,h,m=(31,24,10.8,poly) if pistol else ((112,32,14.4,poly) if long else (67,30,16.3,bronz))
    seam=h*.51
    block((0,0,seam*.5),w,d,seam,m,1.63,'Impact tub')
    block((0,0,(h+seam)*.5),w+.08,d+.08,h-seam,m,1.54,'Impact lid')
    for s in (-1,1):
        block((0,0,seam+s*.48),w+.86,d+.88,.79,m,.29,'Water seal')
        for z in [seam-.44,seam+.44]:
            block((0,0,z),w+1,d+.96,.34,m,.135,'Seal lip')
    block((0,0,seam),w+.7,d+.82,.29,rubber,.112,'Gasket')
    # Both shells have integral, narrow injection-moulded ribs.
    for sign in (-1,1):
        for fraction in ([.371] if pistol else ([.113,.168,.348,.411] if long else [.265,.367])):
            x=sign*w*fraction
            block((x,0,h-.2),1.37,d-.69,1.49,m,.54,'Load rib')
            for j in [-1,1]:
                y=j*(d*.5-.19)
                for z in [seam*.51,h*.736]:
                    block((x,y,z),1.44,1.47,h*.43,m,.51,'Vertical rib')
            block((x,0,.146),1.38,d-2,1.03,m,.48,'Bottom rib')
        for j in [-1,1]:
            x=sign*(w*.5-.75)
            y=j*(d*.5-2.46)
            for z in [seam*.54,h*.743]:
                block((x,y,z),2.72,5.67,h*.426,m,.73,'Corner block')
            block((x-sign*.53,y,.12),2.89,3.96,1.02,web,.32,'Corner foot')
        for k in ([.16,.33] if long else [.284]):
            hinge(sign*w*k,d*.5+.5,seam,4.1 if pistol else 6.7)
        lock(sign*w*(.31 if pistol else .323),-d*.5-.49,seam,aged if pistol else gun,poly,.88 if pistol else 1.52,safety if long else None)
    if long:
        for i in [-1,1]:lock(i*16,-d*.5-.42,seam,gun,poly,1.21,safety)
    if pistol:
        for t in [-8.2,-4.7,-1.2]:block((0,t,h-.127),20.31,1.65,.94,gun,.34,'Lid flute')
        block((0,5.85,h+.06),18.33,8.36,.41,web,.16,'Recess')
        frame('Folding handle',V((0,6.12,h+.57)),X,Y,14.28,5.27,.64,gun)
        for s in [-1,1]:rod((s*5.42,3.48,h+.55),(s*7.64,3.48,h+.55),.91,steel)
    else:
        grip(0,-d*.5-1.16,seam-1.36,19.5,3.98,gun,False)
        for s in [-1,1]:
            block((s*(w*.5-2),0,h-.13),2.11,d*.72,1.46,m,.624)
            for k in [-1,1]:screw(s*(w*.5-3.85),-d*.5-.02,seam+k*2.39,.402)
    patina(w,d,h,steel)
elif name=='armor':
    w,d,h=36,32,55
    block((0,0,22.16),w,d,44.32,olive,1.91,'Armoured trunk')
    block((0,0,22.21),28.21,d+.33,43.92,gun,1.06,'Front and rear cladding')
    block((0,0,45.21),w+1.66,d+1.7,1.76,gun,.69,'Seal')
    block((0,0,44.29),w+.49,d+.55,.39,web,.166,'Gasket')
    block((0,0,49.81),w+1.11,d+.91,10.24,gun,2.44,'Armour lid')
    block((0,0,54.89),w*.73,d*.71,.74,olive,.3,'Panel')
    block((0,0,2.21),w+1,d+1,4.21,gun,1.33,'Base')
    for s in (-1,1):
        block((s*9.67,0,55),3.91,d+.46,2.38,gun,.78,'Top skid')
        lock(s*9.67,-d*.5-.88,44.47,silver,gun,1.54)
        for j in [-1,1]:
            block((s*15.3,j*13.85,23.2),4.63,5.1,42.72,olive,.624,'Corner rail')
            block((s*15.3,j*13.85,3.12),6.71,6.55,6.21,gun,1.29,'End plate')
            for z in [8,40]:
                rod((s*15.41,j*16.36,z),(s*15.41,j*16.68,z),.61,steel)
        hinge(s*10,d*.5+.67,44.9,8.36)
        start=len(col.objects)
        grip(0,-19.11,33,10.82,5.37,gun,False)
        turn(start,(0,0,0),s*pi/2)
        for k in [12.1,38.67]:block((s*18.31,0,k),1.23,20.84,2.49,gun,.54)
    grip(0,-17.35,15.41,12.41,5.62,steel,False)
    stencil(name,-16.22,27.04)
    patina(w,d,h,silver)
else:raise ValueError(name)
