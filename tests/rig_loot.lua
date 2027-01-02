-- Exercise the shipped parser, gate and weighted picks with fixed dice.
local function read(path)
    local f=assert(io.open(path,"rb"))
    local s=f:read("*a")
    f:close()
    return s
end
local ini=dofile("tests/ini.lua")
local function entries(file,section)
    local l=ini("inventory_tetris/"..file..".ltx")
    local out={}
    for i=0,l:line_count(section)-1 do
        local _,key,val=l:r_line(section,i)
        out[key]=val
    end
    return out
end
local rigs=entries("rigs","rigs")
local factions=entries("starting_rigs","factions")
local packs=entries("backpacks","backpacks")
local declared={}
for sec in read("gamedata/configs/mod_system_inventory_tetris_backpacks.ltx"):gmatch("%[(it_pack_%w+)%]:itm_backpack") do
    declared[sec]=true
end
local profiles=setmetatable({ini_file=ini},{__index=_G})
setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_profiles.script")),profiles)()
profiles.init()
local attachments=entries("pouches","pouches")
local hips=entries("containers","hip_slot")
local cases=entries("containers","containers")
for sec in pairs(hips) do cases[sec]=nil end
local items=read("gamedata/configs/mod_system_inventory_tetris_pouches.ltx")..read("gamedata/configs/mod_system_inventory_tetris_cases.ltx")
local function exists(_,sec) return rigs[sec] or declared[sec] or items:find("["..sec.."]",1,true) end
profiles.has_backpack=function(sec) return packs[sec] end
local env=setmetatable({ini_sys={section_exist=exists},
    inventory_tetris_profiles=profiles,
    inventory_tetris_packs={is_pack=function(sec) return declared[sec] end}},{__index=_G})
local src=read("gamedata/scripts/inventory_tetris_rig_loot.script")
local parse,choose,stream,load_state,combine=setfenv(assert(loadstring(src..
    "\nreturn settings,choose,stream,load,combine")),env)()
local function settings(extra) return parse(ini("inventory_tetris/rig_loot.ltx",extra),"rig") end
local function backpacks(extra) return parse(ini("inventory_tetris/backpack_loot.ltx",extra),"backpack") end
local function pouches(extra) return parse(ini("inventory_tetris/pouch_loot.ltx",extra),"pouch") end
local function hip_loot(extra) return parse(ini("inventory_tetris/hip_loot.ltx",extra),"hip") end
local function case_loot(extra) return parse(ini("inventory_tetris/case_loot.ltx",extra),"case") end
local cfg=settings()
local grades={"starter","regular","specialist"}
local known={}
local keep=read("gamedata/configs/items/settings/mod_death_generic_inventory_tetris.ltx")
assert(keep:match("!%[keep_items%]"))
for sec in keep:gmatch("\n(%w[%w_]+)%s*=%s*true") do
    assert((rigs[sec] or declared[sec] or attachments[sec] or hips[sec] or cases[sec]) and not known[sec],sec)
    known[sec]=true
end
for _,g in ipairs(grades) do
    local group=cfg[g]
    for _,sec in ipairs(group.models) do
        assert(known[sec]==true,sec)
        known[sec]=g
    end
    for comm in pairs(factions) do assert(group.pools[comm],comm) end
    assert(group.pools.stash)
end
for sec in pairs(rigs) do
    if sec:match("^it_rig_") then assert(type(known[sec])=="string",sec) end
end
local gate,grade,model,index
local function die(n)
    index=index+1
    assert(index<=3)
    if index==1 then assert(n==10000) return gate end
    if index==2 then assert(n==100) return grade end
    assert(model<=n)
    return model
end
local singles={}
local function pick(c,rank,f,a,b,d)
    gate,grade,model,index=a,b,d,0
    if not c.sources then
        singles[c]=singles[c] or combine(c)
        c=singles[c]
    end
    return choose(c,rank,f,die,"test")
end
local n=0
local chances={novice=2,trainee=3,experienced=4,professional=5,veteran=8,expert=10,master=15,
    legend=20,stash_common=25,stash_rare=100}
for rank,chance in pairs(chances) do
    local row=cfg.rates[rank]
    for comm in pairs(rank:match("^stash_") and {stash=true} or factions) do
        local counts={starter=0,regular=0,specialist=0}
        for a=1,10000 do
            local sec=pick(cfg,rank,comm,a,1,1)
            assert((sec~=nil)==(a<=chance) and index==(sec and 3 or 1))
        end
        for b=1,100 do
            local gradeName=known[pick(cfg,rank,comm,1,b,1)]
            counts[gradeName]=counts[gradeName]+1
        end
        for i,g in ipairs(grades) do
            assert(counts[g]==row[i+1])
            local pool=cfg[g].pools[comm]
            local start=1
            for j=1,i-1 do start=start+row[j+1] end
            if row[i+1]>0 then
                local actual={}
                for d=1,pool.total do
                    local sec=pick(cfg,rank,comm,1,start,d)
                    if g=="starter" and comm~="stash" then assert(sec==factions[comm]) end
                    actual[sec]=(actual[sec] or 0)+1
                end
                for j,sec in ipairs(cfg[g].models) do assert((actual[sec] or 0)==pool.weights[j]) end
            end
        end
        n=n+1
    end
end
assert(n==98)
assert(not pick(cfg,"novice","unknown",1,1,1))
assert(not pick(cfg,"unknown","army",1,1,1))
for _,row in ipairs({"10001,100,0,0","20,100,,0","20,101,-1,0","0,100,0,0","9999,30,30,30"}) do
    assert(not pick(settings({rates={novice=row}}),"novice","army",1,1,1))
end
for _,row in ipairs({"0,0,0,0","1,0,-1,1","1,0,0","1,0,!,1"}) do
    assert(not pick(settings({starter={army=row}}),"novice","army",1,1,1))
end
local custom=settings({starter={army="1,2,0,0"},rates={novice="10000,100,0,0"}})
assert(pick(custom,"novice","army",10000,100,3)=="it_rig_cutaway")
assert(not pick(settings({starter={models="it_rig_fake"}}),"novice","army",1,1,1))
print("PASS all 12 rig definitions and keep entries, 980000 gate values, grade and model weights, invalid LTX")
local bags=backpacks()
local rules=combine(cfg,bags)
local chance={novice=1,trainee=1,experienced=2,professional=3,veteran=4,expert=5,master=8,
    legend=10,stash_common=15,stash_rare=50}
local bag_grades={"field","basic","advanced","expert"}
for _,name in ipairs(bag_grades) do
    local group=bags[name]
    for _,sec in ipairs(group.models) do
        assert(known[sec]==true and declared[sec] and packs[sec],sec)
        known[sec]=name
    end
end
for sec in pairs(declared) do assert(type(known[sec])=="string",sec) end
local comparisons=0
for rank,limit in pairs(chance) do
    local rate=assert(bags.rates[rank])
    assert(rate[1]==limit)
    for comm in pairs(rank:match("^stash_") and {stash=true} or factions) do
        for gate=1,10000 do
            local result,check=pick(rules,rank,comm,gate,1,1)
            if gate<=chances[rank] then
                assert(result==pick(cfg,rank,comm,gate,1,1) and not check)
            elseif gate>10000-limit then
                assert(declared[result] and check and index==3)
            else assert(not result and index==1) end
            comparisons=comparisons+1
        end
        local start=1
        for j,name in ipairs(bag_grades) do
            local group=bags[name]
            local pool=assert(group.pools[comm])
            local counts={}
            for b=start,start+rate[j+1]-1 do
                for d=1,pool.total do
                    local sec=assert(pick(rules,rank,comm,10000,b,d))
                    assert(known[sec]==name)
                    counts[sec]=(counts[sec] or 0)+1
                end
            end
            for i,sec in ipairs(group.models) do assert((counts[sec] or 0)==pool.weights[i]*rate[j+1]) end
            start=start+rate[j+1]
        end
        assert(start==101)
    end
end
assert(comparisons==980000)
local function trial(extra)
    return pick(combine(cfg,backpacks(extra)),"novice","army_npc",10000,1,1)
end
assert(trial()=="it_pack_runner")
assert(not trial({settings={corpses="false"}}))
assert(not trial({rates={novice="9999,100,0,0,0"}}))
assert(trial({rates={novice="9998,100,0,0,0"}})=="it_pack_runner")
assert(not trial({rates={novice="1,10,20,30,39"}}))
assert(not trial({rates={novice="1,100,0,0"}}))
assert(not trial({field={army="0,0"}}))
assert(not trial({field={army="1,-1"}}))
assert(not trial({field={models="it_pack_runner,it_pack_runner"}}))
assert(not trial({field={models="itm_backpack,it_pack_runner"}}))
assert(not trial({field={models="it_pack_missing,it_pack_runner"}}))
local old=packs.it_pack_runner
packs.it_pack_runner=nil
assert(not trial())
packs.it_pack_runner=old
local bag_only=combine(settings({settings={corpses="false"}}),backpacks({rates={novice="10000,100,0,0,0"}}))
assert(pick(bag_only,"novice","army",1,1,1)=="it_pack_runner")
print("PASS",comparisons,"shared gates, seven backpack keep entries, tier and faction weights, overlaps, invalid pools")
local rig_pouches,hip_pouches=pouches(),hip_loot()
local containers=case_loot()
local all=combine(cfg,bags,rig_pouches,hip_pouches,containers)
local case_rates={novice=1,trainee=1,experienced=2,professional=3,veteran=4,
    expert=5,master=7,legend=9,stash_common=25,stash_rare=100}
local pouch_rates={novice=4,trainee=6,experienced=10,professional=14,veteran=20,
    expert=25,master=32,legend=40,stash_common=50,stash_rare=150}
local hip_rates={novice=3,trainee=4,experienced=6,professional=8,veteran=10,
    expert=15,master=20,legend=25,stash_common=30,stash_rare=100}
local recipes=read("gamedata/configs/items/settings/mod_craft_inventory_tetris.ltx")
local notes={improvised="basic_0",field="basic_1",advanced="advanced_1",specialist="expert_1"}
local reached={stash={},npc={}}
local function check_pools(category,rank,comm,ticket)
    local rate=category.rates[rank]
    local start=1
    for j,name in ipairs(category.grades) do
        local group=category[name]
        local pool=assert(group.pools[comm])
        local counts={}
        for b=start,start+rate[j+1]-1 do
            for d=1,pool.total do
                local sec,check=pick(all,rank,comm,ticket,b,d)
                assert(sec and check==(category==containers and "case" or "pouch") and index==3)
                counts[sec]=(counts[sec] or 0)+1
                reached[comm=="stash" and "stash" or "npc"][sec]=true
            end
        end
        for i,sec in ipairs(group.models) do
            assert((counts[sec] or 0)==pool.weights[i]*rate[j+1],sec)
        end
        start=start+rate[j+1]
    end
    assert(start==101)
end
for rank,limit in pairs(pouch_rates) do
    assert(rig_pouches.rates[rank][1]==limit and hip_pouches.rates[rank][1]==hip_rates[rank])
    local first,last=chances[rank]+1,10000-chance[rank]
    assert(containers.rates[rank][1]==case_rates[rank])
    for comm in pairs(rank:match("^stash_") and {stash=true} or factions) do
        for a=1,10000 do
            local sec=pick(all,rank,comm,a,1,1)
            if a<first or a>last then assert(sec and sec==pick(rules,rank,comm,a,1,1))
            elseif a<first+limit then assert(attachments[sec] and index==3)
            elseif a<first+limit+case_rates[rank] then assert(cases[sec] and index==3)
            elseif a>last-hip_rates[rank] then assert(hips[sec] and index==3)
            else assert(not sec and index==1) end
        end
        check_pools(rig_pouches,rank,comm,first)
        check_pools(hip_pouches,rank,comm,last)
        check_pools(containers,rank,comm,first+limit)
    end
end
local function coverage(category,list,expected)
    local n=0
    for _,grade in ipairs(category.grades) do
        for _,sec in ipairs(category[grade].models) do
            assert(known[sec]==true and list[sec] and reached.npc[sec] and reached.stash[sec],sec)
            assert(recipes:match("x_"..sec.."%s*=%s*%d+,%s*recipe_"..notes[grade]..","),sec)
            known[sec]=grade
            n=n+1
        end
    end
    for sec in pairs(list) do assert(type(known[sec])=="string",sec) end
    assert(n==expected)
end
coverage(rig_pouches,attachments,9)
coverage(hip_pouches,hips,4)
coverage(containers,cases,12)
local function novice(c,a) return pick(c,"novice","army_npc",a,1,1) end
assert(novice(all,3)=="it_pouch_small" and novice(all,9999)=="it_hip_light")
-- Each bad or oversized row must fail independently. Leave the old slots
-- and the other new family intact, even at the exact 10,000 boundary.
local full=pouches({rates={novice="9997,100,0,0"}})
assert(novice(combine(cfg,bags,full,hip_pouches),9999)=="it_pouch_small")
local too_big=pouches({rates={novice="9998,100,0,0"}})
local over=combine(cfg,bags,too_big,hip_pouches)
assert(not novice(over,3) and novice(over,9999)=="it_hip_light")
assert(novice(over,1)=="it_rig_issue" and novice(over,10000)=="it_pack_runner")
for _,bad in ipairs({"it_case_hip","it_rig_issue","it_pouch_small,it_pouch_small","it_pouch_missing"}) do
    assert(not novice(pouches({field={models=bad,army="1"}}),1))
end
assert(not novice(hip_loot({improvised={models="it_pouch_small"}}),10000))
assert(not novice(hip_loot({improvised={models="it_case_ammo"}}),10000))
assert(not novice(case_loot({improvised={models="it_case_hip",army="1"}}),1))
assert(not novice(case_loot({improvised={models="it_case_missing",army="1"}}),1))
assert(not novice(combine(cfg,bags,rig_pouches,hip_pouches,case_loot({rates={novice="9991,100,0,0,0"}})),7))
assert(novice(combine(cfg,bags,rig_pouches,hip_pouches,case_loot({rates={novice="9990,100,0,0,0"}})),7)=="it_case_ammo")
assert(not novice(pouches({settings={corpses="false"}}),1))
assert(not pick(hip_loot({settings={marked_stashes="false"}}),"stash_rare","stash",10000,1,1))
assert(not novice(hip_loot({rates={novice="10000,95,0,0"}}),10000))
assert(not novice(pouches({field={army="0,0,0,0"}}),1))
profiles.hip("it_hip_light").wearable=false
assert(not novice(all,9999))
profiles.hip("it_hip_light").wearable=true
local mountable=profiles.mountable
profiles.mountable=function()return false end
assert(not novice(all,3))
profiles.mountable=mountable
profiles.hip_config().enabled=false
profiles.expansion_config().enabled=false
assert(not next(hip_loot().rates) and not next(pouches().rates))
profiles.hip_config().enabled=true
profiles.expansion_config().enabled=true
print("PASS all 13 pouches and 12 cases from both sources, workshop tiers, 980000 shared gate values, weights, limits and opt-outs")
load_state({})
for _,key in ipairs({"stash/","npc/"}) do
    local counts={0,0,0}
    for i=1,100000 do
        local d=stream(key..i)
        local rank=key=="stash/" and "stash_rare" or "legend"
        local f=key=="stash/" and "stash" or "killer"
        local original=choose(singles[cfg],rank,f,stream(key..i),"original")
        local combined=choose(rules,rank,f,stream(key..i),"both")
        assert(original==combined or (not original and declared[combined]))
        local latest=choose(all,rank,f,stream(key..i),"all")
        assert(combined==latest or (not combined and (hips[latest] or attachments[latest] or cases[latest])))
        local a=d(10000)
        if a<=25 then counts[1]=counts[1]+1 end
        if a<=100 then counts[2]=counts[2]+1 end
        if a<=5 then counts[3]=counts[3]+1 end
    end
    assert(counts[1]>170 and counts[1]<330 and counts[2]>825 and counts[2]<1175 and counts[3]>15 and counts[3]<85)
end
print("PASS sequential identity sampling, 200000 independent source streams")
