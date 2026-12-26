-- Offline workshop. With a GAMMA path, exercise the installed condition
-- selectors, nearby ingredient search, result UI and actual release loops.
local function read(path)
    local f=assert(io.open(path,"rb"))
    local src=f:read("*a"):gsub("\r","")
    f:close()
    return src
end
local function source(profile)
    local mods={}
    for line in read(dofile("tests/modlist.lua")(arg[1],profile)):gmatch("[^\n]+") do
        if line:sub(1,1)=="+" then mods[#mods+1]=line:sub(2) end
    end
    return function(name)
        for _,mod in ipairs(mods) do
            local path=arg[1].."/mods/"..mod.."/gamedata/scripts/"..name..".script"
            local f=io.open(path,"rb")
            if f then f:close() return read(path) end
        end
        error("missing "..name)
    end
end
local function noop() end
local function run(profile,sec,output,matrix)
    local W,objects,records,locks,opened={},{},{},{},{}
    local deleted,created,missing,callbacks,busy,lost={},{},false,{},false,{}
    local cfg={nested_carried=true,nested_workbench=true,nested_nearby=false,nested_toolkits=true,prefer_stored=false,allow_workshop_stash=true,allow_nearby_stashes=true,prefer_low_condition=true,prefer_partial_materials=true}
    local function new(id,parent,section,condition)
        local o={id=function() return id end,section=function() return section end,
            section_name=function() return section end,condition=function() return condition or 1 end,
            parent_id=parent and parent:id(),parent=function() return parent end}
        objects[id]=o
        return o
    end
    local actor,bench,near,private=new(0,nil,"actor"),new(1,nil,"box"),new(2,nil,"box"),new(3,nil,"it_storage_box")
    local function iterate(self,fn,data)
        for _,o in pairs(objects) do if o:parent()==self then fn(data,o) end end
    end
    actor.iterate_inventory,actor.iterate_belt=iterate,noop
    bench.iterate_inventory_box,near.iterate_inventory_box=iterate,iterate
    local function get(id) return objects[id] end
    local function degrade(o) return o and o:section()==sec end
    local function sorted(t,less)
        local keys={}
        for id in pairs(t) do keys[#keys+1]=id end
        table.sort(keys,function(a,b) return less(t,a,b) end)
        local i=0
        return function() i=i+1 return keys[i],t[keys[i]] end
    end
    local env=setmetatable({
        db={actor=actor},ui_workshop={UIWorkshopCraft=W,SetTip=noop},SetTip=noop,
        utils_item={is_degradable=degrade},ui_item={get_sec_name=function(s) return s end},
        game_statistics={increment_statistic=noop},utils_xml={set_icon=noop},GetARGB=noop,
        IsItem=function() return false end,level={object_by_id=get},alife_object=get,get_object_by_id=get,
        SYS_GetParam=function(_,s,k,def)
            if k=="slot" and s==sec then return 12 end
            if k=="kind" then return s==sec and "i_backpack" or "i_part" end
            return def
        end,spairs=sorted,RegisterScriptCallback=function(name,f) callbacks[name]=f end,
        alife_release_id=function(id)
            assert(objects[id] and not deleted[id],"repeated release")
            deleted[id],objects[id]=true,nil
        end,alife_create_item=function(s) created[#created+1]=s end,
        IterateStashesInRange=function(fn,range,exclude)
            assert(range==10)
            if not missing then iterate(near,fn,near) end
            if exclude~=1 then iterate(bench,fn,bench) end
        end,
        inventory_tetris_access={notice=noop,consuming=noop,magazine_busy=noop},inventory_tetris_retrieval={pending=noop},
        inventory_tetris_profiles={crafting_config=function() return cfg end},
        inventory_tetris_inventory={equipped_ids=function()return {} end},
        inventory_tetris_distribution={pending=noop},inventory_tetris_pickups={received=noop},inventory_tetris_loot={requested=noop,hidden=noop},
        inventory_tetris_equipment={saved=noop,hip_saved=function()return {id=31} end},
        inventory_tetris_storage={has_storage=function()return next(records)~=nil end,record=function(id) return records[id] end,pinned=function(id) return locks[id] end,
            blocked=noop,releasing=noop,records=function()return pairs(records)end,quarantined=function()return pairs(lost)end},
        inventory_tetris_transfer={busy=function() return busy end},
        inventory_tetris_release={pending=noop,managed=function(id)return records[id]end},
        inventory_tetris_containers={locked=function(id)return opened[id]end,
            kind=function(s)if s==sec or s:match("^it_") then return "case" end end}
    },{__index=_G})
    env._G=env
    local function module(name,src)
        local m=setmetatable({},{__index=env})
        setfenv(assert(loadstring(src or read("gamedata/scripts/"..name..".script"),name)),m)()
        return m
    end
    env.inventory_tetris_packs=module("inventory_tetris_packs")
    local worn=new(10,actor,sec,.01)
    actor.item_in_slot=function(_,slot) assert(slot==13) return worn end
    env.inventory_tetris_packs.observe()
    if profile then
        local src=source(profile)
        local base=src("zz_ui_workshop_keep_crafting_window_open")
        local merge=base:match("local function merge_ammo_box%b().-\nend\n") or ""
        module("base","local AC_ID=0\n"..merge..assert(base:match("ui_workshop.UIWorkshopCraft.Craft = function%(self%).-\nend\n")))
        if profile=="CUSTOM" then module("arty",src("zzz_artefact_cont_crafting_fix")) end
        module("low",src("craft_use_low_cond")).on_game_start()
        module("near",src("zzzzzz_craft_use_low_cond_nearby_stashes")).on_game_start()
        local update=src("zzzzzz_ui_workshop_nearby_stashes")
        module("ui","local default_range=10\n"..assert(update:match("function ui_workshop.UIWorkshopCraft:UpdateItem%b().-\n\tend\n")))
    else
        W.UpdateItem=function(self,i,s,n,result)
            if result then
                self.craft_allow_r=self.craft_allow[1] and self.craft_allow[2]
                self.craft_item_r={s,n}
            else
                self.craft_item[i]={i==1 and 20 or 10}
                self.craft_allow[i]=true
            end
        end
        W.Craft=function(self)
            if not self.craft_allow_r then return end
            for _,row in ipairs(self.craft_item) do
                for _,id in ipairs(row) do
                    assert(not env.utils_item.is_degradable(objects[id]))
                    env.alife_release_id(id)
                end
            end
            env.alife_create_item(self.craft_item_r[1])
        end
    end
    local native=W.Craft
    local fail=false
    W.Craft=function(self,...)
        if fail then error("injected workshop fault") end
        return native(self,...)
    end
    if matrix=="nested" then
        W.Update,W.Reset=noop,noop
        env.ui_workshop.UIWorkshop={Close=noop,OnButton_craft=noop}
        env.UIWorkshopState={}
        env.ui_workshop.UIWorkshopState=env.UIWorkshopState
        local state=assert(source(profile)("ui_workshop"):match("function UIWorkshopState:Reset%b().-\nend\n"))
        module("state",'local clr_list={g="",r="",b2=""}\n'..state)
        env.inventory_tetris_persistence=module("inventory_tetris_persistence")
        env.inventory_tetris_storage=module("inventory_tetris_storage")
        env.inventory_tetris_transfer.using_locker=noop
    end
    env.inventory_tetris_sources=module("inventory_tetris_sources")
    local guard=module("inventory_tetris_crafting")
    guard.start()
    local callback=callbacks.actor_on_first_update
    callback()
    local first=W.Craft
    callback()
    assert(first==W.Craft)
    if matrix then
        return dofile("tests/progression.lua")({
            nested=matrix=="nested",profile=profile,src=source(profile),module=module,E=env,W=W,new=new,objects=objects,
            actor=actor,bench=bench,near=near,private=private,records=records,locks=locks,
            opened=opened,lost=lost,created=created,deleted=deleted,cfg=cfg,callbacks=callbacks,
            guard=guard,set_busy=function(v)busy=v end,missing=function(v)missing=v end})
    end
    local function control()
        return {SetText=function(self,text) self.value=text end,Enable=noop,SetTextColor=noop}
    end
    local function recipe(n)
        local ui=setmetatable({stashId=1,craft_item={},craft_allow={},craft_item_remain={},btn_craft=control(),
            itm_num={control(),control()},itm_name={control(),control()},itm_ico={},itm_ico_temp={},
            itm_num_r=control(),itm_name_r=control(),itm_name_t=control(),toolkits_state={true}},{__index=W})
        ui:UpdateItem(1,"thread",1,false)
        ui:UpdateItem(2,sec,n or 1,false)
        ui:UpdateItem(nil,output,1,true,1,"tools")
        return ui
    end
    new(20,actor,"thread")
    new(11,actor,sec,.1)
    new(12,bench,sec,.07)
    new(13,near,sec,.03)
    new(14,near,sec,.04)
    new(15,near,sec,.05)
    new(16,actor,sec,.06)
    new(17,private,sec,.01)
    records[11]={items={[51]={}},box=101}
    records[12]={items={[52]={}},box=102}
    records[13]={items={[53]={}},box=103}
    records[90]={stationary=true,pack=14,items={},box=3}
    for id,r in pairs(records) do r.id=id end
    locks[15],opened[16]=true,true
    new(31,actor,"it_case_hip")
    new(32,actor,"it_case_hip")
    assert(not guard.eligible(31,"it_case_hip",0) and guard.eligible(32,"it_case_hip",0))
    assert(not guard.eligible(17,sec,3))
    local ui=recipe()
    assert(not ui.craft_allow_r and ui.itm_num[2].value=="0/1")
    ui:Craft()
    assert(not next(deleted) and #created==0)
    new(21,actor,sec,.91)
    new(22,bench,sec,.84)
    new(23,near,sec,.73)
    local function chosen()
        local r=recipe()
        return r.craft_item[2][1]
    end
    assert(chosen()==23)
    ui=recipe()
    ui.craft_item={{20},{}}
    ui:Craft()
    ui=recipe()
    ui.craft_item_r={"other_recipe",1}
    ui:Craft()
    assert(not next(deleted) and #created==0)
    cfg.allow_nearby_stashes=false
    assert(chosen()==22)
    cfg.allow_workshop_stash=false
    assert(chosen()==21)
    cfg.allow_nearby_stashes=true
    cfg.prefer_low_condition=false
    assert(chosen()==21)
    cfg.prefer_low_condition,cfg.allow_workshop_stash=true,true
    -- Changing the available spares must not silently sacrifice another
    -- physical backpack or consume the remaining ingredients.
    ui=recipe()
    records[23]={id=23,box=112,items={[101]={sec="it_case_armor"}}}
    ui:Craft()
    assert(not next(deleted) and not ui.craft_allow_r,"substituted another pack after loading the selected spare")
    records[23]=nil
    ui=recipe()
    new(23,actor,sec,.73)
    ui:Craft()
    assert(not next(deleted) and not ui.craft_allow_r,"used a spare which changed owner")
    new(23,near,sec,.73)
    ui=recipe()
    locks[23]=true
    ui:Craft()
    assert(not next(deleted) and not ui.craft_allow_r,"substituted another pack after lock")
    locks[23]=nil
    ui=recipe()
    callbacks.server_entity_on_unregister({id=23})
    new(23,near,sec,.73)
    ui:Craft()
    assert(not next(deleted) and not ui.craft_allow_r,"consumed a replacement with a recycled ID")
    ui=recipe()
    callbacks.load_state({})
    ui:Craft()
    assert(not next(deleted) and not ui.craft_allow_r,"consumed a stale preview after reload")
    ui=recipe(3)
    assert(ui.craft_allow_r and ui.itm_num[2].value=="3/3")
    missing=true
    ui:Craft()
    assert(not next(deleted) and not ui.craft_allow_r)
    missing=false
    ui=recipe()
    busy=true
    ui:Craft()
    assert(not next(deleted) and not ui.craft_allow_r)
    busy=false
    ui=recipe()
    records[23]={id=23,box=111,items={[54]={}}}
    objects[22].parent_id=3
    lost[4]={id=21,items={}}
    ui:Craft()
    assert(not next(deleted) and #created==0)
    lost[4]=nil
    fail=true
    assert(not pcall(W.Craft,recipe()) and env.utils_item.is_degradable==degrade)
    fail=false
    objects[22].parent_id=1
    cfg.allow_spare_substitution=true
    ui=recipe()
    assert(ui.craft_item[2][1]==22)
    locks[22]=true
    ui:Craft()
    ui:Craft()
    assert(deleted[21] and deleted[20] and #created==1 and created[1]==output)
    new(20,actor,"thread")
    deleted[20]=nil
    locks[22]=nil
    recipe():Craft()
    assert(deleted[22] and deleted[20] and #created==2)
    for id=10,17 do assert(objects[id]) end
    assert(objects[23] and env.utils_item.is_degradable==degrade)
    print("PASS",profile or "standalone",sec,output,"workshop identity, changed owner, optional substitution, lock, release, stash and duplicate click")
end
if arg[1] then
    for _,profile in ipairs({"CUSTOM","G.A.M.M.A"}) do
        run(profile,"itm_backpack",nil,true)
        run(profile,"itm_backpack",nil,"nested")
    end
end
local chain={"itm_backpack","equ_small_pack","equ_small_military_pack","equ_military_pack","equ_tourist_pack"}
for i=1,#chain-1 do
    run(nil,chain[i],chain[i+1])
    if arg[1] then
        for _,profile in ipairs({"CUSTOM","G.A.M.M.A"}) do run(profile,chain[i],chain[i+1]) end
    end
end
