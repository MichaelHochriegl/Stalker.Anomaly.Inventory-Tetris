-- Shipped hooks plus selected methods from each local MO2 profile, offline.
-- Reads selected local script methods and supplies stand-ins for X-Ray.
local root=assert(arg[1],"expected GAMMA path").."/"
local function read(path)
    local f=assert(io.open(path,"rb"))
    local s=f:read("*a"):gsub("\r","")
    f:close()
    return s
end
local function split(line)
    local out={}
    for v in line:gmatch("[^,%s]+") do out[#out+1]=tonumber(v) or v end
    return out
end
local function noop() end
local function no() return false end
local function yes() return true end
local function run(profile)
    local mods={}
    for mod in read(dofile("tests/modlist.lua")(root,profile)):gmatch("[^\n]+") do
        if mod:sub(1,1)=="+" then mods[#mods+1]=mod:sub(2) end
    end
    local function source(script)
        local src
        for _,mod in ipairs(mods) do
            local path=root.."mods/"..mod.."/gamedata/scripts/"..script..".script"
            local f=io.open(path,"r")
            if f then f:close() src=read(path) break end
        end
        return src
    end
    local function install(env,script,methods)
        local src=assert(source(script),script)
        setmetatable(env,{__index=_G})
        for _,name in ipairs(methods) do
            local start=assert(src:find("function "..name.."(",1,true),name)
            local _,last=src:find("\nend%s*\n",start)
            setfenv(assert(loadstring(src:sub(start,assert(last)),script.."."..name)),env)()
        end
    end
    local saved,created={}, {}
    local npc={id=function() return 7 end,name=function() return "npc" end,
        spawn_ini=noop,alive=no,rank="veteran",comm="dolg"}
    local function grant(sec) created[#created+1]=sec return {id=12} end
    local e={se_load_var=function(_,_,k) return saved[k] end,
        se_save_var=function(_,_,k,v) saved[k]=v end,
        db={storage={},actor={}},character_community=function(o) return o.comm end,
        ranks={get_obj_rank_name=function(o) return o.rank end},
        enble_trade_items=true,items_by_npc={},item_by_community={},flags={},
        decide_items_to_keep=noop,try_spawn_grenades=noop,try_spawn_ammo=noop,try_spawn_ubgl_ammo=noop,
        try_spawn_powders=noop,try_spawn_bullets=noop,try_spawn_casings=noop,
        try_spawn_sin_artefacts=noop,spawn_cosmetics=noop,printdbg=noop,
        alife_create_item=grant}
    install(e,"death_manager",{"create_release_item","create_item_list"})
    -- Keep native generation, tier selection, serialization and consumption.
    -- Stub the random box picker and use a fixed one-bandage base reward.
    local rare,spot=false,nil
    local server={name=function() return "world_box" end}
    local sim={level_name=function() return "map" end,object=function() return server end}
    local vertex={level_id=function() return 1 end}
    local t={caches={[7]=false},caches_count=1,is_empty=no,db=e.db,
        get_random_stash=function() return 7,"test" end,
        alife_object=function() return server end,alife=function() return sim end,
        game_graph=function() return {vertex=function() return vertex end} end,
        stash_common={min_weight=0,max_weight=0},
        stash_rare={min_weight=0,max_weight=0,start_chance=100,task_num=10,reward_bonus={"tool"}},
        load_var=function(_,k) if k=="toolkit_reward_count" then return rare and 10 or 0 end end,
        save_var=noop,map_tiers={},tools_map_tiers={map={1}},shuffle_table=noop,
        random_key_table=function() return 1 end,
        math={random=function(a,b) return b and a or (a==100 and 60 or 1) end},
        game_achievements={has_achievement=no},news_manager={send_treasure=noop},
        level={map_has_object_spot=function(_,s) return s==spot and 1 or 0 end,
            map_add_object_spot_ser=function(_,s) spot=s end,
            map_remove_object_spot=function(_,s) if spot==s then spot=nil end end},
        game_statistics={increment_statistic=noop},item_radio={clear_stash=noop},
        str_explode=split,ini_sys={section_exist=function(_,sec) return sec~="missing_section" end,
            r_string_ex=noop},alife_create_item=grant}
    install(t,"treasure_manager",{"create_random_stash","set_random_stash",
        "try_spawn_treasure","save_state","load_state","actor_on_item_take_from_box"})
    local ini=dofile("tests/ini.lua")
    local profiles=setmetatable({ini_file=ini},{__index=_G})
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_profiles.script")),profiles)()
    profiles.init()
    local keep={}
    local ltx=read("gamedata/configs/items/settings/mod_death_generic_inventory_tetris.ltx")
    for sec in ltx:gmatch("\n(it_%w[%w_]*)%s*=%s*true") do keep[sec]=true end
    local pack_sections={}
    local maps=ini("inventory_tetris/backpacks.ltx")
    for i=0,maps:line_count("backpacks")-1 do
        local _,sec=maps:r_line("backpacks",i)
        pack_sections[sec]=true
    end
    local function is_pack(sec) return pack_sections[sec] or sec=="foreign_slot_12" end
    local tasks,companion,story,release,children,personal,shell={},false,false,false,{},{},"inventory_box"
    local function clear()
        saved,created={},{}
        e.db.storage={} npc.spawn_ini=noop npc.alive=no npc.comm="dolg"
        npc.rank="veteran" npc.items={}
        tasks,companion,story,release,children,personal,shell={},false,false,false,{},{},"inventory_box"
        t.caches={[7]=false}
        spot,rare=nil,false
    end
    clear()
    function server:clsid() return 5 end
    function server:section_name() return shell end
    function npc:has_info(name) return companion==name end
    function npc:character_name() return "Vasya" end
    function npc:iterate_inventory(fn)
        for _,sec in ipairs(self.items) do fn(self,{section=function() return sec end}) end
    end
    local off={settings={corpses="false",marked_stashes="false"}}
    local function setup(overrides,pack_overrides,pouch_overrides,hip_overrides,case_overrides)
        local callbacks={}
        local env=setmetatable({ini_file=function(file)
                if file:find("backpack_loot",1,true) then return ini(file,pack_overrides or off) end
                if file:find("pouch_loot",1,true) then return ini(file,pouch_overrides or off) end
                if file:find("hip_loot",1,true) then return ini(file,hip_overrides or off) end
                if file:find("case_loot",1,true) then return ini(file,case_overrides or off) end
                return ini(file,overrides)
            end,
            inventory_tetris_profiles=profiles,
            inventory_tetris_packs={is_pack=is_pack},ini_sys=t.ini_sys,death_manager=e,treasure_manager=t,
            inventory_tetris_release={managed=function() return release end},
            alife_storage_manager={get_state=function() return {player_created_stashes=personal} end},
            inventory_tetris_storage={server_children=function() return children end},
            alife_object=function(id)
                if id==7 then return server end
                if id==85 then return {section_name=function() return "foreign_slot_12" end} end
                if id==86 then return {section_name=function() return "it_case_hip" end} end
                if id==87 then return {section_name=function() return "it_pouch_small" end} end
                if id==88 then return {section_name=function() return "it_case_docs" end} end
                return {section_name=function() return "it_rig_issue" end}
            end,
            se_load_var=e.se_load_var,se_save_var=e.se_save_var,
            get_object_story_id=function() return story end,
            task_manager={get_task_manager=function() return {task_info=tasks} end},
            get_object_squad=noop,IsInvbox=yes,IsStalker=yes,level=t.level,
            itms_manager={ini_death={line_exist=function(_,_,sec) return keep[sec] end,
                r_string_ex=function(_,_,sec) return tostring(keep[sec]) end}},
            haru_skills=e,alife_create_item=grant,time_global=function() return 400 end,
            RegisterScriptCallback=function(k,v) assert(not callbacks[k]) callbacks[k]=v end,
            printf=function(fmt,...) if fmt:find("skipped",1,true) then error(fmt:format(...)) end end
        },{__index=_G})
        env._G=env
        env.math=setmetatable({random=function() error("consumed host RNG") end},{__index=math})
        setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_rig_loot.script")),env)()
        env.start()
        env.start()
        return env,callbacks
    end
    t.level.object_by_id=noop
    local old_create,old_assign,old_list=t.create_random_stash,t.set_random_stash,e.create_item_list
    local function reset()
        t.create_random_stash,t.set_random_stash,e.create_item_list=old_create,old_assign,old_list
        clear()
    end
    local _,disabled=setup({settings={corpses="false",marked_stashes="false"}})
    assert(not next(disabled) and t.create_random_stash==old_create and e.create_item_list==old_list)
    local overrides={settings={logging="true"},rates={veteran="10000,0,0,100",novice="10000,100,0,0",
        stash_common="10000,0,100,0",stash_rare="10000,0,0,100"},
        regular={stash="1,0,0,0"},specialist={dolg="0,1,0,0",stash="1,0,0,0"}}
    local env,cb=setup(overrides)
    cb.load_state({})
    local function reload()
        local save={}
        t.save_state(save)
        cb.save_state(save)
        t.caches={}
        t.load_state(save)
        cb.load_state(save)
        return save.inventory_tetris_rig_loot.assignments
    end
    e.create_item_list(npc,"dolg","veteran",false,true)
    e.create_item_list(npc,"dolg","veteran",true)
    assert(not next(saved) and #created==0)
    for _,traded in ipairs({false,true}) do
        clear()
        e.items_by_npc[7]=traded
        e.create_release_item(npc)
        reload()
        e.create_release_item(npc)
        e.create_item_list(npc,"dolg","veteran",true)
        assert(saved.it_rig_loot_rolled and #created==1 and created[1]=="it_rig_smersh")
    end
    for reason,change in pairs({
        spawn_ini=function() npc.spawn_ini=function() return {section_exist=yes} end end,
        logic=function() e.db.storage[7]={ini={line_exist=yes},section_logic="logic"} end,
        alive=function() npc.alive=yes end,
        unknown=function() npc.comm="foreigner" end,
        zombies=function() npc.comm="zombied" end,
        rank=function() npc.rank="strange_rank" end,
        story=function() story="quest_npc" end,
        quest=function() tasks[1]={current_target=7} end,
        companion=function() companion="actor_companion" end,
        former=function() companion="npcx_is_companion" cb.npc_on_death_callback(npc) companion=false end,
        pending_rig=function() children[84]=true end,
        existing=function() npc.items={"it_rig_scout"} end,
        keep_removed=function() keep.it_rig_smersh=nil end
    }) do
        clear()
        change()
        e.create_release_item(npc)
        assert(#created==0,reason)
        keep.it_rig_smersh=true
    end
    for comm,model in pairs({army_npc="issue",greh_npc="cutaway",csky="marsh",stalker="hunter"}) do
        clear()
        npc.rank="novice" npc.comm=comm
        e.create_release_item(npc)
        assert(created[1]=="it_rig_"..model)
    end
    clear()
    env.alife_create_item=function() return nil end
    e.create_release_item(npc)
    env.alife_create_item=grant
    e.create_item_list(npc,"dolg","veteran",true)
    assert(#created==0)
    -- Skill enabled at maximum and every random check forced to hit.
    e.skills_stats={scavenging={scavenging_skill=100}}
    e.ui_inventory={} e.always_keep_item={} e.math_random=function() return 1 end
    e.IsWeapon=no e.IsOutfit=no e.IsHeadgear=no e.print_dbg=noop
    install(e,"haru_skills",{"scavanger_effect"})
    for sec in pairs(keep) do npc.items[#npc.items+1]=sec end
    npc.items[#npc.items+1]="bandage"
    e.scavanger_effect(npc)
    assert(#created==45)
    e.always_keep_item=keep
    created={}
    e.scavanger_effect(npc)
    assert(#created==1 and created[1]=="bandage")
    print("PASS",profile,"body loot, earlier trade, exclusions, stale retries, scavenging and aliases")
    clear()
    for i=1,2 do
        rare=i==2
        t.create_random_stash(false,"test",{"bandage"})
        local expected=rare and "bandage,itm_ammokit,it_rig_field_mk2" or "bandage,it_rig_drum"
        assert(t.caches[7]==expected,tostring(t.caches[7]))
        assert(reload()==i)
        created={}
        t.try_spawn_treasure(npc)
        assert(reload()==i)
        t.try_spawn_treasure(npc)
        assert(table.concat(created,",")==expected and t.caches[7]==true)
        t.actor_on_item_take_from_box(npc)
        t.try_spawn_treasure(npc)
        assert(t.caches[7]==false and table.concat(created,",")==expected)
    end
    for _,kind in ipairs({"special","hidden","direct","empty","has_rig","quest","personal",
        "assigned","release","inv_backpack","it_storage_box","task","unknown_marker"}) do
        clear()
        release=kind=="release"
        personal[7]=kind=="personal"
        if kind=="task" then tasks[1]={current_target=7} end
        if kind=="inv_backpack" or kind=="it_storage_box" then shell=kind end
        if kind=="unknown_marker" then spot="treasure_searched" end
        local bonus={"bandage"}
        if kind=="empty" then bonus={} end
        if kind=="has_rig" then bonus[2]="it_rig_issue" end
        if kind=="quest" then bonus[2]="drx_sl_quest_item_1" end
        if kind=="assigned" then t.caches[7]="bandage" end
        local mark=t.level.map_has_object_spot
        if kind=="unknown_marker" then t.level.map_has_object_spot=function() return 1 end end
        if kind=="direct" then assert(t.set_random_stash(false,"quest",bonus,7)==7)
        else t.create_random_stash(kind=="special" and "treasure_unique" or kind=="hidden","test",bonus) end
        assert(reload()==2 and not tostring(t.caches[7]):find("it_rig_drum"),kind)
        t.level.map_has_object_spot=mark
    end
    clear()
    children[84]=true
    t.create_random_stash(false,"test",{"bandage"})
    assert(t.caches[7]=="bandage")
    clear()
    local get=t.get_random_stash
    t.get_random_stash=function() error("base generator failure") end
    assert(not pcall(t.create_random_stash))
    t.get_random_stash=get
    assert(t.set_random_stash(nil,"direct",{"bandage"},7)==7 and t.caches[7]=="bandage")
    reset()
    -- Before and after a save, decisions depend only on the persisted seed and source.
    local _,normal=setup({rates={veteran="5000,0,50,50",stash_common="5000,50,50,0"}})
    local function sample()
        local a={}
        for i=1,120 do
            clear()
            npc.name=function() return "npc_"..i end
            e.create_release_item(npc)
            t.create_random_stash(nil,nil,{"bandage"})
            a[i]=(created[1] or "none").."@"..t.caches[7]
        end
        return table.concat(a,";")
    end
    local pre={}
    normal.save_state(pre)
    local first=sample()
    normal.load_state(pre)
    assert(sample()==first and first:find("none@") and first:find("it_rig_"))
    normal.load_state({})
    local legacy=sample()
    normal.load_state({})
    assert(legacy==sample())
    local original_name=server.name
    server.name=function() return "another_world_box" end
    normal.load_state({})
    assert(legacy~=sample(),"legacy stash rolls must include the assigned box")
    server.name=original_name
    normal.load_state({})
    assert(legacy==sample(),"the same assignment must replay on the previous save")
    reset()
    setup({rates={veteran="0,0,0,100",stash_common="0,0,100,0"}})
    e.create_release_item(npc)
    t.create_random_stash(false,nil,{"bandage"})
    assert(#created==0 and saved.it_rig_loot_rolled and t.caches[7]=="bandage")
    print("PASS",profile,"assigned cache save/load and reuse, toolkit retention, Quick Release exclusions, deterministic replays")
    -- Require the actual new loader to win at every gate. The original
    -- faction and stash weights still apply within the forced tier.
    reset()
    local force={settings={logging="true"},rates={veteran="10000,0,0,100,0",
        stash_common="10000,0,0,100,0",stash_rare="10000,0,0,0,100"},expert={stash="1,0"}}
    env,cb=setup(off,force)
    cb.load_state({inventory_tetris_rig_loot={seed=12345,assignments=17}})
    for _,traded in ipairs({true,false}) do
        clear()
        e.items_by_npc[7]=traded
        e.create_item_list(npc,"dolg","veteran",false,true)
        assert(not next(saved) and #created==0)
        e.create_release_item(npc)
        reload()
        e.create_item_list(npc,"dolg","veteran",true)
        e.create_release_item(npc)
        assert(saved.it_rig_loot_rolled and #created==1 and created[1]=="it_pack_orderly")
    end
    for reason,change in pairs({
        earlier_version=function() saved.it_rig_loot_rolled=true end,
        stock=function() npc.items={"itm_backpack"} end,
        custom=function() npc.items={"it_pack_runner"} end,
        addon=function() npc.items={"foreign_slot_12"} end,
        unreadable=function() npc.items={"missing_section"} end,
        equipped_rig=function() npc.items={"it_rig_issue"} end,
        pending=function() children[85]=true end,
        unavailable=function() children=false end,
        companion=function() companion="actor_companion" end,
        task=function() tasks[1]={current_target=7} end,
        keep_removed=function() keep.it_pack_orderly=nil end
    }) do
        clear()
        change()
        e.create_release_item(npc)
        assert(#created==0,reason)
        keep.it_pack_orderly=true
        children={} npc.items={} companion=false tasks={}
        reload()
        e.create_item_list(npc,"dolg","veteran",true)
        assert(#created==0,reason)
    end
    clear()
    npc.items={"itm_actor_backpack","kit_hunt"}
    e.create_release_item(npc)
    assert(#created==1 and created[1]=="it_pack_orderly")
    clear()
    for i=1,2 do
        rare=i==2
        t.create_random_stash(false,"test",{"bandage"})
        local want=rare and "bandage,itm_ammokit,it_pack_freighter" or "bandage,it_pack_orderly"
        assert(t.caches[7]==want,tostring(t.caches[7]))
        assert(reload()==17+i)
        t.try_spawn_treasure(npc)
        assert(reload()==17+i)
        t.try_spawn_treasure(npc)
        assert(table.concat(created,",")==want)
        t.actor_on_item_take_from_box(npc)
        assert(t.caches[7]==false)
        created={}
    end
    for _,kind in ipairs({"personal","managed","private","release","existing","pending","quest","direct","hidden","open","unreadable"}) do
        clear()
        personal[7]=kind=="personal"
        release=kind=="managed"
        if kind=="private" then shell="it_storage_box" end
        if kind=="release" then shell="inv_backpack" end
        if kind=="pending" then children[85]=true end
        if kind=="open" then t.level.object_by_id=function() return {iterate_inventory_box=npc.iterate_inventory,items={"it_pack_forager"}} end end
        if kind=="quest" then tasks[1]={current_target=7} end
        local bonus={"bandage"}
        if kind=="existing" then bonus[2]="equ_military_pack" end
        if kind=="unreadable" then bonus[2]="missing_section" end
        if kind=="direct" then t.set_random_stash(false,"quest",bonus,7)
        else t.create_random_stash(kind=="hidden","test",bonus) end
        assert(not tostring(t.caches[7]):find("it_pack_"),kind)
        t.level.object_by_id=noop
    end
    reset()
    setup({settings={corpses="false"},rates={stash_common="10000,0,100,0"},regular={stash="1,0,0,0"}},
        {settings={skip_existing_backpack="false",marked_stashes="false"},rates=force.rates})
    npc.items={"itm_backpack"}
    e.create_release_item(npc)
    t.create_random_stash(nil,nil,{"bandage","itm_backpack"})
    assert(#created==1 and created[1]=="it_pack_orderly" and t.caches[7]=="bandage,itm_backpack,it_rig_drum")
    reset()
    local high={rates={veteran="5000,0,0,100,0",stash_common="5000,0,0,100,0"}}
    local _,mixed=setup({rates={veteran="5000,0,50,50",stash_common="5000,50,50,0"}},high)
    mixed.load_state(pre)
    local both=sample()
    mixed.load_state(pre)
    assert(sample()==both and both:find("it_pack_") and both:find("it_rig_"))
    assert(both:gsub("it_pack_orderly@","none@"):gsub(",it_pack_orderly","")==first)
    print("PASS",profile,"stock, custom and pending backpack vetoes, single grants, independent switches, toolkit, release and replay")
    local function forced(family,tier,model)
        local grades=family=="pouch" and {"field","advanced","specialist"} or {"improvised","field","advanced"}
        if family=="case" then grades[4]="specialist" end
        local rate="10000"
        for i in ipairs(grades) do rate=rate..(i==tier and ",100" or ",0") end
        local data={settings={logging="true"},rates={veteran=rate,stash_common=rate,stash_rare=rate},
            [grades[tier]]={models=model,stash="1",dolg="1"}}
        return function() return setup(off,off,family=="pouch" and data or off,family=="hip" and data or off,
            family=="case" and data or off) end
    end
    local supply={
        pouch={{"it_pouch_small","it_pouch_medium","it_pouch_medical","it_pouch_utility","it_pouch_ration"},
            {"it_pouch_large","it_pouch_tall","it_pouch_salvage"},{"it_pouch_advanced"}},
        hip={{"it_hip_light"},{"it_case_hip"},{"it_hip_cartridge","it_hip_trail"}},
        case={{"it_case_ammo","it_case_food_small"},{"it_case_food","it_case_docs"},
            {"it_case_ammo_large","it_case_magazine","it_case_medical","it_case_pistol","it_case_parts","it_case_weapon"},
            {"it_case_weapon_large","it_case_armor"}}
    }
    for family,groups in pairs(supply) do
        for tier,models in ipairs(groups) do
            for _,model in ipairs(models) do
                reset()
                env,cb=forced(family,tier,model)()
                cb.load_state({inventory_tetris_rig_loot={seed=12345,assignments=17}})
                for _,traded in ipairs({true,false}) do
                    clear()
                    e.items_by_npc[7]=traded
                    e.create_release_item(npc)
                    assert(saved.it_rig_loot_rolled and reload()==17)
                    e.create_item_list(npc,"dolg","veteran",true)
                    assert(#created==1 and created[1]==model,model)
                end
                for i=1,2 do
                    clear()
                    rare=i==2
                    t.create_random_stash(nil,"bonus",{"bandage"})
                    local want=(rare and "bandage,itm_ammokit," or "bandage,")..model
                    assert(t.caches[7]==want and reload()==17+i,model)
                    t.try_spawn_treasure(npc)
                    assert(reload()==17+i)
                    t.try_spawn_treasure(npc)
                    assert(table.concat(created,",")==want)
                end
                clear()
                keep[model]=nil
                e.create_release_item(npc)
                assert(#created==0 and saved.it_rig_loot_rolled)
                keep[model]=true
                local veto=family=="case" and {"it_case_docs","it_case_ammo"} or {"it_case_hip","it_pouch_small"}
                for _,sec in ipairs({"it_rig_issue","it_pack_runner",veto[1],veto[2],"missing_section"}) do
                    clear()
                    npc.items={sec}
                    t.create_random_stash(nil,"bonus",{"bandage",sec})
                    e.create_release_item(npc)
                    assert(#created==0 and t.caches[7]=="bandage,"..sec)
                    npc.items={}
                    reload()
                    e.create_item_list(npc,"dolg","veteran",true)
                    assert(#created==0)
                end
                for _,reason in ipairs({"prior","task","pending_hip","pending_rig_pouch","release","locker","personal"}) do
                    clear()
                    if reason=="prior" then saved.it_rig_loot_rolled=true; t.caches[7]="bandage" end
                    if reason=="task" then tasks[1]={current_target=7} end
                    if reason=="pending_hip" then children[family=="case" and 88 or 86]=true end
                    if reason=="pending_rig_pouch" then children[family=="case" and 88 or 87]=true end
                    if reason=="release" then release=true end
                    if reason=="locker" then shell="it_storage_box" end
                    if reason=="personal" then personal[7]=true end
                    if not (release or personal[7] or shell=="it_storage_box") then e.create_release_item(npc) end
                    assert(#created==0,reason)
                    t.create_random_stash(nil,"bonus",{"bandage"})
                    assert(t.caches[7]=="bandage",reason)
                end
            end
        end
    end
    print("PASS",profile,"13 pouch and 12 case models, body, both stash grades, scavenging, reload and existing gear vetoes")
    -- Load the real assignment wrappers, including RNG Attachments on either
    -- side of the hooks. Supply deterministic rewards and no actual game UI.
    local spawn,release_item=t.try_spawn_treasure,e.create_release_item
    for _,early in ipairs({true,false}) do
      for _,award in ipairs({"it_rig_drum","it_pack_orderly","it_pouch_medical","it_case_hip","it_case_armor"}) do
        reset()
        t.try_spawn_treasure,e.create_release_item=spawn,release_item
        local function extension(name,extra)
            local src=source(name)
            if not src then return end
            extra._G=extra
            extra.treasure_manager=t
            extra.death_manager=e
            extra.RegisterScriptCallback=noop
            extra.printf=noop
            setmetatable(extra,{__index=t})
            setfenv(assert(loadstring(src,name)),extra)()
            return extra
        end
        local notices=0
        e.db.actor={is_talking=no,position=noop,object=noop,give_game_news=function() notices=notices+1 end}
        extension("descriptive_stash_coordinates",{game={translate_string=function(s) return s end},
            xr_sound={set_sound_play=noop},dynamic_news_helper={GetPointDescription=function() return "test" end}})
        local wd=extension("wd_stash",{math={random=function() return 0 end}})
        if wd then wd.DROPS={{section="wd_test",common=1,rare=1}} end
        local rng=extension("rng_attachments_core",{rng_attachments_pools={
            get_random_item=function(_,kind) if kind=="attach" then return "addon_test" end end}})
        if early and rng then rng.on_game_start() end
        if award=="it_pack_orderly" then setup(off,force)
        elseif award=="it_pouch_medical" then forced("pouch",1,award)()
        elseif award=="it_case_hip" then forced("hip",2,award)()
        elseif award=="it_case_armor" then forced("case",4,award)()
        else setup(overrides) end
        if not early and rng then rng.on_game_start() end
        t.create_random_stash(nil,"bonus",{"bandage"})
        t.try_spawn_treasure(npc)
        t.try_spawn_treasure(npc)
        local expected="bandage"..(rng and ",addon_test" or "")..","..award..(wd and ",wd_test" or "")
        assert(notices==1 and table.concat(created,",")==expected,table.concat(created,","))
      end
    end
    print("PASS",profile,"installed stash hooks retained original rewards and marker notification")
end
run("CUSTOM")
run("G.A.M.M.A")
