-- Run inside the restricted-character fixture with the installed Priler
-- matcher, O'Brien promotion, HD setter, and native loot and trade methods.
return function(t)
    local E,gui,objs,world=t.E,t.gui,t.objs,t.world
    local src,stash,actor=gui.CC.npc_bag,t.stash,t.actor
    local path="inventory_tetris/loot/stash_stacking"
    local inv=t.upstream("G.A.M.M.A. Accurate Defense Values","scripts/ui_inventory.script")
    local utils=t.upstream("Obriens_GAMMA_Overhaul_v1.6.2_FOMOD","scripts/utils_ui.script")
    local function install(text,class,name,env)
        t.execute(t.method(text,class..":"..name),env,name)
    end
    local function mode(enabled)
        t.trade.config[path]=enabled
        t.fire("on_option_change")
    end
    local function together(cc,a,b)
        return assert(cc.indx_id[a])==assert(cc.indx_id[b])
    end
    local function send(id,dest)
        local o=objs[id]
        o:parent():transfer_item(o,dest)
        world:flush()
    end
    local function parts(cc)
        assert(together(cc,815,816) and together(cc,815,817))
        local ci=cc:GetCell_ID(815)
        assert(ci.ID==816 and ci.area and ci:HasChild(objs[815]) and ci:HasChild(objs[817]))
        return ci
    end
    local mass=t.mass()
    assert(t.trade.config[path]==true)
    local original=E.SYS_GetParam
    E.SYS_GetParam=function(a,sec,k,d)
        if sec=="part" and k=="use_condition" then return true end
        return original(a,sec,k,d)
    end
    src.priler_stacking,src.stack_all=true,true
    send(815,stash)
    t.loot(stash)
    local area=assert(src:GetCell_ID(815).area)
    send(816,stash)
    send(817,stash)
    t.refresh()
    assert(rawequal(parts(src).area,area))
    assert(together(src,804,806))
    -- Switching MCM cannot change an active list. Reopening switches
    -- policies even when the native sorter runs before GUI_on_show.
    mode(false)
    assert(E.inventory_tetris_access.native_stash(gui))
    t.loot(stash)
    assert(not together(src,815,816) and not together(src,804,805))
    mode(true)
    t.loot(stash)
    parts(src)
    src.stack_all=false
    t.loot(stash)
    assert(together(src,815,817) and not together(src,815,816))
    src.stack_all=true
    src.disable_stack=true
    t.loot(stash)
    assert(not together(src,815,817))
    src.disable_stack=nil
    t.loot(t.body)
    assert(not together(src,810,811))
    gui.npc_is_companion=true
    assert(not E.inventory_tetris_access.native_stash(gui))
    gui.npc_is_companion=false
    t.hidden(815)
    t.loot(stash)
    assert(not together(src,815,816) and not together(src,815,817))
    t.hidden(nil)
    local lock={sec="part",ids={815}}
    assert(t.store.toggle_lock(lock))
    t.loot(stash)
    assert(not together(src,815,816) and not together(src,815,817))
    assert(t.store.toggle_lock(lock)==false)
    t.hide()
    local saved=t.reload()
    assert(saved.inventory_tetris_stacking.matches and not saved.inventory_tetris_stacking.stash_stacking)
    t.loot(stash)
    local ci=parts(src)
    -- Select a lower-condition child using the installed picker.
    local old_picker,ownership,check=gui.CC.picker,gui.Picker_Ownership,gui.CheckItem
    local I=setmetatable({UIInventory={}}, {__index=E})
    for _,name in ipairs({"Picker_Ownership","Picker_OwnerCell","CheckItem","TMode_Buy","TMode_Sell"}) do
        install(inv,"UIInventory",name,I)
    end
    gui.CheckItem,gui.Picker_Ownership,gui.Picker_OwnerCell=I.UIInventory.CheckItem,I.UIInventory.Picker_Ownership,I.UIInventory.Picker_OwnerCell
    gui.CC.picker={parent={bag="npc_bag",idx=ci.indx},GetObj=function() return objs[815] end}
    gui:On_CC_Mouse1_DB("picker",1)
    gui.CC.picker,gui.Picker_Ownership,gui.Picker_OwnerCell=old_picker,ownership,nil
    assert(#world.queue==1 and world:deliver()==objs[815])
    t.refresh()
    assert(stash.children[816] and stash.children[817] and #t.lookup(815).ids==1)
    send(815,stash)
    t.loot(stash)
    ci=parts(src)
    gui.holding_ctrl=true
    t.veto(817)
    gui:On_CC_Mouse1_DB("npc_bag",ci.indx)
    assert(#world.queue==0)
    t.veto(nil)
    t.hidden(815)
    gui:On_CC_Mouse1_DB("npc_bag",ci.indx)
    assert(#world.queue==0)
    t.hidden(nil)
    gui:On_CC_Mouse1_DB("npc_bag",ci.indx)
    gui.holding_ctrl=false
    assert(#world.queue==3)
    world:flush()
    t.refresh()
    for id=815,817 do assert(objs[id]:parent()==actor and #t.lookup(id).ids==1) end
    assert(math.abs(mass-t.mass())<.0001)
    t.hide()
    gui.CheckItem=check
    -- A native stack must expand into separate footprints in a stowed
    -- pack. Another pack of the same model remains a distinct target.
    for id=860,861 do world:spawn_loot(t.obj(id,"equ_military_pack",1.5),stash) end
    for id=862,864 do world:spawn_loot(t.obj(id,"bandage",.1),stash) end
    t.loot(stash)
    assert(not together(src,860,861) and together(src,862,864))
    t.drag(862,true)
    local icon=src:GetCell_ID(860).cell
    t.cursor(true,src.st.ox+icon.x+1,src.st.oy+icon.y+1)
    local aim=assert(t.a.inventory_tetris_state.loot.last)
    assert(aim.local_move and aim.ok,aim.reason)
    t.key(1,false)
    t.key(8,false)
    t.frame()
    assert(#world.queue==3)
    for _,e in ipairs(world.queue) do assert(e.from==stash and e.to~=actor) end
    -- Leave the native loot icon before the next player-only gesture.
    t.cursor(false,0,0)
    src:Update()
    t.settle()
    t.hide()
    t.reload()
    local pack=assert(t.store.record(860))
    local occupied={}
    for id=862,864 do
        local p=assert(pack.items[id])
        local cell=p.x.."/"..p.y
        assert(not occupied[cell] and objs[id]:parent()==world.boxes[pack.box])
        occupied[cell]=true
    end
    assert(not t.store.record(861) and math.abs(t.mass()-mass)<.0001)
    t.loot(stash)
    assert(not together(src,860,861))
    for id=11000,11999 do
        local item=t.obj(id,"beans",.1)
        world:spawn_loot(item,stash)
        src:AddItem(item)
        assert(together(src,11000,id))
    end
    assert(E.size_table(src:GetCell_ID(11000).childs)==999)
    t.loot(stash)
    -- Reopening the same stash goes through GAMMA's deferred sorter.
    for i=1,200 do
        if not src.sorter then break end
        src:Update()
    end
    assert(not src.sorter and E.size_table(src:GetCell_ID(11000).childs)==999)
    t.hide()
    for id=11000,11999 do stash.children[id],world.server[id],objs[id]=nil,nil,nil end
    print("PASS stash stack to three private pack cells, separate shells, reload and 1,000 objects in one native stack")
    src.priler_stacking,src.stack_all=nil,nil
    print("PASS stash default, MCM reopen, native condition and picker rules, HD promotion, locks, hidden/vetoed child, individual and Ctrl withdrawals")

    -- Trade panels keep native grouping even with stash stacking off.
    mode(false)
    local prior,oldmode=gui.CC,gui.mode
    gui.CC,gui.mode={},"trade"
    local U=setmetatable({UICellContainer={},get_item_trade_status=function() return 4 end,
        get_item_cost=function(o) return math.floor(o:condition()*100+.5) end},{__index=E})
    install(utils,"UICellContainer","GetCellCost",U)
    local function panel(name)
        local cc=t.trade.bag(name,360,450)
        cc.stack_all,cc.priler_stacking,cc.trade_profile=true,true,{}
        cc.GetCellCost=U.UICellContainer.GetCellCost
        cc:Reinit({})
        return cc
    end
    local stock,buy,sell,player=panel("npc_trade_bag"),panel("npc_trade"),panel("actor_trade"),panel("actor_trade_bag")
    local function show(cc)
        for id=815,817 do cc:AddItem(objs[id]) end
    end
    local alive=stash.alive
    stash.alive=function() return true end
    local funds=1000
    actor.money=function() return funds end
    actor.give_money=function(_,n) funds=funds+n end
    stash.money=function() return 2000-funds end
    stash.give_money=function() end
    for id=815,817 do send(id,stash) end
    show(stock)
    parts(stock)
    show(buy)
    assert(buy:GetCellCost(parts(buy))==179)
    buy:Reinit({})
    assert(funds==1000 and not next(world.queue))
    show(buy)
    I.UIInventory.TMode_Buy(gui)
    assert(funds==821 and #world.queue==3)
    world:flush()
    show(player)
    assert(not together(player,815,816) and not together(player,815,817))
    show(sell)
    assert(sell:GetCellCost(parts(sell))==179)
    assert(t.store.toggle_lock(lock))
    assert(gui:TMode_Sell()==false and #world.queue==0 and funds==821)
    assert(t.store.toggle_lock(lock)==false)
    -- Native baseline against a simulated stash. The real NPC wrapper
    -- (including ordinary sales) runs in trade.lua.
    I.UIInventory.TMode_Sell(gui)
    assert(funds==1000 and #world.queue==3)
    world:flush()
    for id=815,817 do
        assert(stash.children[id]==objs[id] and objs[id]:condition()==(id==816 and .91 or .44))
        send(id,actor)
    end
    assert(math.abs(mass-t.mass())<.0001)
    stash.alive,stash.money,stash.give_money=alive,nil,nil
    actor.money,actor.give_money=nil,nil
    gui.CC,gui.mode,gui.update_info=prior,oldmode,nil
    mode(true)
    E.SYS_GetParam=original
    print("PASS native trader stock and offers, mixed-condition price, cancellation, buy, locked sale veto, sell and separate player footprints")
end
