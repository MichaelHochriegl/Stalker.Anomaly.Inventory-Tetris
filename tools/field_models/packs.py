
name=slug[8:]
def rope(ps,r=.31):
    f=spline(ps)
    line('Hemp cord',f,r*.84,khaki,106)
    for i in range(3):
        def lay(t):
            along=(f(t+.001)-f(t-.001)).normalized()
            a=along.cross(Y).normalized()
            b=a.cross(along)
            theta=2*pi*(15*t+i/3)
            return f(t)+r*.53*(a*cos(theta)+b*sin(theta))
        line('Three strand braid',lay,r*.46,tan,230)
def seam(f,a,m=hide):
    line('Vertical seam',lambda t:f(a,.055+t*.89,.038),.114,m,105)
    sew(lambda t:f(a+.019,.061+t*.879,.049))
def bottom(fn,s,m=hide):
    grid('Reinforced boot',lambda u,t:fn(u*2*pi,.00015+t*s,.125),126,30,m,True)
    rim(fn,s,m,.18)
    sew(lambda t:fn(t*2*pi,s-.02,.17))
def roll(y,z,length,r,m):
    def blanket(u,t):
        a=u*2*pi
        x=length*(t-.5)
        k=r+.15*sin(a*7+t*7)+.095*cos(14*a+x*.52)+.07*cos(22*a+t*7)-.46*G((abs(x)-length*.275)/1.73)
        return V((x,y+k*sin(a),z+k*cos(a)))
    grid('Wool bedroll',blanket,108,124,m,True)
    for side in (-1,1):
        cx=side*length*.5
        rod((cx-side*.52,y,z),(cx,y,z),r*.975,m,'Blanket end')
        def spiral(t):
            a=t*pi*8.15
            k=r*(.08+t*.91)
            return V((cx+.023*side+.09*sin(t*31),y+k*sin(a),z+k*cos(a)))
        line('Rolled wool',spiral,.48,m,216)
        line('Fold shadow',lambda t:spiral(t)+V((.28*side,.44*sin(t*pi*8.15),.44*cos(t*pi*8.15))),.118,hide,240)
        x=side*length*.275
        def tie(t,b=0,o=0):
            a=t*2*pi
            return V((x+b*1.35,y+(r+.07+o)*sin(a),z+(r+.07+o)*cos(a)))
        thick(grid('Bedroll strap',lambda t,b:tie(t,2*b-1),90,8,leather,True),.22)
        for b in (-.77,.77):sew(lambda t:tie(t,b,.14))
        tab(x,y-r-.2,z,2.52,6.83,leather)
        tape([(x,y-1,z-r+.45),(x,y-4,z-r-2),(x,y-6,z-r-6)],2.3,hide)
if name=='forager':
    def neck(x,y,z,t,a):
        k=1+.088*sin(pi*t)-.54*G((t-.882)/.136)
        fold=(.33+1.04*G((t-.88)/.14))*sin(a*17+2.2*sin(3*t+a*4)+.31*cos(25*a))
        k+=fold*.083+.126*G((t-.978)/.047)
        return x*k+.53*sin(t*4.8),y*k,z+(.26*sin(5*a)+.45*sin(a*11))*t**5
    main=sack(0,0,.2,27,20,41,tobacco,2.72,4.35,1.63,neck)
    bottom(main,.211,hide)
    for s in (-1,1):
        seam(main,s*.76,leather)
        start=len(col.objects)
        pocket(s*11.85,-3.3,7.8,11.8,18.3,7.7,tobacco,'brass',leather)
        turn(start,(s*11.85,-3.3,12),s*.57)
    for j in range(2):
        ps=[main(t*pi/16,.858+.018*j,.45) for t in range(33)]
        rope(ps,.47)
    a=main(0,.866,.68)
    for s in (-1,1):
        rope([a+V(p) for p in [(0,0,0),(s*4,-1,1.6),(s*6,-1.7,.1),(s*4,-1.8,-1.38),(0,-1,0)]],.48)
        pts=[a+V(p) for p in [(0,-.8,0),(s*1.4,-3,-3),(s*1.6,-5.66,-7),(s*2.7,-6.5,-11-s*1.27)]]
        rope(pts,.405)
        q=pts[-1]
        for j in range(4):line('Stop knot',lambda t:q+V((.56*cos(t*pi*2),.56*sin(t*pi*2),-.36*j)),.25,khaki,24)
        for j in range(8):path([q-Z*.75,q+V((random.uniform(-.6,.6),random.uniform(-.42,.42),-2.37))],.086,tan)
    group('Suspension')
    harness(24,19.5,35.6,tobacco,leather)
elif name=='courier':
    main=sack(0,0,0,32,17.4,34,pine,5.1,5.9,1.19)
    bottom(main,.126,leather)
    outer=pocket(0,-7.95,4,27.8,22,4,pine,'none')
    if fitted: face=cover(main,29.3,.46,leather,hide,outer)
    else: flap(0,-12.47,32.8,31,17,leather,hide)
    for s in (-1,1):
        x=s*9.85
        if fitted: fastening(face,x,18.8,2.62,23,hide,'brass')
        else:
            vertical(x,-12.69,18.8,24,2.62,hide)
            clasp(x,-12.98,16.9,2.78)
            for z in [29,8.5]:stud(x,-12.85,z,.37)
        seam(main,1.26*s)
        start=len(col.objects)
        panel(s*16.1,0,18,9,13,leather)
        turn(start,(s*16.1,0,18),s*pi/2)
    group('Bedding')
    roll(-5.38,36,36,5.35,tan)
    group('Suspension')
    harness(31,17,35.25,pine,leather)



elif name=='trapper':
    main=sack(0,0,0,28,18,45,moss,4.4,5.25,1.22)
    bottom(main,.119)
    if fitted: face=cover(main,26,.713,moss,khaki)
    else: flap(0,-10.16,44.78,26.8,11.86,moss,khaki)
    for s in (-1,1):
        for j in (0,1):
            pocket(s*5.45,-8.12,4.4+14.76*j,10.88,14.4,5.73,drab if j==0 else moss,'brass',leather)
        sleeve=sack(s*14.77,-3.45,3.8,7.88,13.4,38.93,moss,3.8,4.55,1.29)
        rim(sleeve,.805,hide,.135)
        bottom(sleeve,.12)
        for t in [.315,.685]:belt(sleeve,t,.061,leather)
        if fitted:
            side=surface(sleeve.shell)
            fastening(side,s*14.77,34.8,2.38,11.88,leather,'brass')
            fastening(face,s*8.15,38.2,2.26,11.15,hide,'brass')
            continue
        tab(s*14.77,-10.33,34.8,2.38,11.88,leather)
        stud(s*14.77,-10.56,39.2,.38)
        vertical(s*8.15,-10.47,39.61,11.22,2.26,hide)
        tape([(s*8.15,-10.5,44.7),(s*8.15,-6.8,45.21),(s*8.15,4,44.97),(s*8,7,43)],2.19,hide,Y.cross(Z))
        clasp(s*8.15,-10.65,38.85,2.36)
    group('Leather suspension')
    harness(26,18,45,moss,hide)
elif name=='orderly':
    main=sack(0,0,0,32,18,41,red,5.9,6.3,.96)
    bottom(main,.129,hide)
    zipline(main,.82,slide=.943)
    for s in (-1,1):
        for j in (0,1):
            pocket(s*7.42,-8.45,3.26+j*10.4,14.45,10.32,5.6,red,'snap',hide)
        seam(main,s*1.13,hide)
        start=len(col.objects)
        pocket(s*15.37,-.3,4,11.7,23.5,6.03,red,'brass',hide)
        turn(start,(s*15.37,-.3,4),s*1.39)
    if fitted:
        upper=sack(0,-11.05,24.09,29.3,5.43,15.06,red,4.7,5.3,.68)
        face=cover(upper,27.6,.115,red,hide)
        field_cross(face,0,32.72,10.3)
        for s in (-1,1):fastening(face,s*11.4,32.06,1.86,11.76,hide,'brass')
    else:
        pocket(0,-8.5,24.09,29.3,15.06,5.43,red,'none')
        flap(0,-14.26,39.2,29.25,13.28,red,hide)
        cross(0,-14.54,32.72,10.3)
        for s in (-1,1):tab(s*11.4,-14.59,32.06,1.86,12.43,hide,'brass')
    group('Suspension')
    harness(31,18,41,red,hide)
elif name=='freighter':
    main=sack(0,0,1.28,37,23,56,khaki,4.8,5.8,1.57)
    bottom(main,.134,hide)
    for i in [-1,0,1]:
        fn=sack(i*12.32,-12.1,7.38,12.36,9.43,42.4,tan if i else khaki,3.9,4.9,1.61)
        rim(fn,.851,khaki,.113)
        line('Vertical piping',lambda t:fn(-.78,t*.78+.11,.095),.084,khaki)
        if fitted: fastening(surface(fn.shell),i*12.32,42.6,2.39,10.7,khaki,'brass')
        else: tab(i*12.32,-17.07,42.6,2.39,11.27,khaki,'brass')
    cap=sack(0,-3.86,48.26,38.31,23.57,12.18,tan,4.7,3.6,1.38)
    zipline(cap,.42,slide=.945)
    for s in [-1,1]:
        if fitted: fastening(surface(cap.shell),s*13.2,54.15,2.47,8.57,khaki,'clip')
        else: tab(s*13.2,-16.13,53.79,2.49,10.21,khaki,'clip')
        start=len(col.objects)
        pocket(s*17.84,-.4,6.36,13,28,6.1,khaki,'brass',leather)
        turn(start,(s*17.84,-.4,6.36),s*pi/2)
    for z in [12.26,28.83,39.94]:
        end=17.7 if fitted else 19
        tape([(-end,1,z),(-19.33,-12,z),(-17.23,-16.71,z),(-9,-17.24,z),(0,-17.36,z),(10,-17.42,z),(17.2,-16.67,z),(19.36,-12,z),(end,1,z)],2.61,khaki,Z,.24)
        for s in [-1,1]:
            q=V((s*10.73,-17.72,z))
            frame('Ratchet',q,X,Z,3.57,3.04,.22,steel)
            rod(q-Z*1.5,q+Z*1.5,.21,silver)
            block(q+X*(2.37*s),.61,.52,3.1,hide)
    group('Tubular frame')
    for s in (-1,1):
        x=s*20.55
        path([(x,9,.97),(x,9,38),(x,9,58),(s*18,9,62.12),(s*10,9,62.43),(0,9,62.43)],.93,silver,'Aluminium upright',96)
        rod((x,9,0),(x,9,3.31),1.12,rubber,'Frame boot')
        for z in [5,23,41,54]:
            rod((x,9,z-1.6),(x,9,z+1.6),1.09,hide)
            rod((x,9,z),(s*13,7,z),.71,steel)
    for z in [3.58,32,56.67]:rod((-20,10,z),(20,10,z),.82,silver,'Load rail')
    group('Load straps')
    harness(35,23,60,tan,khaki,True)
elif name=='marksman':
    main=sack(0,0,0,24,16,79,pine,4.1,5,1.25,lambda x,y,z,t,a:(x*(1-.17*t),y,z))
    bottom(main,.154,base)
    for s in (-1,1):
        def taper(x,y,z,t,a):
            return x*(1-.32*t)-s*.86*t,y*(1-.17*t),z
        tube=sack(s*5.64,-8.41,4,11.38,10.29,73+2*s,camo,3.48,5,1.1,taper)
        rim(tube,.882,pine,.12)
        bottom(tube,.104,pine)
        for j in [-1,1]:seam(tube,.78*j,pine)
        for t in [.285,.715]:
            belt(tube,t,.043,pine)
            latch(tube(0,t,.31),X,Z,-Y)
        p=sack(s*11.49,-1,7,5.33,11.3,26.71,pine,4,4.1)
        belt(p,.45,.071,web)
        zipline(p,.76)
        line('Long zip tape',lambda t:main(s*1.4,.15+t*.745,.12),.258,web)
        line('Long coil',lambda t:main(s*1.4,.15+t*.745,.33),.13,steel)
    for t in [.14,.59,.809]:
        w=13.12-2.6*t;z=t*79;d=-14.24+1.1*t
        end=w-3.1 if fitted else w
        tape([(-end,-1,z),(-w,-9,z),(-w*.77,d+.36,z),(0,d-.13,z),(w*.77,d+.36,z),(w,-9,z),(end,-1,z)],2.78,pine,Z,.23)
        latch(V((2,d-.29,z)),X,Z,-Y)
    group('Scabbard harness')
    harness(22,16,79 if fitted else 61,pine,web,True)
else:raise ValueError(name)
