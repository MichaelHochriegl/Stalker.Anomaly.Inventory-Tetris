
name=slug[7:]
def loopbelt(z,h,m,rx=18,ry=12,style=2.75,fasteners=True,offset=0):
    def f(t,b,o=0):
        u,v=curve(t*2*pi,style)
        return V((u*(rx+o),ry+v*(ry+o),z+h*(b-.5)+.57*sin(2*t*pi)**2))
    thick(grid('Waist webbing',lambda u,v:f(u,v),164,6,m,True),.41)
    for b in [0,1]:
        line('Belt edge',lambda t:f(t,b),.18,m,146)
        sew(lambda t:f(t,abs(b-.095),.238),thread,.027)
    if fasteners:
        for s in (-1,1):
            q=f(s*.244,.5,.37)
            frame('Side buckle',q,Y,Z,3.54,h+.25,.202,steel)
            rod(q-Z*h*.52,q+Z*h*.52,.184,steel)
            block(q+Y*2.15,.42,1.4,h+.54,web,.166,'Keeper')
    return f
def slider(p,w,m=steel):
    frame('Adjuster',p,X,Z,w+.53,2.14,.186,m)
    rod(p-X*w*.5,p+X*w*.5,.176,m)
    block(p-Y*.095,w-.24,.31,.76,khaki if m==aged else drab,.127,'Adjustment loop')
def shoulder(s,x,z,H,m,webmat,wide=3.68,padded=False,crossed=False,rear=7,front=.48,back=23):
    q=s*x
    ry=back
    end=-s*x*.79 if crossed else s*x*.74
    pts=[(q,front,z-2),(q,front-.22,z+3.46),(q*1.029,front+.16,z+.58*(H-z)),(q*1.094,3,H-1.6),
         (q*1.084,8,H),(q*.987,14,H-.62),(q*.82,19.92,H-4.1),
         (q*.594 if crossed else q*.78,ry-1,H-9.26),(end*.17 if crossed else q*.75,ry,(rear+H)*.5-2),(end,ry,rear)]
    if not crossed:pts[-2]=(q*.746,ry,(rear+H)*.5-2)
    if crossed:pts[-2]=(q*.081,ry+s*.37,(rear+H)*.5-2)
    pt=tape(pts,wide,webmat,X,.31)
    if name!='marsh':
        q=pt(1)
        frame('Belt slide',q+Y*.42,X,Z,wide+.57,3.54,.19,steel)
        block(q+Y*.46,wide+.05,1.31,2.4,webmat,.25,'Reinforced end')
    pos=pt(.172)-Y*.33
    slider(pos,wide,aged if webmat==khaki else steel)
    if padded:
        pad=tape([pt(.235+.51*t/12,0,.24) for t in range(13)],wide+2.35,m,X,.87,True,.37)
        for t in [.076,.18,.28]:
            path([pad(t,b,.479) for b in (-1,-.5,0,.5,1)],.164,webmat)
        if name in ['assault_mk2','smersh']:
            for t in [.106,.21,.313]:
                thick(grid('Padded strap keeper',lambda u,v:pad(t+.042*(v-.5),u*2-1,.525),20,6,webmat),.173)
                for k in (-1,1):
                    sew(lambda u:pad(t+.016*k,u*1.94-.97,.627))
    return pt

def rig_panel(w,h,m,trim=hide,y=.35,z=0):
    fn=sack(0,y,z,w,1.86,h,m,5.25,8.35,.27,lambda x,y,z,t,a:(x,y+.012*x*x,z))
    for t in [.054,.941]:rim(fn,t,trim,.117)
    return fn
def attach(x,z,w,h,d,m,style='snap',band=None,f=.012):
    a=math.atan(2*f*x)
    y=f*x*x+.16
    i=len(col.objects)
    pocket(x,y,z,w,h,d,m,style,band)
    if style=='snap' and not fitted:
        vertical(x,y-d-.12,z+h*.518,1.59,1.02,hide,False)
        stud(x,y-d-.265,z+h*.516,.164,aged)
    turn(i,(x,y,z),a)
def brace(z,w,m,depth=23.51):
    panel(0,-depth,z,w,4.43,m)
    turn(len(col.objects)-5,(0,0,0),pi)
    for s in (-1,1):
        block((s*w*.366,depth-.08,z),2.52,1.31,4.71,m,.33,'Cross brace tab')
def wrap():
    for s in (-1,1):
        for j in [0,1]:
            x=s*(4.51+1.94*j)
            y=-.52+.014*x*x
            p=V((x,y,4.67))
            rod(p-Z*1.63,p+Z*1.63,.88,leather,'Leather loop')
            for k in (-1,1):
                q=p+Z*1.61*k
                rod(q,q+Z*.05*k,.73,hide)
                rod(q+Z*.05*k,q+Z*.073*k,.59,dark)
def fasten(t,pos):
    q=t(pos)
    frame('Fitting',q,X,Z,3.64,2.21,.2,steel)
if name=='cutaway':
    bag=sack(0,0,0,26,10.38,20.84,tobacco,5,4.64,1.37)
    if fitted:
        fastening(cover(bag,24.32,.505,tobacco,hide),0,10.9,3.27,10.39,leather,'brass')
    else:
        flap(0,-5.58,20.38,25.25,9.86,tobacco,hide)
        tab(0,-5.97,10.9,3.27,10.39,leather)
    panel(7.46,-5.48,6.17,6.08,5.47,khaki)
    for s in [-1,1]:
        for k in range(12):
            i=(k-5.5)*.49
            path([(7.46+i,-5.63,6.17+s*2.47),(7.35+i,-5.72,6.17+s*2.77),(7.39+i,-5.67,6.17+s*random.uniform(2.84,3.29))],.049,thread,n=6)
        frame('Sling mount',V((s*12.98,0,17)),Y,Z,4.39,3.48,.24,aged)
        block((s*12.79,0,14.61),.65,3.27,6.11,hide,.28)
    sling=tape([(-13,0,16.9),(-14,0,22.58),(-6,1,33),(6,3,44),(12,7,48),(15,12,45),(14,9.5,31),(13,0,16.9)],3.49,khaki,Y,.37)
    frame('Adjuster',sling(.244),Y,V((1,0,1)).normalized(),4.1,2.31,.23,steel)
    rear_panel(23,10.67,14,hide,z=3)
elif name=='hunter':
    loopbelt(4.76,6.1,leather,19,13,2.25,False)
    frame('Brass belt buckle',V((0,-.96,4.79)),X,Z,5.66,6.52,.38,aged)
    rod((-3.44,-1.2,4.84),(.5,-1.2,4.84),.19,aged)
    for z in [3.39,4.85,6.31]:
        stud(.16,-.234,z,.206,hide)
    wrap()
    for s in [-1,1]:
        attach(s*11.18,.38,8.89,8.34,4.85,leather,'snap',hide,.017)
        for t in [.195,.222,.249]:
            a=s*t*2*pi
            u,v=curve(a,2.25)
            q=V((u*19.68,13+v*13.76,5.34))
            rod(q-Z*2.15,q+Z*2.15,1.11,hide)
            rod(q+Z*2.15,q+Z*2.23,.86,dark)
        block((s*14.23,21.88,5.33),2.16,2.29,6.49,hide,.26)
elif name=='drum':
    for s in [-1,1]:
        x=s*10.79
        start=len(col.objects)
        fn=sack(x,0,6.55,21.2,21.4,8.69,drab,2.06,5.78,1.03)
        rim(fn,.851,khaki,.169)
        zipline(fn,.68,-2.16,2.16,.037)
        turn(start,(x,0,10.85),-pi/2,'X')
        ribbing(x,-4.75,11.56,2.23,17.33,khaki)
        slider(V((x,-5.1,10.32)),2.51)
        pt=tape([(x,-1.7,20.39),(x*1.13,-1,30),(x*1.15,2.15,40),(x*.85,8,43),(x*.46,15,37),(.19*s,11.39+s*.31,29),(-x,3.86,17.54)],3.31,khaki,X,.24)
        slider(pt(.176)-Y*.23,3.31)
    for z in [7.71,14.44]:block((0,2,z),12,.59,3.14,hide,.184,'Drum bridge')
elif name in ('smersh','scout','marsh'):
    is_marsh=name=='marsh'
    m={'smersh':drab,'scout':camo,'marsh':moss}[name]
    webmat=pine if is_marsh else drab
    if is_marsh:
        for z in [5,13.4]:
            block((0,.52,z),19.6,.41,2.74,pine)
            tape([(-8,0,z),(-11,9,z),(-7,21,z),(0,23,z),(7,21,z),(11,9,z),(8,0,z)],2.61,m,Z,.21)
    else:
        loopbelt(9,4.78,webmat,19)
        if name=='smersh':
            latch(V((0,-.51,9)),X,Z,-Y)
            for s in [-1,1]:
                frame('Keeper',V((s*4.44,-.45,9)),X,Z,1.24,5.36,.222,steel)
    for s in (-1,1):
        if is_marsh:
            attach(s*6.86,0,8.23,22.1,6.77,m,'snap')
            x,z,height=6.9,21.8,46
        elif name=='scout':
            attach(s*7.54,3.8,9.9,13,5.71,m,'snap')
            attach(s*15.51,0,8.68,20.25,7.56,m,'snap')
            x,z,height=14,18.43,43.72
        else:
            attach(s*10.72,0,10.54,19.33,9.67,m,'clip',khaki)
            start=len(col.objects)
            pocket(s*16.95,6.54,1.44,11.28,16.32,7.32,drab,'clip',khaki)
            turn(start,(s*16.95,6.54,1.44),s*1.07)
            x,z,height=12.92,16.65,47.78
        shoulder(s,x,z,height,m,webmat,3.26,not is_marsh,name=='smersh',6 if is_marsh else 9,.012*x*x,23)
    if name!='smersh':brace(28.55 if is_marsh else 31.7,11.59 if is_marsh else 23.41,m,22.63)
    if name=='smersh':
        brace(33.34,18.34,drab,21.86)
        start=len(col.objects)
        pocket(0,-23.6,3.2,19.21,13.11,6.63,drab,'pair',khaki)
        turn(start,(0,0,0),pi)
else:
    # Front plates, shoulder widths, pocket rows and closure hardware.
    designs={
        'issue':(32,15.9,36.57,khaki,khaki,3.76,False),
        'patrol':(31.3,20,45.46,tan,khaki,3.77,False),
        'type56':(38.1,21.5,43.88,moss,drab,3.21,False),
        'field_mk2':(35.64,22.69,45.55,tan,khaki,4.68,True),
        'gunner':(37.31,26.86,44.72,pine,pine,4.36,False),
        'assault_mk2':(39.2,31.16,47.15,charcoal,web,6.73,True)}
    w,h,H,m,band,width,padded=designs[name]
    rig_panel(w,h,m,band)
    waist=h*.34
    loopbelt(waist,3.62,band,w*.53,12,2.24)
    if name!='issue':loopbelt(h*.76,3.38,band,w*.53,12,2.24)
    for s in (-1,1):
        x=w*.326
        shoulder(s,x,h-.66,H,m,band,width,padded,name=='type56',waist,front=.012*x*x)
    if padded:brace(H-11,w*.598,m,22.48)
    if name in ('issue','patrol'):
        for i in [-1,0,1]:
            attach(i*9.39,.31 if name=='patrol' else 1.69,9.56,17.28 if name=='patrol' else 11.74,5.86,tan,'snap',leather)
    if name=='type56':
        for i in [-1,0,1]:attach(i*8.64,.25,8.79,20.48,6.86,moss,'toggle',drab)
        for s in (-1,1):attach(16.13*s,3.67,7.86,11.36,5.17,drab,'toggle',khaki)
    if name=='field_mk2':
        attach(0,1.51,18.93,18.79,7.83,tan,'brass',hide)
        for s in (-1,1):attach(13.45*s,.33,9.55,14.26,5.63,khaki,'snap')
    if name=='gunner':
        for i in [-1.5,-.5,.5,1.5]:attach(i*8.62,0,8.85,25.68,7.54,pine,'snap')
        for s in (-1,1):
            start=len(col.objects)
            pocket(s*18.6,8.44,1.84,8.42,19.83,4.83,moss,'brass',pine)
            turn(start,(s*18.6,8.44,0),s*1.3)
    if name=='assault_mk2':
        for j in range(2):
            for i in [-1.5,-.5,.5,1.5]:attach(i*8.58+sgn(i)*1.58,j*14.56+.61,8.84,13.87,6.53,charcoal,'clip',web)
        block((0,-.79,15.44),2.43,.5,30.9,web,.24,'Zip tape')
        for i in range(135):block((.105*(-1)**i,-1.14,.25+i*.224),.68,.22,.11,steel,.046,'Zip tooth')
        frame('Puller',V((0,-1.48,28.16)),X,Z,1.24,3.63,.213,steel)
        rear=sack(0,23.37,0,30,3.54,30.82,charcoal,5.5,6,.45)
        for t in [.076,.91]:rim(rear,t,web,.102)
        for j in range(5):
            n=len(col.objects)
            molle(0,-25.23,5.5+4.5*j,22.14,web,6)
            turn(n,(0,0,0),pi)
