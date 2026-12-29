-- Two occupied cells down the middle of a 3x2 pack. A 2x2 item only
-- fits after moving both, but a turned 2x1 can use either outside column.
return function(t)
    local E,w,gui=t.E,t.world,t.gui
    local gear=E.inventory_tetris_equipment
    local current,get=gear.current,E.SYS_GetParam
    local pack=E.inventory_tetris_profiles.parse("AAA/AAA")
    gear.current=function() return 0,2,2,nil,pack end
    E.SYS_GetParam=function(a,sec,k,d)
        if sec=="hide" or sec=="tail" then
            if k=="inv_grid_width" then return 2 end
            if k=="inv_grid_height" then return sec=="hide" and 2 or 1 end
        end
        return get(a,sec,k,d)
    end
    local axis=E.utils_xml.get_item_axis
    E.utils_xml.get_item_axis=function(sec,...)
        if sec=="hide" or sec=="tail" then return {w=2,h=sec=="hide" and 2 or 1} end
        return axis(sec,...)
    end
    local path="inventory_tetris/loot/auto_sort_loot"
    local function mode(on)
        t.trade.config[path]=on
        t.fire("on_option_change")
    end
    local function spawn(id,sec,owner)
        w:spawn_loot(t.obj(id,sec,.1),owner)
    end
    spawn(816,"hide",t.stash)
    spawn(817,"tail",t.body)
    spawn(818,"hide",t.body)
    local saved={}
    t.fire("save_state",saved)
    saved.inventory_tetris={version=4,cols=3,items={}}
    for i=1,2 do
        saved.inventory_tetris.items[813+i]={sec="part",w=1,h=1,x=2,y=i,manual=true}
    end
    t.fire("load_state",saved)
    t.fire("actor_on_first_update")
    local function check()
        assert(t.lookup(814).x==2 and t.lookup(815).x==2 and not t.a.inventory_tetris_state.review)
    end
    local function click(id,ctrl)
        gui.holding_ctrl=ctrl
        gui:On_CC_Mouse1_DB("npc_bag",assert(gui.CC.npc_bag.indx_id[id]))
        gui.holding_ctrl=false
    end
    mode(false)
    t.loot(t.stash)
    mode(true)
    click(816)
    check()
    assert(#w.queue==0 and t.stash.children[816] and not t.notifications[816])
    t.loot(t.stash)
    click(816)
    assert(#w.queue==1 and w:deliver()==t.objs[816])
    t.refresh()
    assert(t.lookup(816) and not t.a.inventory_tetris_state.review and t.lookup(814).x~=2)
    t.hide()
    t.actor:transfer_item(t.objs[816],t.stash)
    w:flush()
    t.fire("load_state",saved)
    t.fire("actor_on_first_update")
    mode(false)
    t.loot(t.body)
    click(818)
    local hover=E.utils_ui.UICellContainer.On_Hover
    local fast=setmetatable({key_state=function() return 1 end},{__index=E})
    t.execute(t.upstream("G.A.M.M.A. Fast Transfer fix","scripts/ish_fast_transfer.script"),fast,"GAMMA Fast Transfer")
    fast.on_game_start()
    fast.Move_Items_Fast("npc_bag",gui.CC.npc_bag.indx_id[818])
    E.utils_ui.UICellContainer.On_Hover=hover
    assert(#w.queue==0 and t.body.children[818])
    click(817)
    assert(#w.queue==1 and w:deliver()==t.objs[817])
    t.refresh()
    assert(t.lookup(817).rotated)
    check()
    t.loot(t.stash)
    click(804,true)
    assert(#w.queue==0 and gui.CC.npc_bag.indx_id[804]==gui.CC.npc_bag.indx_id[805])
    gui:LMode_TakeAll()
    assert(#w.queue==2,#w.queue)
    w:deliver(2)
    w:flush()
    t.refresh()
    check()
    assert(t.stash.children[816] and t.a.inventory_tetris_state.board.used==6)
    t.hide()
    E.ui_hud_dotmarks.take_all_from_box(t.stash:id())
    assert(not next(w.queue) and t.stash.children[816])
    print("PASS fixed loot layout, MCM reopen, default repack, turned body item, atomic Ctrl and delayed Take All")

    local skin=t.upstream("G_FLAT's and Grok's Hunting Kit Rework","scripts/ui_mutant_loot.script")
    local wear,awards=0,{}
    local api=setmetatable({UIMutantLoot={},ui_options={get=function() return true end},
        item_knife={degradate=function() wear=wear+1 end},
        alife_create_item=function(sec,owner) assert(owner==t.actor) awards[#awards+1]=sec end,
        actor_effects={play_item_fx=function() end,is_animations_on=function() return true end},
        game_achievements={has_achievement=function() return false end},
        xr_sound={set_sound_play=function() end},game_statistics={increment_statistic=function() end},
        save_var=function(o,k,v) assert(o==t.body and k=="loot") o.remainder=v end},{__index=E})
    t.execute(t.method(skin,"UIMutantLoot:Loot"),api,"GAMMA mutant harvest")
    local old,dots=E.ui_mutant_loot,E.ui_hud_dotmarks
    local animation=E.liz_fdda_redone_item_pickup
    E.liz_fdda_redone_item_pickup={get_pickup_items=function(ids)
        ids[#ids+1]=818
        ids[#ids+1]=819
        ids[#ids+1]=820
    end}
    E.ui_mutant_loot=api
    E.ui_hud_dotmarks={get_current_target_obj=function() return t.objs[818] end,
        item_pickup_intercept=function() error("oversize target reached FDDA") end}
    t.fire("actor_on_first_update")
    local m=setmetatable({id=t.body:id(),obj=t.body,section=t.body:section(),Close=function() end,
        loot={hide={count=1},tail={count=2}},CC={cell={
            {section="hide",flags={selected=true}},{section="tail",flags={}},{section="tail",flags={}}}}},
        {__index=api.UIMutantLoot})
    m:Loot(true)
    assert(wear==0 and #awards==0 and m.loot.hide.count==1 and m.loot.tail.count==2)
    t.actor:transfer_item(t.objs[817],t.body)
    t.body:transfer_item(t.objs[818],t.actor)
    w:flush()
    w:drop(t.objs[818])
    local flags={ret_value=true}
    E.ui_hud_dotmarks.item_pickup_intercept(t.objs[817],flags)
    assert(not flags.ret_value)
    flags.ret_value=true
    t.fire("actor_on_item_before_pickup",t.objs[818],flags)
    assert(not flags.ret_value and not t.objs[818]:parent())
    for id=819,820 do
        local o=t.obj(id,"tail",.1)
        w:spawn(o)
        w:drop(o)
    end
    local batch={819}
    E.liz_fdda_redone_item_pickup.get_pickup_items(batch)
    assert(#batch==1 and batch[1]==819)
    E.liz_fdda_redone_item_pickup=animation
    m:Loot(false)
    assert(wear==0 and m.CC.cell[1].flags.selected)
    m:Loot(true)
    assert(wear==1 and #awards==1 and awards[1]=="tail")
    assert(t.body.remainder.hide.count==1 and t.body.remainder.tail.count==1)
    mode(true)
    m:Loot(false)
    assert(wear==2 and awards[2]=="hide")
    E.ui_mutant_loot,E.ui_hud_dotmarks=old,dots
    -- Three matching packets can occupy the same final free square.
    mode(false)
    for id=821,823 do spawn(id,"ammo",t.stash) end
    local stack,upgrades,kind=t.a.stack,E.utils_item.has_upgrades,E.IsItem
    E.IsItem=function() end
    w:spawn(t.obj(824,"bandage",.1))
    t.a.stack=true
    E.utils_item.has_upgrades=function() return false end
    t.loot(t.stash)
    local inv=t.upstream("G.A.M.M.A. Accurate Defense Values","scripts/ui_inventory.script")
    local check_item=gui.CheckItem
    t.execute(t.method(inv,"UIInventory:CheckItem"),setmetatable({UIInventory=gui},{__index=E}),"native ID resolution")
    click(821,true)
    gui.CheckItem=check_item
    assert(#w.queue==3,#w.queue)
    w:flush()
    t.refresh()
    check()
    assert(#t.lookup(821).ids==3)
    t.hide()
    -- Simulate a delayed third-party ground transfer after the gap filled.
    w:pickup(t.objs[818])
    t.open()
    local state=t.a.inventory_tetris_state
    assert(state.review and state.review.hold and #state.review.drop==0)
    assert(t.lookup(814).x==2 and t.lookup(815).x==2)
    t.hide()
    assert(t.objs[818]:parent()==t.actor and not next(w.queue))
    print("PASS Fast Transfer refusal and an unexpected late pickup held without repacking or dropping")
    mode(true)
    t.a.stack,E.utils_item.has_upgrades,E.IsItem=stack,upgrades,kind
    gear.current,E.SYS_GetParam,E.utils_xml.get_item_axis=current,get,axis
    print("PASS fixed loot blocks oversized ground and Dot Marks targets, mutant selection and partial harvest preserve parts and knife")
end
