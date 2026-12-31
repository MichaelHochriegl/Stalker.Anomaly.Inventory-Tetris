local ini=dofile("tests/ini.lua")
local function module(name)
    local x=setmetatable({},{__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_"..name..".script")),x)()
    return x
end
inventory_tetris_layout=module("layout")
inventory_tetris_access={medical=function(sec) return sec=="bandage" end}
function SYS_GetParam(_,sec,key,default)
    if sec=="mag" and key=="is_mag" then return true end
    if sec=="ammo" and key=="class" then return "AMMO" end
    return default
end
local S,L=module("sort"),inventory_tetris_layout
local function read(extra,priorities)
    local P=module("profiles")
    function ini_file(k)
        return ini(k,k:match("interaction") and {smart_sort=extra,sorting_priorities=priorities})
    end
    P.init()
    return P.sort_config(),P
end
local cfg,P=read()
assert(cfg.sort_modifier==4 and cfg.show_buttons and cfg.external_containers)
for _,bad in ipairs({{order="size,priority,size"},{order="name"},{sort_modifier="capslock"},{enabled="1"}}) do
    assert(not pcall(read,bad))
end
assert(not pcall(read,nil,{abc="type:ammunition"}))
local custom=read({order="priority,count",auto_rotate="false",sort_modifier="ctrl+shift"},
    {my_case="section:bandage,type:ammo"})
assert(custom.sort_modifier==3 and not custom.auto_rotate)
local function item(id,sec,w,h)
    return {index=id,ids={id},sec=sec,w=w or 1,h=h or 1}
end
local a,b,c,d=item(1,"ammo"),item(2,"ammo"),item(3,"bandage"),item(4,"mag")
a.rounds,b.rounds=15,48
local board=L.plan({a,b,c,d},4,1,{})
local plan=assert(S.plan(board,false,custom,"case","my_case"))
assert(b.x==2 and c.x==3 and d.x==4 and a.x==1)
S.apply(plan)
assert(c.x==1 and b.x==2 and a.x==3 and d.x==4)
S.apply(assert(S.plan(board,false,cfg,"rig")))
assert(d.x==1 and b.x==2 and a.x==3 and c.x==4)
local old=board.cells
board.excess[1]=a
assert(not S.plan(board,false,cfg,"case") and board.cells==old)
board.excess[1]=nil
c.ids={1}
assert(not S.plan(board,false,cfg,"case") and board.cells==old)
-- An interlocked 3x3 with a single cell in the middle and four dominoes.
local pin=item(5,"pin")
pin.fixed=true
local cycle={item(1,"z",2,1),item(2,"b",2,1),item(3,"c",2,1),item(4,"a",2,1),pin}
local saved={}
for i,v in ipairs({{1,1},{3,1,true},{2,3},{1,2,true},{2,2}}) do
    local it=cycle[i]
    saved[i]={sec=it.sec,x=v[1],y=v[2],rotated=v[3] or false,w=it.w,h=it.h}
end
board=L.plan(cycle,3,3,saved)
S.apply(assert(S.plan(board,false,cfg,"backpack")))
assert(board.cells[2][2]==pin and board.cells[1][1].sec=="a" and board.used==9)
local smersh=P.rig("it_rig_smersh")
local locked=item(10,"long",2,1)
locked.fixed=true
local kids={locked,item(11,"other"),item(12,"mag"),item(13,"bandage"),item(14,"ammo"),item(15,"pack")}
local hints={[10]={x=1,y=1,w=2,h=1,sec="long",rotated=true,rig=true,manual=true}}
for i=11,14 do hints[i]={x=i-8,y=2,w=1,h=1,sec=kids[i-9].sec,rig=true} end
board=L.plan(kids,8,2,hints,smersh.rows,false,2,smersh)
assert(L.move(board,kids[4],2,1,false,"pocket"))
S.apply(assert(S.plan(board,true,cfg,"rig")))
assert(locked.rotated and locked.manual and locked.x==1 and locked.y==1 and board.rig.cells[1][2]==kids[3])
assert(kids[4].pocket and kids[4].x==2 and board.cells[1][1]==kids[6])
S.apply(assert(S.plan(board,"pocket",cfg,"pockets")))
assert(kids[4].pocket and kids[4].x==1)
-- Test reloading the same IDs in a different enumeration order.
math.randomseed(802)
for trial=1,500 do
    local g=trial%2==1 and smersh or P.parse("9x6")
    local entries={}
    for i=1,g.capacity do
        local it=item(i,"test"..math.random(5),math.random(3),math.random(2))
        it.fixed=math.random(4)==1
        entries[i]=it
    end
    local packed=L.plan(entries,g.cols,g.rows,{},0,false,0,nil,g)
    local keep={}
    for _,it in ipairs(entries) do if not it.excess then table.insert(keep,1,it) end end
    local initial=L.positions(packed)
    local t=L.plan(keep,g.cols,g.rows,initial,0,false,0,nil,g)
    local settings=trial%3==0 and custom or cfg
    local result=assert(S.plan(t,false,settings,"case"))
    assert(t.used==packed.used)
    S.apply(result)
    local n=0
    for _,it in ipairs(keep) do
        local before=initial[it.index]
        assert(L.inside(t,it,it.x,it.y,it.rotated))
        if it.fixed then assert(before.x==it.x and before.y==it.y) end
        if it.fixed or not settings.auto_rotate then assert(it.rotated==before.rotated) end
        local w,h=L.size(it,it.rotated)
        for y=it.y,it.y+h-1 do for x=it.x,it.x+w-1 do
            n=n+1
            assert(t.cells[y][x]==it)
        end end
    end
    assert(n==packed.used and #assert(S.plan(t,false,settings,"case")).moves==0)
end
print("PASS sort LTX, round order, lock rotation, pockets, 500 full or uneven grids, deterministic repeat")

-- Moving two stacks around a stationary item must preserve the hole. Check
-- rotation, collision, self-overlap and rejection of a stale/foreign member.
do
    local long,fixed,small=item(31,"long",2,1),item(32,"pin"),item(33,"small")
    local b=L.plan({long,fixed,small},5,3,{
        [31]={sec="long",w=2,h=1,x=1,y=1,rotated=true},
        [32]={sec="pin",w=1,h=1,x=3,y=1},
        [33]={sec="small",w=1,h=1,x=3,y=2}
    })
    local chosen={[long]=true,[small]=true}
    local before=b.cells
    assert(not S.translate(b,false,chosen,2,0) and b.cells==before and long.x==1)
    assert(not S.translate(b,false,chosen,3,0) and not S.translate(b,true,chosen,1,0))
    assert(not S.translate(b,false,{[long]=true,[item(33,"small")]=true},1,0))
    local p=assert(S.translate(b,false,chosen,1,0))
    assert(b.cells==before and small.x==3)
    S.apply(p)
    assert(long.x==2 and long.rotated and small.x==4 and fixed.x==3 and b.cells[1][3]==fixed)
    assert(b.cells[2][2]==long and b.used==4 and b.count==3)
    S.apply(assert(S.translate(b,false,chosen,0,1)))
    assert(long.y==2 and b.cells[3][2]==long and small.y==3 and not b.cells[1][2])
    print("PASS grouped translation with rotated and overlapping footprints, holes and atomic refusal")
end

-- Compare every occupied cell after a clockwise turn with its independent
-- coordinate transform, for every possible grip on a tall or wide item.
do
    local bar,kit=item(41,"bar",4,2),item(42,"kit",1,1)
    bar.x,bar.y,kit.x,kit.y=3,3,1,1
    local selection={[bar]=true,[kit]=true}
    for _,rotated in ipairs({true,false}) do
        bar.rotated=rotated
        local w,h=L.size(bar,rotated)
        for ax=3,2+w do for ay=3,2+h do
            for turn=0,4 do
                local targets=S.project(selection,ax,ay,10,9,turn)
                for it,m in pairs(targets) do
                    local width,height=L.size(it,it.rotated)
                    local tw,th=L.size(it,m.rotated)
                    for x=it.x,it.x+width-1 do for y=it.y,it.y+height-1 do
                        local u,v=x-ax,y-ay
                        for i=1,turn do u,v=-v,u end
                        assert(m.x<=10+u and 10+u<m.x+tw and m.y<=9+v and 9+v<m.y+th)
                    end end
                end
            end
        end end
    end
    local rig=P.expanded("it_rig_smersh",{left={sec="it_pouch_medical"},right={sec="it_pouch_large"}})
    local med,mag=item(43,"bandage"),item(44,"mag")
    mag.mag=true
    local b=L.plan({med,mag},5,3,{},rig.rows,false,2,rig)
    local left,right=rig.mounts.left.offset+1,rig.mounts.right.offset+1
    local chosen={[med]=true,[mag]=true}
    assert(not S.group(b,false,true,S.project(chosen,1,1,left,1,0)))
    assert(not S.group(b,false,true,S.project(chosen,1,1,right,1,0)))
    assert(not S.group(b,false,"pocket",S.project(chosen,1,1,1,1,0)))
    local plan=assert(S.group(b,false,true,S.project(chosen,1,1,right-1,1,0)))
    S.apply(plan)
    assert(b.count==0 and b.used==0 and b.rig.count==2 and b.rig.used==2)
    assert(L.in_mount(b.rig,med)=="left" and L.in_mount(b.rig,mag)=="right")
    print("PASS group pivot at every grip, mounted filters, mixed destinations, grid totals and pocket exclusions")
end
