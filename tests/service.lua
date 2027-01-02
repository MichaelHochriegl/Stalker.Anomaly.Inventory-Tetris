-- Run the installed disassembly, notification, nearby-repair and spending
-- functions. Objects, callback timing, menus and DLTX merging are simulated.
return function(t,clear,add)
    local E,src,module=t.E,t.src,t.module
    local function noop() end
    local function no() return false end
    local function read(file)
        local f=assert(io.open("gamedata/configs/"..file,"rb"))
        local data=f:read("*a")
        f:close()
        return data
    end
    local family,parts,tools={},{},{}
    for _,suffix in ipairs({"","_cases","_pouches","_backpacks"}) do
        for sec,kind in read("mod_system_inventory_tetris"..suffix..".ltx"):gmatch("%[(it_[%w_]+)%]:[^\n]+\nrepair_type = (%w+_%w+)") do
            family[sec]=kind
        end
    end
    for sec,row in read("items/settings/mod_parts_inventory_tetris.ltx"):gmatch("\n(it_[%w_]+) = ([^\n]+)") do
        assert(family[sec] and not parts[sec],sec)
        parts[sec]=row
    end
    for tool,kind in read("mod_system_zzzz_inventory_tetris_repair.ltx"):gmatch("!%[([%w_]+)%]\n>repair_only = (%w+_%w+)") do
        tools[kind]=tool
    end
    local function func(file,name)
        return assert(src(file):match("function "..name.."%b().-\nend\n"),name)
    end
    local callbacks={}
    local orig_register=E.RegisterScriptCallback
    E.RegisterScriptCallback=function(k,v)callbacks[k]=v end
    E.inventory_tetris_crafting=t.guard
    E.item_repair={UIRepair={}}
    E.itms_manager.ini_parts={r_string_ex=function(_,k,sec)if k=="nor_parts_list" then return parts[sec] end end}
    E.ini_sys.r_string_ex=function(_,sec,k)if k=="repair_type" then return family[sec] end end
    E.ini_sys.r_float_ex=noop
    E.game={translate_string=function(sec)return sec end}
    E.GetItemList=function()return {swiss_knife=.01} end
    E.actor_effects={is_animations_on=no,play_item_fx=noop}
    E.actor_menu={set_item_news=noop}
    E.repair_notifications={get_disassemble_string=noop}
    E.game_achievements.has_achievement=no
    E.IsWeapon,E.IsHeadgear,E.IsOutfit=no,no,no
    E.zzz_dit={options={}}
    E.ui_options={get=no}
    E.printf=noop
    E.item_parts=module("parts","local ini_parts=itms_manager.ini_parts\nlocal string_find=string.find\n"..
        func("item_parts","menu_disassembly")..func("item_parts","is_suitable_dtool"))
    E.item_parts.create_disassemble_list=noop
    module("notification",assert(src("item_parts_repair_notifications"):match("^(.-)function timer_disassembly_weapon")))
    module("disassemble",src("zzz_dit_repair_notifications"))
    module("repair",assert(src("zz_item_repair_keep_crafting_window_open"):match("item_repair.UIRepair.OnRepair = function%b().-\nend\n")))
    module("near",src("zzzzzz_item_repair_nearby_stashes")).on_game_start()
    E.empty_table=function(tab)for k in pairs(tab) do tab[k]=nil end end
    E.utils_xml.get_color=function()return "" end
    E.GetFontSmall=noop
    E.GetStashesInRange=noop
    E.clamp=function(x,a,b)return math.max(a,math.min(b,x))end
    E.inventory_tetris_wrist={worn=no}
    E.inventory_tetris_equipment.equipped=no
    local oldget=E.get_object_by_id
    E.get_object_by_id=function(id)if id==t.actor:id() then return t.actor end return oldget(id) end
    local old_is=E.IsItem
    E.IsItem=function(k,sec,obj)
        if k=="multiuse" and sec and (sec:match("^sewing_kit_") or sec:match("^glue_")) then return true end
        return old_is(k,sec,obj)
    end
    local service=module("inventory_tetris_service")
    service.start()
    callbacks.actor_on_first_update()
    callbacks.actor_on_first_update()
    E.RegisterScriptCallback=orig_register
    local charges,releases,wear,timer
    local old_discharge=E.utils_item.discharge
    E.utils_item.discharge=function(o)
        if family[o:section()] then
            assert(o:id()==100)
            releases=releases+1
        else
            charges=charges+1
            o.uses=o.uses-1
        end
    end
    E.utils_item.degrade=function(tool,v) assert(tool:id()==104 and v==.01) wear=wear+1 return .9 end
    E.CreateTimeEvent=function(_,_,_,fn,...)
        local args={...}
        assert(not timer)
        timer=function()fn(unpack(args))end
    end
    local function cell()
        return {cell={},Reinit=function(self,items,info)self.list=items;self.info=info end,
            GetCell_Selected=function(self)return self.selected end}
    end
    local W=E.item_repair.UIRepair
    local count=0
    for sec,kind in pairs(family) do
        clear()
        t.callbacks.load_state()
        timer,charges,releases,wear=nil,0,0,0
        local kit=add(103,t.actor,assert(tools[kind]),3)
        local tool=add(104,t.actor,"swiss_knife")
        local target=add(100,t.actor,sec)
        local other=add(101,t.actor,sec,1,.8)
        local part=add(102,t.actor,"prt_i_scrap",1,.77)
        add(105,t.near,sec,1,.8)
        local con=.92
        function target:condition()return con end
        function target:set_condition(v)con=v end
        t.records[101]={id=101,box=901,items={[106]={sec="cargo"}}}
        local first,second=cell(),cell()
        local ui=setmetatable({CC={first,second},obj=kit,section=kit:section(),isMultiUse=true,
            multiUseItemsObj={},cap_menu={SetText=noop},parts_match=true,parts_multi=1,part_bonus=.04,
            parts_sections={prt_i_scrap=true},repair_only={[kind]=true},min_condition=.7,max_condition=.99,
            con_val={92,0,0,98}},{__index=W})
        local methods=E.item_parts
        local function denied(o)
            assert(not methods.menu_disassembly(o))
            methods.func_disassembly(o,tool)
            methods.disassembly_item(o,tool)
            assert(wear==0 and releases==0 and not timer)
        end
        assert(methods.menu_disassembly(target),sec)
        denied(other)
        denied(t.objects[105])
        ui:InitInventory(1)
        assert(#first.list==1 and first.list[1]==target,sec)
        first.selected=target
        ui:InitInventory(2)
        assert(#second.list==1 and second.list[1]==part and second.info[1]==4)
        second.selected=other
        ui:OnRepair()
        second.selected=part
        t.callbacks.server_entity_on_unregister({id=102})
        ui:OnRepair()
        ui:InitInventory(2)
        t.locks[102]=true
        ui:OnRepair()
        t.locks[102]=nil
        kit.uses=2
        ui:OnRepair()
        kit.uses=3
        t.callbacks.server_entity_on_unregister({id=103})
        ui:OnRepair()
        assert(con==.92 and charges==0 and kit.uses==3 and part.uses==1)
        ui:InitInventory(1)
        second.selected=nil
        t.cfg.allow_disassembly,t.cfg.allow_repair=false,false
        denied(target)
        ui:OnRepair()
        t.cfg.allow_disassembly,t.cfg.allow_repair=true,true
        t.records[100]={id=100,box=902,items={[107]={sec="loaded case"}}}
        denied(target)
        ui:OnRepair()
        t.records[100]=nil
        t.locks[100]=true
        denied(target)
        ui:OnRepair()
        t.locks[100]=nil
        t.locks[103]=true
        ui:OnRepair()
        t.locks[103]=nil
        t.set_busy(true)
        denied(target)
        ui:OnRepair()
        t.set_busy(false)
        t.callbacks.server_entity_on_unregister({id=100})
        ui:OnRepair()
        assert(con==.92 and charges==0 and kit.uses==3 and part.uses==1)
        ui:InitInventory(1)
        ui:OnRepair()
        ui:OnRepair()
        assert(con==.98 and charges==1 and kit.uses==2 and part.uses==1 and t.records[101].items[106])
        methods.func_disassembly(target,tool)
        methods.func_disassembly(target,tool)
        assert(wear==1 and releases==1 and timer)
        assert(not t.guard.eligible(100,sec,t.actor:id()),"workshop could reuse discharged gear")
        timer()
        assert(table.concat(t.created,",")==parts[sec]:gsub(" ",""))
        t.callbacks.server_entity_on_unregister({id=100})
        assert(t.guard.eligible(100,sec,t.actor:id()),"fresh ID retained a disassembly veto")
        count=count+1
    end
    assert(count==44)
    clear()
    -- One list can contain hundreds of otherwise identical shells. Count
    -- complete storage traversals instead of relying on host CPU timings.
    local sec="it_case_ammo"
    local kit=add(103,t.actor,tools[family[sec]],3)
    local first,second=cell(),cell()
    local ui=setmetatable({CC={first,second},obj=kit,section=kit:section(),isMultiUse=true,
        multiUseItemsObj={},cap_menu={SetText=noop},repair_only={[family[sec]]=true},
        min_condition=.7,max_condition=.99,con_val={92,0,0,98}},{__index=W})
    for i=1,512 do
        local id=i+1000
        add(id,t.actor,sec,1,.92)
        if i%4==0 then
            t.records[id]={id=id,box=id+2000,items={[id+4000]={sec="cargo"}}}
        elseif i%4==1 then t.locks[id]=true
        elseif i%4==2 then t.lost[id]={id=id,box=id+2000,items={}} end
    end
    local store=E.inventory_tetris_storage
    local records,quarantined=store.records,store.quarantined
    local walks,lost=0,0
    store.records=function()walks=walks+1 return records() end
    store.quarantined=function()lost=lost+1 return quarantined() end
    local reinit=first.Reinit
    first.Reinit=nil
    setmetatable(first,{__index={Reinit=reinit}})
    ui:InitInventory(1)
    assert(walks==1 and lost==1 and #first.list==128 and rawget(first,"Reinit")==nil)
    for _,obj in ipairs(first.list) do assert(obj:id()%4==3) end
    first.selected=first.list[1]
    local id=first.selected:id()
    t.records[id]={id=id,box=id+2000,items={},arrivals={[id+4000]={}}}
    assert(ui:OnRepair()==false and walks==2 and lost==2 and kit.uses==3)
    store.records,store.quarantined=records,quarantined
    first.Reinit=function()error("injected repair UI failure") end
    local bad=first.Reinit
    local ok,err=pcall(ui.InitInventory,ui,1)
    assert(not ok and tostring(err):find("injected repair UI failure") and first.Reinit==bad)
    assert(not next(ui.it_repair_targets))
    print("PASS",t.profile,"512 candidates, 128 eligible, one storage scan, fresh arrival check and UI restoration")
    clear()
    -- Other mods still own ordinary items and their native repair bonuses.
    -- A valid support item for storage must be charged exactly once too.
    for _,section in ipairs({"it_case_ammo","ordinary_gear"}) do
        clear()
        charges=0
        local target=add(100,t.actor,section,1,.92)
        local support=add(102,t.actor,"prt_i_scrap",2,.77)
        local con=.92
        function target:condition()return con end
        function target:set_condition(v)con=v end
        ui.obj=add(103,t.actor,kit:section(),3)
        ui.CC={cell(),cell()}
        ui.parts_sections,ui.part_bonus,ui.parts_multi={prt_i_scrap=true},.04,1
        ui.repair_only[section]=true
        ui:InitInventory(1)
        assert(#ui.CC[1].list==1 and ui.CC[1].list[1]==target)
        ui.CC[1].selected=target
        ui:InitInventory(2)
        assert(#ui.CC[2].list==1 and ui.CC[2].list[1]==support and ui.CC[2].info[1]==4)
        ui.CC[2].selected=support
        ui:OnRepair()
        assert(con==.98 and charges==2 and ui.obj.uses==2 and support.uses==1,section)
    end
    clear()
    print("PASS",t.profile,"ordinary and storage repair support parts and pooled tool charges")
    E.IsItem=old_is
    E.utils_item.discharge=old_discharge
    print("PASS",t.profile,count,"native repair and salvage paths, nested, locked, remote, busy, duplicate and stale vetoes")
end
