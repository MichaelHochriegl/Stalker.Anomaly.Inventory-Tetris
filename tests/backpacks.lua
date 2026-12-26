-- Check actual placement against the shipped LTX, independently of
-- compartment indexing. Reference columns are capacity and first-fit
-- counts for empty bags with 5x2 cases, 6x2 rifles and 3x3 rigs.
local reference={
    itm_backpack={72,4,4,6}, it_pack_runner={60,4,4,4}, it_pack_forager={84,6,0,5},
    equ_small_pack={108,8,4,8}, it_pack_courier={96,6,6,6}, it_pack_trapper={120,2,2,10},
    equ_small_military_pack={144,8,8,12}, equ_military_pack={162,11,6,10}, it_pack_orderly={132,2,2,4},
    equ_tourist_pack={216,10,5,16}, it_pack_freighter={162,6,6,18}, it_pack_marksman={168,12,12,8},
}
local function module(name,env)
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_"..name..".script")),setmetatable(env,{__index=_G}))()
    return env
end
local read=dofile("tests/ini.lua")
local P=module("profiles",{ini_file=read,inventory_tetris_access={medical=function() return false end},
SYS_GetParam=function(t,sec,k,def) return def end})
P.init()
local L=module("layout",{})
local S=module("sort",{inventory_tetris_layout=L})
local samples={{5,2,"it_case_weapon_large"},{6,2,"rifle"},{3,3,"it_rig_assault_mk2"},
    {2,3,"it_rig_smersh"},{2,2,"it_case_medical"},{8,2,"long"},{1,1,"loose"}}
local kit={{2,3,"it_rig_smersh"},{3,2,"it_case_magazine"},{2,2,"it_case_medical"},
    {2,2,"it_case_ammo"},{1,2,"it_case_docs"}}
local function item(i,sample)
    return {index=i,sec=sample[3],ids={i},w=sample[1],h=sample[2],container=sample[3]:match("^it_")~=nil}
end
local function board(p,list,saved)
    return L.plan(list,p.cols,p.rows,saved or {},0,false,0,nil,p)
end
local checks,trials=0,0
local function bounds(spec,p)
    local rows={}
    for row in spec:gmatch("[^/]+") do rows[#rows+1]=row end
    local b=board(p,{})
    for _,shape in ipairs(samples) do
        local it=item(1,shape)
        for _,r in ipairs({true,false}) do
            local w,h=L.size(it,r)
            for y=0,p.rows+1 do for x=0,p.cols+1 do
                local ok=x>=1 and y>=1 and x+w<=p.cols+1 and y+h<=p.rows+1
                if ok then
                    local c=rows[y]:sub(x,x)
                    for j=y,y+h-1 do
                        if c=="." or rows[j]:sub(x,x+w-1)~=c:rep(w) then ok=false break end
                    end
                end
                assert(ok==L.fits(b,it,x,y,r,false))
                checks=checks+1
            end end
        end
    end
end
local function restore(p,b)
    local saved=L.snapshot(L.positions(b))
    local fresh={}
    for i,it in ipairs(b.items) do
        fresh[i]=item(i,{it.w,it.h,it.sec})
        fresh[i].fixed=it.fixed
    end
    local result=board(p,fresh,saved)
    assert(#result.excess==0 and result.used==b.used and result.count==b.count)
    for i,it in ipairs(result.items) do
        local old=assert(saved[i])
        assert(old.x==it.x and old.y==it.y and it.rotated==old.rotated)
        assert(L.fits(result,it,it.x,it.y,it.rotated))
    end
    return result
end
local function test(p,sample,loaded)
    local list={}
    if loaded then for i,s in ipairs(kit) do list[i]=item(i,s) end end
    local base=#list
    local n=math.floor(p.capacity/(sample[1]*sample[2]))+1
    for i=base+1,base+n do list[i]=item(i,sample) end
    local first=board(p,list)
    assert(#first.excess>0 and first.count>=base)
    local accepted={}
    for i=1,first.count do
        assert(not list[i].excess)
        accepted[i]=item(i,{list[i].w,list[i].h,list[i].sec})
    end
    local b=board(p,accepted)
    local num=b.count-base
    assert(b.used==(loaded and 22 or 0)+num*sample[1]*sample[2])
    if sample[3]=="loose" then assert(b.used==p.capacity) end
    if b.count>0 then
        local lock=b.items[1]
        lock.fixed=true
        local x,y,r=lock.x,lock.y,lock.rotated
        b=restore(p,b)
        local sorted=assert(S.plan(b,false,P.sort_config(),"backpack","test"))
        S.apply(sorted)
        lock=b.items[1]
        assert(lock.x==x and lock.y==y and lock.rotated==r)
        restore(p,b)
    end
    trials=trials+1
    return num
end
local ini=read([[inventory_tetris\backpacks.ltx]])
assert(ini:line_count("backpacks")==12)
for i=0,11 do
    local ok,sec,spec=ini:r_line("backpacks",i)
    local p,ref=P.backpack(sec),assert(reference[sec])
    reference[sec]=nil
    assert(ok and p.cols==18 and p.capacity==ref[1] and p.rows<=12 and p.map,sec)
    bounds(spec,p)
    for _,loaded in ipairs({false,true}) do
        for j,sample in ipairs(samples) do
            local num=test(p,sample,loaded)
            if not loaded and j<=3 then assert(num==ref[j+1],sec.." "..j) end
        end
    end
end
assert(not next(reference) and trials==168)
assert(P.backpack("third_party",nil,40).capacity==180)
assert(P.backpack("third_party").capacity==108)
assert(P.backpack("itm_backpack",7).capacity==126)
local cfg=P.crafting_config()
assert(cfg.allow_disassembly and cfg.allow_repair)
assert(cfg.prefer_low_condition and cfg.allow_workshop_stash and cfg.allow_nearby_stashes)
assert(cfg.allow_spare_substitution==false and cfg.prefer_partial_materials)
local function override(value,key)
    key=key or "allow_spare_substitution"
    local Q=module("profiles",{ini_file=function(file)
        if file:find("backpacks.ltx",1,true) then
            return read(file,{crafting={[key]=value}})
        end
        return read(file)
    end})
    Q.init()
    return Q.crafting_config()[key]
end
for _,id in ipairs({"nested_carried","nested_workbench","nested_nearby","nested_toolkits","prefer_stored"}) do
    assert(cfg[id] and not override("false",id) and not pcall(override,"yes",id),id)
end
assert(override("true") and not pcall(override,"maybe"))
assert(not override("false","prefer_partial_materials") and not pcall(override,"1","prefer_partial_materials"))
print("PASS",checks,"backpack fit checks,",trials,"packing, sorting, lock and position restore trials")
