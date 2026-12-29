local L={}
setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_layout.script")),setmetatable(L,{__index=_G}))()
local function entry(i,w,h,sec,other)
    return {index=i,ids={i,other},w=w,h=h,sec=sec or ("item"..i)}
end
local function check(b)
    local claimed={}
    for _,a in ipairs(b.items) do
        assert(L.fits(b,a,a.x,a.y,a.rotated))
        local w,h=L.size(a,a.rotated)
        for y=a.y,a.y+h-1 do
            for x=a.x,a.x+w-1 do
                local k=y*b.cols+x
                assert(b.cells[y][x]==a and not claimed[k])
                claimed[k]=true
            end
        end
    end
    for y,row in pairs(b.cells) do
        for x in pairs(row) do assert(claimed[y*b.cols+x],"ghost occupancy") end
    end
end
local rifle=entry(1,5,2,"rifle",100)
do
    local pinned=entry(9,1,2)
    pinned.fixed=true
    local hints={[9]={x=2,y=2,w=1,h=2,sec="item9",rotated=true}}
    local packed=L.arrange({entry(8,3,2),pinned,entry(7,2,2)},4,3,hints,0,true)
    local it=packed.by_index[9]
    assert(it.x==2 and it.y==2 and it.rotated and it.fixed)
    assert(L.move(packed,it,2,2,false))
    print("PASS fixed rotated placement survives repack and overflow retry, still moves manually")
end
local b=L.plan({rifle,entry(2,1,1)},8,12,{})
assert(not L.move(b,rifle,2,1,false))
assert(L.move(b,rifle,1,2,false))
assert(L.move(b,rifle,1,3,true))
assert(not L.move(b,rifle,8,2,true))
assert(not L.move(b,rifle,3,0,false))
assert(not L.move(b,rifle,1,12,true))
assert(rifle.x==1 and rifle.y==3 and rifle.rotated)
for x=0,4 do
    for y=0,1 do
        local u,v,r=L.rotate(rifle,x,y,false)
        assert(u>=0 and u<2 and v>=0 and v<5 and r)
        u,v,r=L.rotate(rifle,u,v,r)
        assert(x==u and y==v and not r)
        local d={item=rifle,rotated=false}
        L.grab(d,(x+.125)/5,(y+.75)/2)
        assert(d.dx==x and d.dy==y)
        L.turn_drag(d)
        assert(d.rotated and d.dx==1-y and d.dy==x and d.gx==1.25-y and d.gy==x+.125)
        L.turn_drag(d)
        assert(not d.rotated and d.dx==x and d.dy==y and d.gx==x+.125 and d.gy==y+.75)
    end
end
do
    local d={item=rifle,rotated=false}
    L.grab(d,-1,.4)
    assert(d.centered and d.dx==2 and d.dy==0 and d.gx==2.5 and d.gy==1)
    L.turn_drag(d)
    assert(d.dx==0 and d.dy==2 and d.gx==1 and d.gy==2.5)
    -- Try every grab point and hovered cell in a 3x2 hole against
    -- the right edge. Neither an occupied cell nor a seam may be crossed.
    local item=entry(3,3,2)
    local grid={cols=5,rows=3,cells={{[2]=true},{[2]=true},{true,true,true,true,true}}}
    for cy=1,3 do for cx=1,5 do
        for dy=0,1 do for dx=0,2 do
            local x,y,ok=L.drag_position(grid,item,cx,cy,false,false,dx,dy)
            assert(ok==(cx>=3 and cy<=2))
            if ok then assert(x==3 and y==1) end
        end end
    end end
    local left,right={x=3,y=1,w=1,h=2},{x=4,y=1,w=2,h=2}
    local row={[3]=left,[4]=right,[5]=right}
    grid.map={row,row,{}}
    local _,_,ok=L.drag_position(grid,item,4,1,false,false,0,0)
    assert(not ok)
    print("PASS grabbed cells, fractional rotation, center fallback, tight edges and seams")
end
check(b)
local saved=L.snapshot(L.positions(b))
local promoted=entry(100,5,2,"rifle")
b=L.plan({entry(3,3,3),promoted},8,9,saved)
assert(promoted.rotated and promoted.x==1 and promoted.y==3)
assert(saved[1]~=saved[100])
check(b)
local other=entry(1,5,2,"different")
b=L.plan({other},8,4,saved)
assert(not other.rotated and not other.manual)
assert(not next(L.snapshot({[-1]={},[3]={x=1,y=1e19,w=1,h=1,sec="s"}})))
print("PASS bounds, self-overlap, atomic rejection, turning, stack promotion, stale ID and malformed save")
-- Inventory icon providers can report a different footprint in loot.
-- Keep the physical destination and refit the new shape when possible.
do
    local item=entry(5,1,2,"medkit")
    local original={[5]={x=3,y=2,w=1,h=1,rig=true,sec="medkit",manual=true}}
    local board=L.plan({item},4,4,original,2)
    assert(item.rig and board.rig.used==2 and board.used==0 and item.y==1)
    assert(L.snapshot(L.positions(board))[5].h==2)
    print("PASS changed icon footprint refits the correct rig")
end
math.randomseed(773)
for cols=5,21 do
    local items={}
    for i=1,75 do items[i]=entry(i,math.random(5),math.random(3)) end
    b=L.plan(items,cols,160,{})
    for n=1,150 do
        local it=items[math.random(#items)]
        local x,y=math.random(0,cols+1),math.random(0,b.rows+1)
        local r=math.random(2)==1
        local w,h=L.size(it,r)
        local free=x>=1 and y>=1 and x+w-1<=cols and y+h-1<=b.rows
        for _,v in ipairs(items) do
            local vw,vh=L.size(v,v.rotated)
            if v~=it and x<v.x+vw and v.x<x+w and y<v.y+vh and v.y<y+h then free=false end
        end
        local oldx,oldy,oldr=it.x,it.y,it.rotated
        assert(L.move(b,it,x,y,r)==free)
        if not free then assert(it.x==oldx and it.y==oldy and it.rotated==oldr) end
        check(b)
    end
    check(L.plan(items,math.max(5,cols-1),160,L.snapshot(L.positions(b))))
end
print("PASS 2,550 random moves vs independent rectangle checks")

-- Logical coordinates in separate grids can coincide. A failed transfer
-- must preserve both source occupancy and the destination's original state.
local function verify(board)
    local used={[board]=0,[board.rig]=0}
    local pending={}
    for _,it in ipairs(board.excess) do
        assert(it.excess and not it.rig and not it.x and not it.y and not pending[it])
        pending[it]=true
    end
    for _,it in ipairs(board.items) do
        if it.excess then assert(pending[it])
        else
            local dest=it.rig and board.rig or board
            local w,h=L.size(it,it.rotated)
            assert(it.x>0 and it.y>0 and it.x+w-1<=dest.cols and it.y+h-1<=dest.rows)
            for y=it.y,it.y+h-1 do
                for x=it.x,it.x+w-1 do assert(dest.cells[y][x]==it) end
            end
            used[dest]=used[dest]+w*h
        end
    end
    assert(#board.items==board.count+board.rig.count+#board.excess)
    for _,grid in ipairs({board,board.rig}) do
        local n=0
        for _,line in pairs(grid.cells) do for _ in pairs(line) do n=n+1 end end
        assert(n==grid.used and n==used[grid])
    end
end

local r=entry(1,4,2)
local t=entry(2,2,1)
local f=entry(3,1,1)
b=L.plan({r,t,f},4,4,{},3)
assert(not L.move(b,r,1,1,true,true))
assert(L.move(b,r,1,1,false,true))
assert(not L.move(b,t,1,1,false,true))
assert(L.move(b,t,1,3,false,true))
assert(L.move(b,f,1,1,false,false))
assert(not L.move(b,r,1,1,false,false))
assert(r.rig and not f.rig)
verify(b)
local save=L.snapshot(L.positions(b))
local r2=entry(1,4,2)
b=L.plan({entry(3,1,1),entry(2,2,1),r2},4,4,save,3,true)
assert(r2.rig and r2.x==1 and r2.y==1 and b.rig.used==10)
verify(b)
local fill={}
for i=1,14 do
    fill[i]=entry(i,1,1)
    fill[i].carried=true
end
b=L.plan(fill,4,3,{},3)
assert(b.rig.used==12 and b.used==2 and #b.items==14)
assert(not L.vacancy(b,fill[13],false,true))
verify(b)
print("PASS independent coordinates, cross-boundary rejection, repack and full rig")

-- A manual stack in the pack survives a smaller outfit. The displaced
-- rig item fits the free column only after a turn. Ordinary items cannot
-- spill back into quick access when only the rig grows.
local med,kit,ammo=entry(1,2,1),entry(2,2,2),entry(3,1,1)
b=L.plan({med,kit},3,4,{},2)
assert(L.move(b,med,1,2,false,true))
assert(L.move(b,kit,1,1,false,false))
b=L.plan({med,kit},3,2,L.snapshot(L.positions(b)),0)
assert(kit.manual and kit.x==1 and kit.y==1 and not kit.rotated)
assert(med.rotated and med.x==3 and med.y==1 and not med.excess and not med.rig)
verify(b)
local gear={med,kit,ammo}
b=L.plan(gear,3,2,L.snapshot(L.positions(b)),0)
assert(ammo.excess and not ammo.rig)
b=L.plan(gear,3,2,L.snapshot(L.positions(b)),4)
assert(ammo.excess and b.rig.count==0 and #b.excess==1)
verify(b)
b=L.plan(gear,3,3,L.snapshot(L.positions(b)),4)
assert(b.count==3 and #b.excess==0 and b.rig.count==0)
verify(b)
print("PASS preserved coordinates, automatic refit by rotation and no accidental rig access")

local blocks={entry(1,1,1),entry(2,1,1),entry(3,2,2)}
local split={[1]={x=2,y=1,w=1,h=1,sec="item1",manual=true},
             [2]={x=2,y=2,w=1,h=1,sec="item2",manual=true}}
assert(#L.plan(blocks,3,2,split,0).excess==1)
local held=L.arrange(blocks,3,2,split,0,false,nil,nil,nil,nil,nil,true)
assert(held.hold_loot and #held.excess==1 and held.excess[1].index==3)
assert(held.cells[1][2]==blocks[1] and held.cells[2][2]==blocks[2])
assert(#L.arrange(blocks,3,2,split,0,true,nil,nil,nil,nil,nil,true).excess==0)
b=L.arrange(blocks,3,2,split,0)
assert(#b.excess==0 and b.used==6)
verify(b)
blocks[3].protected=true
b=L.arrange(blocks,2,2,{},0)
assert(#b.excess==2 and b.cells[1][1].protected)
verify(b)
print("PASS fragmentation recovery and quest-item priority")

local all={}
for i=1,60 do all[i]=entry(i,math.random(4),math.random(3)) end
b=L.plan(all,9,6,{},3)
for n=1,3000 do
    local it=all[math.random(#all)]
    local to=math.random(2)==1
    local dest=to and b.rig or b
    local turn=math.random(2)==1
    local x,y=math.random(0,dest.cols+1),math.random(0,dest.rows+1)
    local w,h=L.size(it,turn)
    local valid=not it.excess and x>0 and y>0 and x+w-1<=dest.cols and y+h-1<=dest.rows
    for _,v in ipairs(all) do
        local vw,vh=L.size(v,v.rotated)
        if v~=it and not v.excess and v.rig==to and x<v.x+vw and v.x<x+w and y<v.y+vh and v.y<y+h then valid=false end
    end
    local oldx,oldy,oldr,oldgrid=it.x,it.y,it.rotated,it.rig
    assert(L.move(b,it,x,y,turn,to)==valid)
    if not valid then assert(it.x==oldx and it.y==oldy and it.rotated==oldr and it.rig==oldgrid) end
    if n%100==0 then b=L.plan(all,9,math.random(0,20),L.snapshot(L.positions(b)),math.random(0,4)) end
    verify(b)
end
print("PASS 3,000 random placements across both grids and 30 save rebuilds")

local P=setmetatable({ini_file=dofile("tests/ini.lua")},{__index=_G})
setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_profiles.script")),P)()
P.init()
local profile=P.rig("it_rig_patrol")
local pouch,mag,rounds,wide=entry(1,2,2),entry(2,1,1),entry(3,1,1),entry(4,3,1)
mag.mag=true
b=L.arrange({pouch,mag,rounds,wide},10,4,{},2,false,3,profile)
assert(not L.move(b,mag,1,1,false,"pocket"))
assert(not L.move(b,pouch,1,1,false,"pocket"))
assert(L.move(b,rounds,3,1,false,"pocket"))
assert(not L.move(b,pouch,2,1,false,true))
assert(L.move(b,pouch,3,1,false,true))
assert(not L.vacancy(b,wide,false,true))
assert(not L.move(b,wide,1,1,false,true))
local prev=L.snapshot(L.positions(b))
b=L.arrange({pouch,mag,rounds,wide},10,4,prev,2,false,3,profile)
assert(rounds.pocket and b.pockets.used==1 and b.rig.used==4)
b=L.arrange({pouch,mag,rounds,wide},10,4,prev,2,false,0,profile)
assert(not rounds.pocket and not rounds.rig and pouch.rig and pouch.x==3)
print("PASS compartment seams, pocket-only items, magazine exclusions and outfit removal")

local left,right,hidden=entry(1,2,1),entry(2,1,2),entry(-5,2,1)
b=L.plan({left,right,hidden},8,4,{},1)
assert(L.move(b,right,4,3,true,false))
assert(L.exchange_target(b,left,4,3,false,false)==right)
assert(not L.exchange_target(b,left,5,3,false,false))
assert(not L.exchange_target(b,left,hidden.x,hidden.y,false,false))
assert(L.exchange(b,left,right) and left.x==4 and left.y==3 and right.x==1 and right.y==1)
assert(right.rotated and not left.rotated and b.used==6)
check(b)
print("PASS equal footprint swaps and hidden cell collision rejection")

-- Compare every candidate against a cell-by-cell oracle independent of
-- the rectangle compiler, including positions outside the bounding box.
local sm=P.rig("it_rig_smersh")
local expected={"ABBCDEEF","ABBCDEEF",".G.H.I.."}
assert(sm.cols==8 and sm.rows==3 and sm.capacity==19 and #sm.parts==9)
local function expected_fit(x,y,w,h)
    if x<1 or y<1 or x+w-1>8 or y+h-1>3 then return false end
    local c=expected[y]:sub(x,x)
    if c=="." then return false end
    for j=y,y+h-1 do
        if expected[j]:sub(x,x+w-1)~=c:rep(w) then return false end
    end
    return true
end
local tested=0
for w=1,4 do for h=1,4 do
    local it=entry(1,w,h)
    for _,turn in ipairs({true,false}) do
        for y=0,4 do for x=0,9 do
            local ok=expected_fit(x,y,turn and h or w,turn and w or h)
            assert(L.inside(sm,it,x,y,turn)==ok)
            tested=tested+1
        end end
    end
end end
assert(tested==1600)
local twenty={}
for i=1,20 do
    twenty[i]=entry(i,1,1)
    twenty[i].carried=true
end
local pack=P.backpack("itm_backpack")
b=L.arrange(twenty,18,4,{},3,false,3,sm,pack)
assert(b.rig.used==19 and b.used==1 and not L.vacancy(b,twenty[20],false,true))
local packed=L.snapshot(L.positions(b))
b=L.arrange(twenty,18,4,packed,3,false,3,sm,pack)
for _,it in ipairs(twenty) do
    local a=packed[it.index]
    assert(a.rig==it.rig and it.x==a.x and it.y==a.y)
    assert(not it.rig or expected_fit(it.x,it.y,1,1))
end
verify(b)
print("PASS Smersh-AK 19 cells, 9 compartments, 1600 footprint tests, full rig and save round trip")

local custom=P.parse("AAA.BB/AAA.BB/AAA...")
local pair,single=entry(1,1,2),entry(2,1,1)
b=L.arrange({pair,single},6,3,{},3,false,3,sm,custom)
assert(b.capacity==13 and b.rig.capacity==19)
assert(L.move(b,pair,5,1,true,false))
assert(not L.move(b,single,6,1,false,false))
assert(not L.move(b,pair,4,1,true,false) and not L.move(b,pair,5,2,false,false))
assert(not L.move(b,pair,1,1,true,true))
assert(L.move(b,pair,2,1,true,true))
assert(not L.move(b,pair,2,2,false,true))
assert(not L.move(b,single,3,3,false,true))
assert(L.move(b,single,2,3,false,true))
assert(L.move(b,pair,5,1,false,false))
assert(L.move(b,single,1,3,false,false))
assert(b.used==3 and b.rig.used==0)
check(b)
for _,spec in ipairs({"","...","0x2","33x1","1x65","1x0","A/A.","AA/A.","A.A","A./.A","/A","A/","A//A","AB#","A1"}) do
    assert(not pcall(P.parse,spec),spec)
end
assert(P.backpack("equ_military_pack",1,99).rows==1 and P.backpack(nil).capacity==0)
assert(P.backpack("equ_military_pack",nil,2).rows==9 and P.backpack("unrated").rows==6)
assert(P.backpack("third_party",nil,32.9).rows==6 and P.backpack("third_party",nil,33).rows==8)
print("PASS custom backpack holes, rotated moves, collisions, malformed profiles and capacity overrides")

local G=setmetatable({},{__index=_G})
setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_geometry.script")),G)()
local function geometry(board,width,ratio)
    local panes=G.measure(board,width,ratio,43,2)
    local r,p,bag=panes[true],panes.pocket,panes[false]
    assert(p.y>r.bottom or p.x>=r.x+r.width)
    assert(bag.y>math.max(p.bottom,r.bottom) and panes.bottom>=bag.bottom)
    for _,a in ipairs({r,p,bag}) do
        assert(a.x>=0 and a.x+a.width<=width+.001 and a.scale>0)
        if a.slot then assert(a.slot.x+a.slot.w<a.left) end
        local g=a.grid
        for j=1,g.rows do for i=1,g.cols do
            local x,y,gap=G.at(a,a.left+(i-.5)*a.dx,a.top+(j-.5)*a.dy)
            assert(x==i and y==j and gap==(g.map~=nil and not g.map[j][i]))
        end end
        assert(G.at(a,a.left-.2,a.top)==nil)
    end
    assert(select(3,G.at(r,r.left+r.dx,r.top+r.dy/2)))
    assert(not select(3,G.at(r,r.left+2*r.dx,r.top+r.dy/2)))
    assert(select(3,G.at(r,r.left+1.5*r.dx,r.top+2*r.dy)))
    return p.y==0
end
local normal=L.arrange({},18,4,{},3,false,3,sm,pack)
for _,ratio in ipairs({5/9,.75,1}) do
    for _,width in ipairs({606,352,302,210}) do
        geometry(b,width,ratio)
        local beside=geometry(normal,width,ratio)
        if width==210 then assert(not beside) end
        if width>=352 and ratio==5/9 then assert(beside) end
    end
end
print("PASS geometry, mouse hit tests, gutter boundaries and pocket wrapping at 4:3, 16:9 and 3840x1600")

do
    local style=P.field()
    local test=L.arrange({},18,4,{},3,false,8,sm,P.parse("18x4"))
    local function verify(width,ratio,slot_cells,limit)
        local style=setmetatable({slot_cells=slot_cells,cell_size=limit},{__index=style})
        local q=G.measure(test,width,ratio,43,2,style,style.wrist)
        local r,b,p,w=q[true],q[false],q.pocket,q.wrist
        assert(b.dy<=limit and r.dy==b.dy and p.dy==b.dy and w.dy==b.dy)
        assert(r.dx==b.dx and p.dx==b.dx and w.dx==b.dx)
        assert(r.slot.w==b.slot.w and r.slot.h==b.slot.h and r.slot.w==b.dx*slot_cells)
        assert(b.left+18*b.dx<=width+.0001 and b.left==r.left)
        local edge=w.x
        for _,k in ipairs({"bracer","forearm","side","wrist"}) do
            local slot=w.slots[k]
            assert(slot.x>=edge and slot.w>0 and slot.y==w.slots.bracer.y)
            edge=slot.x+slot.w
        end
        assert(edge<=w.x+w.width+.0001)
        local glow,watch=w.slots.side,w.slots.wrist
        assert(style.wrist.side==1 and glow.w==watch.w and glow.h==watch.h)
        assert(watch.x-glow.x>=24*ratio-.0001)
        assert(w.y>=p.bottom or w.x>=p.x+p.width)
        if p.y==0 then
            assert(p.x>=r.x+r.width and w.x==p.x and w.y>p.bottom and w.bottom<=r.bottom+.0001)
        else
            assert(p.y>r.bottom)
        end
        assert(b.y>math.max(w.bottom,p.bottom,r.bottom))
    end
    for _,ratio in ipairs({5/9,.75,1}) do
        for _,width in ipairs({606,352,302,210}) do
            verify(width,ratio,style.slot_cells,style.cell_size)
            verify(width,ratio,2,16)
            verify(width,ratio,5,64)
        end
    end
end
print("PASS equal Field kit pitch and gear slots, Wrist wrapping and LTX scale limits across 36 layouts")

do
    local rigs,packs,layouts,hits={},{},0,0
    for line in io.lines("gamedata/configs/inventory_tetris/rigs.ltx") do
        local key=line:match("^(it_rig_%w[%w_]*)%s*=")
        if key then rigs[#rigs+1]=assert(P.rig(key)) end
    end
    for line in io.lines("gamedata/configs/inventory_tetris/backpacks.ltx") do
        local key=line:match("^([%w_]+)%s*=")
        if key and P.has_backpack(key) then packs[#packs+1]=P.backpack(key) end
    end
    assert(#rigs==12 and #packs==12)
    for _,rig in ipairs(rigs) do
        for _,pack in ipairs(packs) do
            local board=L.arrange({},pack.cols,pack.rows,{},rig.rows,false,3,rig,pack,P.hip("it_hip_cartridge"),10)
            for _,ratio in ipairs({1,5/6,.75,24/43,5/9,3/8}) do
                for _,cfg in ipairs({{316,70,0,5},{352,100,50,3},{410,100,100,2}}) do
                    local width,fill,alignment,rail=unpack(cfg)
                    local style=setmetatable({slot_cells=rail,grid_align=alignment,grid_scale=fill},{__index=P.field()})
                    local q=G.measure(board,606,ratio,43,2,style,style.wrist,width,{compact=true})
                    layouts=layouts+1
                    local panes={q[true],q.pocket,q.hip,q.wrist,q[false]}
                    for j,p in ipairs(panes) do
                        assert(p.x>=-.001 and p.x+p.width<=606.001 and p.dy==q[false].dy)
                        for k=1,j-1 do
                            local other=panes[k]
                            assert(p.x>=other.x+other.width-.001 or other.x>=p.x+p.width-.001
                                or p.y>=other.bottom-.001 or other.y>=p.bottom-.001,"overlapping panes")
                        end
                        if p.grid then
                            assert(p.left+p.grid.cols*p.dx<=p.x+p.width+.001)
                            for y=1,p.grid.rows do for x=1,p.grid.cols do
                                local i,r,gap=G.at(p,p.left+(x-.5)*p.dx,p.top+(y-.5)*p.dy)
                                assert(i==x and r==y and gap==(p.grid.map~=nil and not p.grid.map[y][x]))
                                hits=hits+1
                            end end
                        end
                    end
                end
            end
        end
    end
    print(("PASS %d layouts, %d cell and hole hit tests across every rig and backpack pairing"):format(layouts,hits))
end

do
    local style=P.field()
    local rig=P.expanded("it_rig_smersh",{left={sec="it_pouch_medical"},right={sec="it_pouch_utility"}})
    assert(rig.mounts.left and rig.mounts.right)
    for _,sec in ipairs({"it_case_hip","it_hip_cartridge","it_hip_trail","it_hip_light"}) do
        local test=L.arrange({},18,10,{},rig.rows,false,2,rig,P.parse("18x10"),P.hip(sec),10)
        for _,ratio in ipairs({5/9,.75,1}) do
            for _,width in ipairs({606,352,302,210}) do
                for _,compact in ipairs({true,false}) do
                    local q=G.measure(test,width,ratio,43,2,style,style.wrist,352,{compact=compact})
                    local h,r,p,w,b=q.hip,q[true],q.pocket,q.wrist,q[false]
                    assert(h.dx==b.dx and h.dy==r.dy and h.y>r.bottom and b.y>h.bottom)
                    assert(h.left+h.grid.cols*h.dx<=h.x+h.width+.001 and h.slot.x+h.slot.w<=h.left)
                    assert(h.y>p.bottom or compact and h.y==p.y and h.x>=p.x+p.width-.001)
                    assert(w.y>h.bottom or compact and w.y==h.y and w.x>=h.x+h.width-.001)
                    assert(w.slots.wrist.x+w.slots.wrist.w<=w.x+w.width+.001 and b.y>w.bottom)
                    if compact and width>=352 and ratio==5/9 then assert(h.y==p.y and h.y==w.y) end
                    for y=1,h.grid.rows do
                        for x=1,h.grid.cols do
                            local cx,cy,gap=G.at(h,h.left+(x-.5)*h.dx,h.top+(y-.5)*h.dy)
                            assert(cx==x and cy==y and not gap)
                        end
                    end
                end
            end
        end
    end
    print("PASS Pockets, Hip Pouch, Wrist order and hit tests in 96 compact and full layouts with Smersh mounts")
end

do
    local style=P.field()
    local test=L.arrange({},18,4,{},2,false,1,P.rig("it_rig_patrol"),P.parse("18x4"))
    for _,aspect in ipairs({5/9,.75,1}) do
        local inv=G.measure(test,352,aspect,43,2,style,style.wrist)
        local loot=G.measure(test,606,aspect,43,2,style,style.wrist,352)
        for _,key in ipairs({true,"pocket","wrist",false}) do
            local a,b=inv[key],loot[key]
            assert(a.dx==b.dx and a.dy==b.dy and a.top==b.top and math.abs(b.x-a.x-127)<.001)
        end
        for k,r in pairs(inv.wrist.slots) do
            local v=loot.wrist.slots[k]
            assert(math.abs(v.x-r.x-127)<.001 and v.y==r.y and v.w==r.w and v.h==r.h)
        end
        local narrow=G.measure(test,302,aspect,43,2,style,style.wrist,352)
        assert(narrow[false].left+18*narrow[false].dx<=302.001)
    end
end
print("PASS Patrol, pockets, Wrist and 72-cell pack match in loot, with narrow viewport fallback")

do
    local style=P.field()
    local assault=P.rig("it_rig_assault_mk2")
    local current=L.arrange({},18,10,{},assault.rows,false,2,assault,P.parse("18x10"))
    local view=G.measure(current,352,5/9,43,2,style,style.wrist)
    assert(view[true].grid.capacity==24 and view.pocket.y>view[true].bottom and view.wrist.y==view.pocket.y)
    -- A custom four-row rig still has room for a compact side column.
    local rig=P.parse("10x4")
    local test=L.arrange({},18,10,{},rig.rows,false,2,rig,P.parse("18x10"))
    local q=G.measure(test,352,5/9,43,2,style,style.wrist)
    local r,p,w=q[true],q.pocket,q.wrist
    assert(r.grid.capacity==40 and p.y==0 and w.x==p.x and w.bottom<=r.bottom)
    assert(p.x>r.left+r.grid.cols*r.dx and w.x+w.width<=352.001)
    for i=1,2 do
        local x,y,gap=G.at(p,p.left+(i-.5)*p.dx,p.top+p.dy/2)
        assert(i==x and y==1 and not gap)
        assert(not G.at(r,p.left+(i-.5)*p.dx,p.top+p.dy/2))
    end
    local flat=setmetatable({compact_wrist=false},{__index=style})
    local old=G.measure(test,352,5/9,43,2,flat,style.wrist)
    assert(old.pocket.y>r.bottom and old.wrist.y==old.pocket.y)
    assert(q[false].top<old[false].top and q[false].dy==old[false].dy)
end
print("PASS Assault Mk II, compact four-row rig and separate row override at 3840x1600")

local pouch,med=entry(1,1,1,"pouch"),entry(2,1,1,"med")
pouch.container=true
local refit=L.plan({pouch,med},18,4,{
    [1]={sec="pouch",w=1,h=1,x=2,y=3,rig=true},
    [2]={sec="med",w=1,h=1,x=3,y=3,rig=true},
},3,false,2,sm,pack)
assert(not pouch.rig and med.rig and refit.rig.used==1)
print("PASS no nested rigs without blocking another stack of the same size during refit")
