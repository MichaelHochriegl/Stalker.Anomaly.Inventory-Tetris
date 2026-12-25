-- Test the shipped LTX files without the proposed roster overlay.
local ini_file=dofile("tests/ini.lua")
local function module(name, env)
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_"..name..".script")),setmetatable(env,{__index=_G}))()
    return env
end
local P = module("profiles",{ini_file=ini_file,
    inventory_tetris_access={medical=function() return false end},
    SYS_GetParam=function(_,_,k) if k=="is_mag" then return true end end})
P.init()
local L = module("layout",{})
local g, w, h
local function object(id)
    return {id=function() return id end,section=function() return "test_mag" end}
end
local A = module("access",{
    inventory_tetris_profiles=P,inventory_tetris_layout=L,level={object_by_id=object},
    inventory_tetris_inventory={loose=function() return true end,footprint=function() return w,h end},
    inventory_tetris_equipment={
        current=function() return g.rows,nil,nil,g end,
        saved=function() return {mounts=g.mounts or {}} end,
        mounted_object=function() return true end
    }
})
-- Exact mixed-magazine study. Each feasible count triple retains one
-- placement. Only the single-pocket search needs to consider cell order.
local shapes={{1,2},{1,3},{2,2}}
local function key(s,l,d) return s.."/"..l.."/"..d end
local function triples(a,b,c,items) return {a,b,c,items=items} end
local function local_fits(part)
    local W,H=part.w,part.h
    local seen,marked,items,counts={},{},{},{0,0,0}
    local function step(i)
        local k=key(unpack(counts))
        if not seen[k] then seen[k]=triples(counts[1],counts[2],counts[3],{unpack(items)}) end
        while marked[i] do i=i+1 end
        if i>=W*H-1 then return end
        local x,y=i%W,math.floor(i/W)
        for kind,shape in ipairs(shapes) do
            for turn=0,(shape[1]==shape[2] and 0 or 1) do
                local w,h=shape[1+turn],shape[2-turn]
                local ok=x+w<=W and y+h<=H
                local cells={}
                if ok then
                    for j=0,h-1 do for u=0,w-1 do
                        local n=i+j*W+u
                        if marked[n] then ok=false end
                        cells[#cells+1]=n
                    end end
                end
                if ok then
                    for _,n in ipairs(cells) do marked[n]=true end
                    counts[kind]=counts[kind]+1
                    items[#items+1]={kind=kind,x=part.x+x,y=part.y+y,w=shape[1],h=shape[2],
                        rotated=turn==1,sec="test_mag",manual=true,rig=true}
                    step(i+1)
                    items[#items]=nil
                    counts[kind]=counts[kind]-1
                    for _,n in ipairs(cells) do marked[n]=nil end
                end
            end
        end
        step(i+1)
    end
    step(0)
    return seen
end

local function fits(g)
    local all={["0/0/0"]=triples(0,0,0,{})}
    for _,part in ipairs(g.parts) do
        if not part.policy or part.policy.accepts("test_mag") then
            local pocket,joined=local_fits(part),{}
            for _,a in pairs(all) do for _,b in pairs(pocket) do
                local s,l,d=a[1]+b[1],a[2]+b[2],a[3]+b[3]
                local k=key(s,l,d)
                if not joined[k] then
                    local combined={unpack(a.items)}
                    for _,it in ipairs(b.items) do combined[#combined+1]=it end
                    joined[k]=triples(s,l,d,combined)
                end
            end end
            all=joined
        end
    end
    return all
end

-- Base and maximum capacity, bare single-size fits, allowed sides.
local all="small medium large tall advanced medical utility"
local specs={
    cutaway={6,6,2,0,1},
    marsh={6,6,2,2,0},
    issue={6,6,3,0,0},
    hunter={7,7,2,0,0},
    drum={8,8,4,0,2},
    patrol={12,12,5,0,1},
    type56={13,13,3,3,0},
    scout={14,21,6,2,1,left="small tall",right="medical utility"},
    field_mk2={18,22,6,4,1,left="medical utility"},
    gunner={20,26,6,6,0,left="tall advanced"},
    smersh={19,31,8,0,2,left=all,right=all},
    assault_mk2={24,32,10,0,0,left="small medium",right="small medium medical"},
}
local function offers(sec,side,target)
    local matches=P.compatible_mounts(sec) or {}
    for _,list in ipairs({matches.both or {},matches[side] or {}}) do
        for _,id in ipairs(list) do if id==target then return true end end
    end
    return false
end
local function choices(sec,spec,side)
    local list={false}
    for name in all:gmatch("%w+") do
        local id="it_pouch_"..name
        local expected=(" "..(spec[side] or "").." "):find(" "..name.." ",1,true)~=nil
        assert(P.mount_allowed(sec,side,id)==expected,sec.." "..side.." "..name)
        assert(offers(sec,side,id)==expected and offers(id,side,sec)==expected)
        if expected then list[#list+1]={sec=id} end
    end
    return list
end

local tested,checks=0,0
local function validate(combinations)
    for _,combo in pairs(combinations) do
        local items,saved={},L.snapshot(combo.items)
        for i,it in ipairs(combo.items) do
            items[i]={sec=it.sec,w=it.w,h=it.h,index=i,ids={i},mag=true}
        end
        local b=L.plan(items,18,4,L.snapshot(saved),g.rows,false,0,g)
        assert(#b.excess==0 and b.rig.used==combo[1]*2+combo[2]*3+combo[3]*4)
        for i,it in ipairs(items) do
            local pos=saved[i]
            assert(it.rig and it.x==pos.x and it.y==pos.y and it.rotated==pos.rotated)
        end
        for kind,shape in ipairs(shapes) do
            w,h=unpack(shape)
            local plus={unpack(combo)}
            plus[kind]=plus[kind]+1
            local layout=combinations[key(unpack(plus))]
            -- Choose a packing that leaves the return slot free if one
            -- exists. A reload cannot rearrange the other magazines.
            local load,removed={},false
            for _,it in ipairs((layout or combo).items) do
                if layout and not removed and it.kind==kind then removed=true
                else load[#load+1]=it end
            end
            assert(#load==#items)
            local positions=L.snapshot(load)
            A.bind(positions,g.cols,g.rows)
            local reserved=A.mag_reservations()
            -- Replacement disappeared before the engine delivered the eject.
            positions[#load]=nil
            local pos,why=A.mag_position(object(1000),nil,true,reserved)
            if layout then assert(removed and pos and L.inside(g,pos,pos.x,pos.y,pos.rotated))
            else assert(not pos and why=="full") end
            checks=checks+1
        end
    end
    tested=tested+1
end

for name,spec in pairs(specs) do
    local sec="it_rig_"..name
    local limit=0
    assert(P.rig(sec).capacity==spec[1],sec)
    local left,right=choices(sec,spec,"left"),choices(sec,spec,"right")
    for _,l in ipairs(left) do for _,r in ipairs(right) do
        g=P.expanded(sec,{left=l,right=r})
        limit=math.max(limit,g.capacity)
        local combinations=fits(g)
        if not l and not r then
            for i=1,3 do
                local n={0,0,0}
                n[i]=spec[2+i]
                assert(combinations[key(unpack(n))],sec)
                n[i]=n[i]+1
                assert(not combinations[key(unpack(n))],sec)
            end
        end
        if name=="field_mk2" then
            assert(combinations["4/2/0"] and not combinations["5/2/0"])
            assert(combinations["1/4/0"] and not combinations["0/0/2"])
            assert(L.inside(g,{w=3,h=3,sec="test_mag"},2,1,false))
        elseif name=="assault_mk2" then
            assert(not combinations["0/1/0"] and not combinations["0/0/1"])
        end
        validate(combinations)
    end end
    assert(limit==spec[2],sec)
end
assert(tested==98 and checks==11310)
print("PASS 12 rigs, 168 two-way compatibility checks, "..tested.." loadouts, "..checks.." mixed magazine returns")
