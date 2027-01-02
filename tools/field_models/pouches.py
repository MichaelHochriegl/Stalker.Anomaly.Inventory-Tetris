
specs={'small':(1,8.35,16,5.62,khaki,hide,'snap'),
       'medium':(2,8.36,17,6.25,drab,khaki,'slider'),
       'large':(1,18.75,18.6,10.36,tobacco,khaki,'clip'),
       'tall':(1,8.35,25.12,5.63,moss,khaki,'slider'),
       'advanced':(2,8.55,22,6.86,charcoal,khaki,'slider')}
id=slug.split('_')[-1]
if id in specs:
    n,w,h,d,m,band,sty=specs[id]
    for i in range(n):
        sleeve_pouch((i-(n-1)*.5)*w,0,0,w,h,d,m,band,sty)
    group('Mounting')
    if n==2:block((0,d*.46,h*.5),1.87*w,.92,h*.89,m,.44,'Back board')
    rear_panel(w*n,d+(.46 if n==2 else 0),h,band if id!='small' else khaki)
elif id in ['medical','utility']:
    med=id=='medical'
    w,d,h=16.48,7.9,17.88
    m=red if med else tan
    softzip(0,0,h*.5,w,d,h,m,hide if med else khaki,.839)
    if med:cross(0,-d*.5-.168,h*.52,8.47)
    else:
        for i in [9.44,13.43]:molle(0,-d*.51-.137,i,13.9,khaki,4)
        pocket(0,-3.66,1.28,8.78,6.16,2.85,drab,'none')
    group('Mounting')
    rear_panel(w,d,h,m)
elif id=='ration':
    for x in (-4.65,4.65):
        sleeve_pouch(x,0,0,9.3,25.4,8.5,moss,khaki,'snap')
        pocket(x,-3.96,.6,8.1,7.8,3.2,drab,'snap')
    group('Mounting')
    block((0,4.02,12.7),17.8,1,23.4,drab,.44,'Back board')
    rear_panel(18.6,9,25.4,khaki)
elif id=='salvage':
    sleeve_pouch(0,0,0,19.1,25.3,9.5,tobacco,hide,'slider')
    softzip(0,-4.8,3.75,17.4,4.2,6.6,charcoal,hide,.72)
    group('Mounting')
    rear_panel(19.1,9.5,25.3,hide)
elif id=='light':
    softzip(0,0,5.47,21.88,6.5,10.94,tobacco,hide,.219)
    panel(0,-3.32,5.32,12.58,4.7,leather)
    for s in (-1,1):stud(s*5.31,-3.49,5.3,.292)
    rear_panel(21.88,6.5,10.94,hide)
elif id=='cartridge':
    sack(0,2.42,0,31.72,1.21,10.2,drab,5.4)
    for x in [-11.88,-3.96,3.96,11.88]:
        sleeve_pouch(x,0,0,7.86,10.4,5.2,moss,drab,'cartridge' if fitted else 'none')
        if not fitted:stud(x,-2.962,7.08,.7)
    rear_panel(31.7,6,10.31,drab)
elif id in ['trail','hip']:
    field=id=='hip'
    w=23.92 if field else 32.65
    d,h=8.67,11.81
    m=khaki if field else gusset
    band=drab if field else tan
    pouch=softzip(0,0,h*.5,w,d,h,m,web,.776)
    if not field:
        softzip(9.71,-4.58,5.89,10.69,3.12,8.4,red,hide,.19)
    for x in ([-6.3,6.3] if field else [-11.05,1.45]):
        if fitted:
            fastening(surface(pouch.shell),x,h*.5,2.48,h*.84,band,'clip')
            continue
        ribbing(x,-4.62,h*.5,2.48,h*.91,band)
        for s in [-1,1]:
            tape([(x,-4.62,5.9+s*5.21),(x,-3.5,5.9+s*5.69),(x,0,5.9+s*6.19),(x,3.32,5.9+s*5.62)],2.48,band,X,.2)
        latch(V((x,-4.84,5.88)),Z,X,-Y)
    rear_panel(w,d,h,band)
else: raise ValueError(slug)
