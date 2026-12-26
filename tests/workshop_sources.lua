-- Installed Craft From Stashes range checks, state tab and actual recipe UI.
return function(t,ui,click,w,item,container,sync,deliver,advance,pending)
    local E,objects=t.E,t.objects
    local store=E.inventory_tetris_storage
    E.inventory_tetris_profiles.crafting_config=t.real_crafting_config
    local function noop() end
    local settings={["craft_from_stashes/range"]=12}
    E.ui_mcm={get=function(path)return settings[path] end}
    local function setting(id,v) settings["inventory_tetris/crafting/"..id]=v end
    local raw=t.src("zzzzzz_ui_workshop_nearby_stashes")
    local native=t.src("ui_workshop")
    local names=t.module("kits",assert(native:match("workshop_toolkits = %b{}")))
    E.workshop_toolkits=names.workshop_toolkits
    E.ui_workshop.workshop_toolkits=E.workshop_toolkits
    E.clsid={inventory_box_s=4}
    t.near.clsid=function()return 4 end
    t.bench.clsid=t.near.clsid
    local data={player_created_stashes={[2]="stash"},workshop_stashes={[900]=1}}
    E.alife_storage_manager={get_state=function()return data end}
    E.treasure_manager={caches={[2]=true}}
    local distance=12
    E.distance_between_safe=function(_,o)return o==t.near and distance or 1 end
    t.module("stashes",assert(raw:match("function _G.GetStashesInRange.-function _G.IterateStashesInRange.-\nend\n")))
    E.dup_table=function(src)
        local result={}
        for k,v in pairs(src) do result[k]=v end
        return result
    end
    E.strformat=string.format
    E.game={translate_string=function(s)return s end}
    local gui={toolkits_state={},toolkits_workshop={},stashId=1,IsShown=function()return true end,dlg_craft=ui}
    local state=setmetatable({owner=gui,IsShown=gui.IsShown,toolkit_ico={},toolkit_txt={},info_text={SetText=noop}},
        {__index=E.UIWorkshopState})
    for i=1,6 do
        state.toolkit_ico[i]={InitTexture=function(self,v)self.icon=v end}
        state.toolkit_txt[i]={SetText=noop}
    end
    E.ui_workshop.GUI,gui.dlg_state,ui.owner=gui,state,gui
    ui.toolkits_state=gui.toolkits_state
    local pack,bag,near=w.boxes[store.record(202).box],w.boxes[store.record(200).box],w.boxes[store.record(204).box]
    objects[store.record(204).box]=near
    local r,parts=container(230,near,"it_case_parts")
    item(231,parts,"fastener")
    item(232,parts,"fastener")
    local kit=item(233,near,"itm_advancedkit",3)
    item(234,pack,"itm_drugkit")
    item(235,bag,"itm_ammokit")
    local original=E.IsItem
    E.IsItem=function(k,sec,obj)
        if k=="multiuse" and (sec or obj:section())=="itm_advancedkit" then return true end
        return original(k,sec,obj)
    end
    sync(r)
    for _,id in ipairs({200,202,204}) do sync(store.record(id)) end
    local function available(...)
        local expected={...}
        state:Reset()
        for i=1,6 do
            assert((state.toolkit_ico[i].icon:sub(-2)=="_h")==expected[i],"status slot "..i)
        end
        assert(not next(gui.toolkits_state) and not next(ui.toolkits_state))
    end
    available(true,true,false,true,true,false)
    setting("nested_carried",false)
    available(true,true,false,true,false,false)
    setting("nested_workbench",false)
    available(true,true,false,false,false,false)
    setting("nested_nearby",false)
    available(false,false,false,false,false,false)
    setting("nested_carried",nil)
    setting("nested_workbench",nil)
    setting("nested_nearby",nil)
    setting("nested_toolkits",false)
    available(false,false,false,false,false,false)
    setting("nested_toolkits",nil)
    local draw=state.toolkit_ico[1].InitTexture
    state.toolkit_ico[1].InitTexture=function() error("injected state widget failure") end
    assert(not pcall(state.Reset,state) and not next(gui.toolkits_state) and not near.pinned)
    state.toolkit_ico[1].InitTexture=draw
    local locker=store.record(204).box
    w.online=false
    objects[locker]=nil
    state:Reset()
    assert(near.pinned and state.toolkit_ico[1].icon:sub(-2)=="_d")
    objects[locker]=near
    advance()
    t.callbacks.actor_on_update()
    assert(not near.pinned and state.toolkit_ico[1].icon:sub(-2)=="_h")
    assert(not next(gui.toolkits_state))
    print("PASS",t.profile,"toolkit overview, general tiers, specialist isolation, MCM source switches, offline status and error cleanup")

    local recipe={sec="ordinary_tool",tool=1,rsp="recipe_basic_0",{"fastener",2}}
    ui.recipes[2][44]=recipe
    local function ready(tier,expected)
        recipe.tool=tier
        click(44)
        assert((ui.craft_allow_r==true)==expected and ui.btn_craft.enabled==expected,"recipe tier "..tier)
        assert(not next(gui.toolkits_state) and not next(ui.toolkits_state))
    end
    local function reject()
        ui:Craft()
        assert(not ui.craft_allow_r and not next(pending()) and #t.created==3 and kit.uses==3)
    end
    ready(1,true)
    assert(ui.itm_num[1].text=="2/2" and ui.it_recipe.kit.id==233)
    distance=13
    reject()
    ready(1,false)
    distance=12
    ready(3,false)
    ready(4,true)
    ready(5,true)
    ready(6,false)
    ready(2,true)
    setting("nested_toolkits",false)
    reject()
    ready(1,false)
    setting("nested_toolkits",nil)
    ready(1,true)
    setting("nested_nearby",false)
    reject()
    ready(1,false)
    setting("nested_nearby",nil)
    ready(1,true)
    local iterator=E.IterateStashesInRange
    E.IterateStashesInRange=nil
    reject()
    E.IterateStashesInRange=iterator
    ready(1,true)
    E.inventory_tetris_loot.hidden=function(owner,id)return owner==2 and id==204 end
    reject()
    E.inventory_tetris_loot.hidden=noop
    ready(1,true)
    local managed=E.inventory_tetris_release.managed
    E.inventory_tetris_release.managed=function(id)return id==2 end
    reject()
    E.inventory_tetris_release.managed=managed
    ready(1,true)
    store.toggle_lock({ids={230},sec="it_case_parts"})
    reject()
    store.toggle_lock({ids={230},sec="it_case_parts"})
    ready(1,true)
    kit.uses=2
    ui:Craft()
    assert(not next(pending()) and not ui.craft_allow_r)
    kit.uses=3
    ready(1,true)
    item(236,bag,"itm_expertkit")
    sync(store.record(200))
    store.toggle_lock({ids={233},sec="itm_advancedkit"})
    reject()
    ready(1,true)
    assert(ui.it_recipe.kit.id==236)
    store.toggle_lock({ids={233},sec="itm_advancedkit"})
    objects[locker]=nil
    ready(1,false)
    assert(ui.it_recipe.pending)
    objects[locker]=near
    advance()
    ui:Update()
    assert(ui.craft_allow_r and ui.it_recipe.kit.id==233)
    local before=objects[204]:weight()
    ui:Craft()
    ui:Craft()
    assert(pending()[231] and pending()[232] and not pending()[233] and #t.created==4)
    deliver()
    assert(objects[204]:weight()==before-2 and kit.uses==3 and objects[233]==kit and kit:parent()==near)
    assert(store.intact(store.record(204)) and not next(w.queue))
    print("PASS",t.profile,"installed range boundary, multiple stash registrations, nested toolkit binding, hidden loot, Quick Release, stale sources, exact spend and weight")

    -- Source order is independent of the smallest-stack preference.
    w.online=true
    item(240,t.actor,"sewing_thread",1)
    item(241,bag,"sewing_thread",1)
    item(242,near,"sewing_thread",2)
    item(243,pack,"sewing_thread",5)
    item(244,t.bench,"sewing_thread",3)
    item(245,t.near,"sewing_thread",2)
    for _,id in ipairs({200,202,204}) do sync(store.record(id)) end
    recipe[1]={"sewing_thread",14}
    ready(1,true)
    local function order(ids)
        assert(#ui.craft_item[1]==#ids)
        for i,id in ipairs(ids) do assert(ui.craft_item[1][i]==id,"order "..i) end
    end
    order({244,243,242,245,240,241})
    setting("prefer_partial_materials",false)
    ready(1,true)
    order({243,244,242,245,240,241})
    setting("prefer_stored",false)
    ready(1,true)
    order({240,241,242,243,244,245})
    setting("prefer_partial_materials",nil)
    ready(1,true)
    order({240,241,242,245,244,243})
    setting("prefer_stored",nil)
    gui.toolkits_state[1]=true
    -- Loose ingredients still count when nested sources are disabled.
    setting("nested_carried",false)
    setting("nested_workbench",false)
    setting("nested_nearby",false)
    recipe[1][2]=6
    click(44)
    assert(ui.craft_allow_r and not ui.it_recipe.kit and ui.itm_num[1].text=="6/6")
    order({244,245,240})
    for _,id in ipairs({"nested_carried","nested_workbench","nested_nearby"}) do setting(id,nil) end
    recipe[1][2]=4
    click(44)
    assert(ui.craft_allow_r and not ui.it_recipe.kit)
    ui:Craft()
    assert(pending()[244] and objects[243].uses==4 and objects[242].uses==2 and objects[240].uses==1)
    deliver()
    gui.toolkits_state[1]=nil
    -- A recipe may list the same section as its toolkit. Never spend the
    -- physical object meeting the requirement, even when it has uses left.
    recipe[1]={"itm_advancedkit",1}
    ready(2,true)
    assert(ui.it_recipe.kit.id==236 and ui.craft_item_remain[1].id==233)
    store.toggle_lock({ids={236},sec="itm_expertkit"})
    ready(2,false)
    assert(ui.itm_num[1].text=="0/1" and ui.it_recipe.kit.id==233)
    item(246,bag,"itm_advancedkit",2)
    sync(store.record(200))
    ready(2,true)
    assert(ui.it_recipe.kit.id==233 and ui.craft_item_remain[1].id==246)
    ui:Craft()
    assert(kit.uses==3 and objects[246].uses==1 and #t.created==6)
    print("PASS",t.profile,"four source priorities, all six MCM options, loose fallback, partial spend and toolkit identity exclusion")
end
