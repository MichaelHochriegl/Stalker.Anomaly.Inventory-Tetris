-- Runs after stacking.lua has built two real loaded cases and a 48-round
-- stack. Use installed trade callbacks and cells with queued ALife events.
return function(t)
    local E,g,o,actor,world=t.E,t.gui,t.objs,t.actor,t.world
    local store,tr=t.store,t.trade
    t.open()
    local s=t.a.inventory_tetris_state
    local function put(parent,id,x,y,turn)
        local v=t.popup(o[parent])
        local ok,why=t.storage.transfer(t.a,s,v,assert(t.lookup(id),id),true,x,y,turn or false,false)
        assert(ok,why)
        t.settle()
        E.inventory_tetris_window.close(s)
    end
    put(829,826,1,1,true)
    put(812,804,1,1)
    put(801,812,1,1)
    put(803,801,1,1)
    put(803,829,6,1)
    -- Fill all unoccupied player cells, without ever staging sale
    -- objects in any of them. Fresh medkits each need one footprint.
    world:spawn(t.obj(11999,"it_pouch_small",.2))
    local spare=-2 -- The new pouch will occupy two cells on the next projection.
    for _,grid in ipairs({s.board,s.board.rig,s.board.pockets}) do spare=spare+grid.capacity-grid.used end
    world:spawn(t.obj(22850,"bandage",.1))
    world:spawn(t.obj(22886,"drug_radioprotector",.1))
    for i=3,spare do world:spawn(t.obj(12000+i,"medkit",.1)) end
    t.hide()
    local before=t.mass()
    local npc=t.body
    local old,mode,alive,check=g.CC,g.Item_On_Mode,npc.alive,g.CheckItem
    local sound=E.itms_manager.play_item_sound
    local funds,cash,refuse=1000,2000,nil
    actor.money=function() return funds end
    actor.give_money=function(_,n) funds=funds+n end
    npc.money=function() return cash end
    npc.give_money=function(_,n) cash=cash+n end
    npc.alive=function() return true end
    E.itms_manager.play_item_sound=function() end
    local text=tr.I.trade_cells
    local U=setmetatable({UICellContainer={},get_item_trade_status=function(obj) return obj:id()==refuse and 1 or 4 end,
        get_item_cost=function(obj) return obj:id()==827 and 30 or 100 end,dup_table=function(x) return x end},{__index=E})
    for _,name in ipairs({"GetCell_ID","IsTradable","GetCellCost","TransferItem","RemoveItem"}) do
        t.execute(t.method(text,"UICellContainer:"..name),U,name)
    end
    local inv=tr.I.trade_inventory
    local I=setmetatable({UIInventory={}},{__index=E})
    for _,name in ipairs({"CheckItem","Picker_Ownership","Picker_OwnerCell"}) do
        t.execute(t.method(inv,"UIInventory:"..name),I,name)
    end
    g.CheckItem=I.UIInventory.CheckItem
    tr.I.in_actor_inv=function(obj) return obj:parent()==actor end
    tr.I.in_npc_inv=function(owner,obj) return obj:parent()==owner end
    g.CC,g.mode,g.npc_id,g.npc_is_box={},"trade",npc:id(),false
    g.bag_id.actor_trade_bag,g.bag_id.actor_trade=3,4
    function g:Item_On_Mode(m,b) return m=="move" and (b=="actor_trade_bag" or b=="actor_trade") end
    local function panel(name)
        local c=tr.bag(name,360,450)
        c.stack_all,c.priler_stacking,c.trade_profile=true,true,{mode=1}
        for k,f in pairs(U.UICellContainer) do c[k]=f end
        c:Reinit({})
        return c
    end
    local player,offer=panel("actor_trade_bag"),panel("actor_trade")
    panel("npc_trade_bag")
    panel("npc_trade")
    local price,warning,enabled
    g.player_trade_price={SetText=function(_,str) price=str end}
    g.player_trade_sell={Enable=function(_,on) enabled=on end}
    g.message_box={InitMessageBox=function() end,SetText=function(_,str) warning=str end,ShowDialog=function() end}
    local function update()
        g.update_info=nil
        player:Update()
    end
    local function open()
        g.mode,g.npc_id,g.item_in_hold="trade",npc:id(),nil
        player:Reinit(g:ParseInventory(actor))
        for i=1,200 do if not player.sorter then break end; player:Update() end
        tr.show()
        update()
        s=player.inventory_tetris_state
        assert(s.live and s.board and s.partial and not s.incomplete)
    end
    local function root(id)
        g:InitProperties(o[id],"actor_trade_bag")
        t.menu.clicked=assert(t.menu.entries.st_it_open,id)
        t.U.UICellProperties.OnListItemDbClicked(t.menu)
        update()
        assert(s.window.view.path[1].id==id)
    end
    local function aim(id)
        local w=assert(s.window)
        for _,it in ipairs(w.board.items) do
            for _,member in ipairs(it.ids) do
                if member==id then
                    tr.point(player,w.x+w.left+(it.x-.5)*w.dx,w.y+w.top+(it.y-.5)*w.dy)
                    update()
                    return it
                end
            end
        end
        error("missing "..id)
    end
    local function enter(id,shortcut)
        aim(id)
        local k=shortcut and s.controls.key_open or 2
        t.key(k,true); t.key(k,false)
        update()
        local path=s.window.view.path
        assert(path[#path].id==id,id)
    end
    local function drag(id,blocked,shift)
        aim(id)
        if shift then t.key(9,true) end
        t.key(1,true)
        local w=s.window
        assert(w.drag and w.drag.trade)
        tr.point(offer,1,1)
        update()
        assert(w.last_hint==(blocked=="locked" and "Cannot offer" or "Offer for sale"),w.last_hint)
        t.key(1,false)
        if shift then t.key(9,false) end
        update()
        assert(not offer.indx_id[id]==not not blocked,id)
    end
    local function placement()
        for id=826,828 do
            local r=store.record(829)
            local p=r.items[id]
            assert(p.x==1 and p.y==1 and p.rotated and o[id]:parent()==world.boxes[r.box])
        end
        assert(not next(world.queue) and funds==1000 and math.abs(t.mass()-before)<.0001)
    end
    local function deep()
        root(803)
        enter(801,true)
        enter(812)
    end
    local function click()
        t.key(1,true); t.key(1,false)
        update()
    end
    local function double(id,ctrl)
        aim(id)
        if ctrl then t.key(8,true) end
        click()
        assert(not offer.indx_id[id])
        click()
        if ctrl then t.key(8,false) end
    end
    local function away()
        local w=s.window
        tr.point(player,w.x+70,w.y+12)
        update()
    end
    local function sweep(id,key)
        away()
        t.key(key or 9,true)
        aim(id)
        update()
        t.key(key or 9,false)
    end
    local restart,xenotech,loris=dofile("tests/traders.lua")(t)
    -- The level binding can allocate a different Lua userdata every time
    -- it returns the same engine object. The transfer still takes the
    -- original object, just as X-Ray unwraps the pointer on entry.
    local function backpack_sales(npc_section,profile_id,limited)
        local lookup,transfer=E.level.object_by_id,actor.transfer_item
        local policy,profile,section,debit=E.inventory_tetris_traders,npc.profile_name,npc.section,npc.give_money
        E.inventory_tetris_traders=restart()
        npc.section=function() return npc_section end
        npc.profile_name=function() return profile_id end
        if not limited then npc.give_money=function(_,n) assert(n==-100) end end
        local exchange,partner,db_storage=g.On_Item_Exchange,g.GetPartner,E.db.storage
        for _,name in ipairs({"GetPartner","On_Item_Exchange"}) do
            t.execute(t.method(inv,"UIInventory:"..name),I,name)
        end
        g.GetPartner,g.On_Item_Exchange=I.UIInventory.GetPartner,I.UIInventory.On_Item_Exchange
        E.db.storage={[npc:id()]={object=npc}}
        local handles=setmetatable({},{__mode="k"})
        E.level.object_by_id=function(id)
            local obj=lookup(id)
            if id~=22850 and id~=22886 then return obj end
            local handle=newproxy(true)
            getmetatable(handle).__index=obj
            handles[handle]=obj
            return handle
        end
        actor.transfer_item=function(self,item,to)
            return transfer(self,assert(handles[item]),to)
        end
        open()
        for i,id in ipairs({22850,22886}) do
            assert(g:On_CC_Mouse1_DB("actor_trade_bag",assert(player.indx_id[id])))
            update()
            g:TMode_RefreshInventories()
            g:TMode_UpdatePrice(g.player_trade_price,g.player_trade_sell,"actor_trade")
            assert(enabled and price=="100 RU" and offer.indx_id[id] and not player.indx_id[id])
            if i==1 then
                -- A replacement with the same ID, section and parent still
                -- loses the original lifetime stamp during permission checks.
                local cond,key=g.Cond_Move,"inventory_tetris_public_key"
                g.Cond_Move=function(self,...)
                    local ok=cond(self,...)
                    E.se_save_var(id,nil,key,nil)
                    return ok
                end
                assert(g:TMode_Sell()==false and offer.indx_id[id] and not next(world.queue))
                g.Cond_Move=cond
            end
            g:TMode_Sell()
            assert(#world.queue==1 and world.queue[1].item==o[id] and not offer.indx_id[id],
                "enabled Sell left "..o[id]:section().." in the offer")
            assert(not enabled and price=="0 RU" and funds==1000+100*(i-1))
            g:TMode_Sell()
            assert(#world.queue==1)
            world:flush()
            t.frame(250)
            assert(not store.sale() and npc.children[id]==o[id])
            assert(funds==1000+100*i and cash==2000-(limited and i*100 or 0))
        end
        t.hide()
        E.inventory_tetris_traders,npc.profile_name,npc.section,npc.give_money=policy,profile,section,debit
        E.level.object_by_id,actor.transfer_item=lookup,transfer
        g.On_Item_Exchange,g.GetPartner,E.db.storage=exchange,partner,db_storage
        for _,id in ipairs({22850,22886}) do npc:transfer_item(o[id],actor) end
        world:flush()
        funds,cash=1000,2000
        placement()
        print("PASS backpack bandage and radioprotector, fresh Lua handles, native offer refresh and one payment each",profile_id)
    end
    backpack_sales("m_trader","esc_2_12_stalker_trader")
    backpack_sales("stalker",xenotech)
    backpack_sales("stalker",loris)
    backpack_sales("stalker","army_south_mechan_mlr")
    backpack_sales("stalker","finite",true)
    backpack_sales("stalker","unknown",true)
    open()
    assert(s.board.used==s.board.capacity,"expected full player pack")
    root(11999)
    E.inventory_tetris_window.close(s)
    assert(not g:IT_CanOpen(o[802],"actor_trade_bag"))
    assert(not g:Action_Move(o[802],"actor_trade_bag"))
    root(803)
    drag(801,"locked")
    E.inventory_tetris_window.close(s)
    deep()
    local fd=E.liz_fdda_redone_consumables
    E.liz_fdda_redone_consumables={check_ready=function(cell) return cell.ID==804 end}
    drag(804,"locked")
    E.liz_fdda_redone_consumables=fd
    drag(804)
    assert(price=="100 RU")
    local parse=g.ParseInventory
    g.ParseInventory=function() error("simulated inventory refresh failure") end
    local broken=g.ParseInventory
    assert(not pcall(g.TMode_RefreshInventories,g) and g.ParseInventory==broken)
    g.ParseInventory=parse
    g:TMode_RefreshInventories()
    assert(offer.indx_id[804] and not player.indx_id[804])
    E.inventory_tetris_window.close(s)
    assert(not g:Action_Move(o[803],"actor_trade_bag") and not g:Action_Drop(o[803],"actor_trade_bag"))
    assert(g:Action_Move(804,"actor_trade"))
    assert(not offer.indx_id[804] and not player.indx_id[804] and price=="0 RU")
    update()
    root(803)
    enter(829)
    drag(826)
    assert(price=="230 RU" and offer.indx_id[828])
    local picker=g.Picker_Ownership
    g.Picker_Ownership,g.Picker_OwnerCell=I.UIInventory.Picker_Ownership,I.UIInventory.Picker_OwnerCell
    g.CC.picker={parent={bag="actor_trade",idx=offer.indx_id[827]},GetObj=function() return o[827] end}
    g:On_CC_Mouse1_DB("picker",1)
    g.CC.picker,g.Picker_Ownership,g.Picker_OwnerCell=nil,picker,nil
    update()
    assert(price=="200 RU" and #aim(827).ids==1)
    placement()
    t.hide()
    placement()
    assert(not next(offer.indx_id) and not t.tx.busy())
    print("PASS #31 native menu, nested shortcut, offer preview, refresh, picker member removal and close preserve rotated ammunition")
    open()
    root(803)
    double(801)
    sweep(829)
    assert(not next(offer.indx_id),"loaded containers must stay put")
    -- Simulate GAMMA reporting a native cell underneath the open window.
    -- Outside it, the same handler must still read the native item.
    do
        local fast=setmetatable({key_state=function() return 1 end},{__index=E})
        local prior,get,reads=E.ish_fast_transfer,offer.GetObj,0
        t.execute(t.upstream("G.A.M.M.A. Fast Transfer fix","scripts/ish_fast_transfer.script"),fast,"GAMMA Fast Transfer")
        E.ish_fast_transfer=fast
        t.fire("actor_on_first_update")
        offer.GetObj=function() reads=reads+1 end
        fast.Ishy_On_Hover(offer,1)
        assert(reads==0,"Shift reached the covered offer")
        tr.point(offer,1,1)
        fast.Ishy_On_Hover(offer,2)
        assert(reads==1,"uncovered native fast transfer was blocked")
        E.ish_fast_transfer,offer.GetObj=prior,get
    end
    enter(829)
    aim(826)
    click()
    t.frame(410)
    click()
    assert(not next(offer.indx_id),"slow clicks offered a stack")
    t.key(9,true); update(); t.key(9,false)
    assert(not next(offer.indx_id),"point then Shift must leave case drag available")
    t.key(1,true)
    away()
    aim(826)
    t.key(1,false)
    click()
    assert(not next(offer.indx_id),"cancelled drag counted as a click")
    away()
    double(826)
    assert(offer.indx_id[826] and not offer.indx_id[827] and not offer.indx_id[828] and price=="100 RU")
    assert(g:Action_Move(826,"actor_trade"))
    update()
    double(826,true)
    assert(offer.indx_id[826] and offer.indx_id[827] and offer.indx_id[828] and price=="230 RU")
    placement()
    t.hide()
    placement()
    open()
    deep()
    t.veto(804)
    away()
    t.key(9,true)
    aim(804)
    assert(not offer.indx_id[804])
    t.veto(nil)
    for i=1,20 do update() end
    assert(not next(offer.indx_id),"stationary hover retried a veto")
    t.key(9,false)
    sweep(804,10)
    assert(offer.indx_id[804] and price=="100 RU")
    E.inventory_tetris_window.close(s)
    root(818)
    aim(813)
    t.key(2,true); t.key(2,false)
    local w=s.window
    assert(w.list and w.list.rows[1].id==813)
    tr.point(player,w.x+30,w.y+70)
    click()
    assert(w.pick==813)
    double(813)
    assert(offer.indx_id[813] and not offer.indx_id[819] and price=="200 RU")
    assert(g:Action_Move(813,"actor_trade"))
    update()
    away()
    t.key(9,true)
    aim(813)
    update()
    aim(819)
    update()
    t.key(9,false)
    assert(offer.indx_id[813] and offer.indx_id[819] and price=="300 RU")
    assert(g:Action_Move(813,"actor_trade") and g:Action_Move(819,"actor_trade"))
    E.inventory_tetris_window.close(s)
    update()
    root(803)
    enter(829)
    offer.sorter=true
    sweep(826)
    offer.sorter=nil
    assert(not offer.indx_id[826])
    sweep(826)
    assert(offer.indx_id[826] and offer.indx_id[827] and offer.indx_id[828] and price=="330 RU")
    placement()
    t.hide()
    placement()
    print("PASS #31 nested double-click, Ctrl stack, Shift sweep, refusal, close and exact prices")
    open()
    deep()
    t.veto(804); drag(804,true); t.veto(nil)
    refuse=804;drag(804,true);refuse=nil
    local get,cond=player.GetCell_ID,g.Cond_Move
    g.Cond_Move=function() error("simulated veto failure") end
    drag(804,true)
    assert(player.GetCell_ID==get)
    g.Cond_Move=cond
    local param=E.SYS_GetParam
    E.SYS_GetParam=function(a,sec,k,d)
        if sec=="medkit" and k=="quest_item" then return true end
        return param(a,sec,k,d)
    end
    drag(804,"locked")
    E.SYS_GetParam=param
    assert(store.toggle_lock({ids={804},sec="medkit"}))
    drag(804,"locked")
    double(804)
    sweep(804)
    assert(not next(offer.indx_id))
    assert(store.toggle_lock({ids={804},sec="medkit"})==false)
    drag(804)
    local rig=store.record(812)
    local fake={sec="it_pouch_small",mount="left",mount_key=store.mark_mount(11999)}
    rig.items[11999]=fake
    g:TMode_Sell()
    rig.items[11999]=nil
    assert(not t.tx.busy() and not next(world.queue))
    local se=world.server[812]
    local parent=se.parent_id
    se.parent_id=actor:id()
    g:TMode_Sell()
    se.parent_id=parent
    t.veto(804);g:TMode_Sell();t.veto(nil)
    refuse=804;g:TMode_Sell();refuse=nil
    cash=10;g:TMode_Sell()
    assert(warning=="not_enough_money_partner")
    cash=2000
    placement()
    g.npc_id=t.stash:id()
    g:TMode_Sell()
    t.frame()
    assert(not next(offer.indx_id))
    t.hide()
    placement()
    print("PASS #31 changed source and partner, lock, third-party veto, trader refusal and insufficient funds")
    local function restore(save)
        t.fire("load_state",save)
        t.fire("actor_on_first_update")
        assert(not store.blocked(),store.blocked())
    end
    local function packets()
        open()
        root(803)
        enter(829)
        drag(826)
        g:TMode_Sell()
        t.hide()
    end
    local function returned()
        world:flush()
        t.frame(250)
        assert(not store.sale() and not t.tx.busy() and cash==2000)
        placement()
    end

    -- Refusal before enqueue and exception after enqueue have different
    -- semantics. Neither should wait for a delivery that cannot happen.
    local exchange,item_update=g.On_Item_Exchange,g.On_Item_Update
    for _,scenario in ipairs({"refuse","throw","forwarded"}) do
        local calls=0
        g.On_Item_Exchange=function(self,...)
            calls=calls+1
            if calls==2 and scenario=="refuse" then return false end
            exchange(self,...)
            if calls==2 and scenario=="forwarded" then return false end
            if calls==2 then error("interrupted after enqueue") end
        end
        packets()
        g.On_Item_Exchange=exchange
        local sent=scenario=="refuse" and 1 or 2
        assert(#world.queue==sent and store.sale().phase=="returning" and g.On_Item_Update==item_update)
        t.reload()
        if scenario=="forwarded" then
            world:deliver()
            t.frame(250)
            world:deliver(2)
            t.frame(250)
            assert(store.sale() and #world.queue==1)
        end
        world:flush()
        t.frame(250)
        assert(#world.queue==(scenario=="forwarded" and 1 or sent))
        returned()
    end
    print("PASS #31 refusal before enqueue and exception after dispatch roll back only dispatched objects")

    dofile("tests/bolts.lua")(t,open,offer,function()
        deep()
        drag(804)
        E.inventory_tetris_window.close(s)
    end,function(balance,trader)
        if balance then funds,cash=balance,trader end
        return funds,cash
    end)
    placement()

    -- Simulate X-Ray clamping debits for unlimited traders. Use the
    -- reported profile and a second profile with a much smaller balance.
    local credit,debit=actor.give_money,npc.give_money
    do
        local desc=t.upstream("Grok's and Darkasleif's Armor Exchange","configs/gameplay/character_desc_escape.xml")
        local sid="esc_2_12_stalker_trader"
        local money=assert(desc:match('<specific_character id="'..sid..'".-<money ([^>]+)>'))
        local rich=assert(tonumber(money:match('min="(%d+)"')))
        assert(money:find('infinitive="1"',1,true))
        local name,profile=npc.name,npc.profile_name
        local calls,credits=0,0
        npc.name=function() return "esc_m_trader" end
        local current=sid
        npc.profile_name=function() return current end
        npc.transfer_money=function() calls=calls+1 end
        npc.give_money=function(_,n) cash=math.max(cash,cash+n) end
        actor.give_money=function(self,n) credits=credits+1;credit(self,n) end
        cash=rich
        local function reject_unchanged()
            local previous=credits
            packets()
            world:flush()
            t.frame(250)
            assert(store.sale() and store.sale().phase=="returning","unchanged balance accepted without unlimited flag")
            assert(funds==1000 and credits==previous and cash==rich)
            t.frame(250)
            assert(#world.queue==3)
            world:flush()
            t.frame(250)
            assert(not store.sale())
            placement()
        end
        -- The name and balance alone grant no exception when neither
        -- the callback nor a configured XML definition is available.
        reject_unchanged()
        local baseline=t.reload()
        local home=o[804]:parent()
        for _,id in ipairs({805,804}) do
            if id==804 then
                current="test_unlimited_trader"
                npc.name=function() return "other_trader" end
                cash=500
            end
            local balance=cash
            t.fire("on_specific_character_init",current,{money_infinitive=true})
            open()
            if id==805 then g:Action_Move(o[id],"actor_trade_bag") else deep();drag(id) end
            assert(offer.indx_id[id])
            g:TMode_Sell()
            assert(#world.queue==1 and funds==1000)
            t.hide()
            t.reload()
            world:flush()
            t.frame(250)
            t.frame(250)
            assert(funds==1100 and cash==balance and not store.sale(),current.." failed to pay for #"..id)
            assert(npc.children[id]==o[id] and not next(world.queue))
            if id==805 then
                npc:transfer_item(o[id],actor)
                world:flush()
                funds=1000
            end
        end
        assert(calls==0 and credits==2 and store.count(812)==0)
        assert(math.abs(t.mass()+o[804]:weight()-before)<.0001)
        -- Restore the simulated physical world before loading its matching snapshot.
        npc:transfer_item(o[804],home)
        world:flush()
        restore(baseline)
        funds=1000
        current,cash="test_finite_trader",rich
        t.fire("on_specific_character_init",current,{money_infinitive=false})
        reject_unchanged()
        -- #41: repeat with a fresh policy module and no character callbacks.
        -- One sale starts after reload. The other crosses a second VM reset
        -- in flight. Both require the original delivery before one credit.
        local old_traders=E.inventory_tetris_traders
        E.inventory_tetris_traders=restart()
        for _,id in ipairs({805,804}) do
            current=id==805 and xenotech or loris
            local prior=credits
            open()
            if id==805 then g:Action_Move(o[id],"actor_trade_bag") else deep();drag(id) end
            assert(offer.indx_id[id])
            g:TMode_Sell()
            t.hide()
            if id==804 then
                E.inventory_tetris_traders=restart()
                t.reload()
            end
            t.frame(250)
            assert(funds==1000 and credits==prior and #world.queue==1)
            world:flush()
            t.frame(250);t.frame(250)
            assert(credits==prior+1 and funds==1100 and cash==rich and not store.sale())
            assert(npc.children[id]==o[id] and not next(world.queue))
            npc:transfer_item(o[id],id==805 and actor or home)
            world:flush()
            restore(baseline)
            funds=1000
            placement()
        end
        current="finite"
        reject_unchanged()
        current=loris
        local init
        E.inventory_tetris_traders,init=restart()
        init(loris,{money_infinitive=false})
        reject_unchanged()
        E.inventory_tetris_traders=old_traders
        print("PASS #41 Xenotech and Loris after VM restart, nested in-flight reload, finite override and rollback")
        npc.name,npc.profile_name=name,profile
        npc.transfer_money,npc.give_money,actor.give_money=nil,debit,credit
        cash=2000
        placement()
        print("PASS #31 two unlimited profiles pay once across reload, missing and finite flags require an exact debit")
    end
    for _,failure in ipairs({"false","silent","throw"}) do
        actor.give_money=function()
            if failure=="false" then return false end
            if failure=="throw" then error("credit interrupted") end
        end
        packets()
        world:flush()
        t.frame(250)
        local j=store.sale()
        assert(j.phase=="returning" and j.payment.refund and j.payment.after_trader==1770)
        assert(funds==1000 and cash==2000)
        actor.give_money=credit
        t.reload()
        t.frame(250)
        assert(#world.queue==3)
        returned()
    end
    print("PASS #31 failed, throwing or silent credit compensates one debit and returns original items")

    packets()
    local missing=table.remove(world.queue)
    world:flush()
    t.frame(250)
    assert(store.count(829)==1 and funds==1000)
    local pristine=t.reload()
    local lost=missing.item:id()
    local damaged=t.reload()
    damaged.inventory_tetris_storage.sales[1].items[lost]=nil
    restore(damaged)
    t.frame(60000)
    assert(store.sale().hold and t.tx.using(lost) and not t.tx.busy() and funds==1000)
    restore(pristine)
    local wrong=t.reload()
    wrong.inventory_tetris_storage.sales[1].price=999
    restore(wrong)
    t.frame(60000)
    assert(store.sale().hold and not t.tx.busy() and funds==1000)
    restore(pristine)
    local orphan=t.reload()
    t.fire("server_entity_on_unregister",world.server[829])
    t.reload()
    t.frame(60000)
    assert(store.sale().hold and store.has_quarantine() and not t.tx.busy() and store.record(818))
    assert(t.tx.using(803) and not next(world.queue) and funds==1000)
    restore(orphan)
    print("PASS #31 incomplete batch, changed total and quarantined sale path isolate reservations without payment")

    -- Remove a queued event entirely from the world, including across
    -- reload. No timer is allowed to recreate it or free its footprint.
    for i=1,1000 do world:spawn_loot(t.obj(30000+i,"beans",.01),npc) end
    local walk,ruck=npc.iterate_inventory,actor.iterate_ruck
    local scans,actor_scans=0,0
    npc.iterate_inventory=function(self,...) scans=scans+1;return walk(self,...) end
    actor.iterate_ruck=function(self,...) actor_scans=actor_scans+1;return ruck(self,...) end
    for i=1,200 do t.frame(50) end
    npc.iterate_inventory,actor.iterate_ruck=walk,ruck
    assert(scans<=12 and actor_scans<=12,scans.."/"..actor_scans)
    for i=1,1000 do
        local id=30000+i
        npc.children[id],world.server[id],o[id]=nil,nil,nil
    end
    assert(not next(world.queue) and not t.tx.busy() and t.tx.using(829) and t.tx.using(lost))
    assert(not t.storage.open(803,o[803]:section()) and not g:Action_Drop(o[803],"actor_bag"))
    assert(not t.tx.using(818) and not t.tx.using(805))
    assert(store.sale().phase=="waiting" and funds==1000 and cash==2000)
    print("PASS #31 missing request remains reserved with unrelated inventory available",scans,actor_scans,"scans in 10 s")

    -- A stalled sale must coexist with the normal cargo journal and
    -- with a completely disjoint sale. Exercise real controls for both.
    local panels,trade_mode=g.CC,g.Item_On_Mode
    g.CC,g.Item_On_Mode=old,mode
    t.open()
    local main=t.a.inventory_tetris_state
    local view=t.popup(o[800])
    local kit=assert(t.lookup(805))
    assert(t.storage.transfer(t.a,main,view,kit,true,1,1,false,false))
    local concurrent={}
    t.fire("save_state",concurrent)
    local decoded=E.inventory_tetris_persistence.decode(concurrent.inventory_tetris_storage,{cargo=true})
    assert(decoded.job.kind=="cargo" and decoded.sales[1].items[lost])
    t.settle()
    assert(store.count(800)==1 and t.tx.using(lost))
    local cell=view.board.items[1]
    local x,y,where
    for _,grid in ipairs({false,true,"pocket"}) do
        x,y=E.inventory_tetris_layout.vacancy(main.board,cell,false,grid)
        if x then where=grid;break end
    end
    assert(x and y)
    assert(t.storage.transfer(t.a,main,view,cell,false,x,y,false,where))
    t.settle()
    t.hide()
    g.CC,g.Item_On_Mode=panels,trade_mode
    open()
    g:Action_Move(o[805],"actor_trade_bag")
    g:TMode_Sell()
    t.hide()
    assert(#world.queue==1 and #store.sales()==2)
    t.reload()
    world:flush()
    t.frame(250)
    assert(#store.sales()==1 and t.tx.using(lost) and not t.tx.using(805))
    assert(funds==1100 and cash==1900 and npc.children[805]==o[805])
    npc:transfer_item(o[805],actor)
    world:flush()
    funds,cash=1000,2000
    print("PASS #31 independent cargo and sale journals coexist across save and reload")

    -- Restore just the missing event, then withhold a reverse request.
    cash=0
    world.queue[1]=missing
    world:flush()
    t.frame(250)
    assert(#world.queue==3)
    local reverse=table.remove(world.queue)
    world:flush()
    t.reload()
    t.frame(60000)
    assert(store.sale().phase=="returning" and t.tx.using(reverse.item:id()))
    assert(not next(world.queue) and not t.tx.busy() and funds==1000 and store.count(829)==2)
    world.queue[1]=reverse
    cash=2000
    returned()
    print("PASS #31 missing reverse request survives reload, late receipt restores rotation, weight and IDs")

    packets()
    local legacy=t.reload()
    legacy.inventory_tetris_storage.version=6
    legacy.inventory_tetris_storage.sale_count=nil
    legacy.inventory_tetris_storage.sale=legacy.inventory_tetris_storage.sales[1]
    legacy.inventory_tetris_storage.sales=nil
    legacy.inventory_tetris_storage.sale.terms=nil
    restore(legacy)
    world:flush()
    t.frame(250)
    assert(#world.queue==3 and funds==1000)
    returned()
    print("PASS #31 pending dev.017 sale compensates without trusting an unverifiable quote")

    -- Reproduce the ordinary -> mixed race even when a third-party
    -- panel puts the ordinary ID back into the native offer on refresh.
    local payments,during=0,{}
    actor.give_money=function(self,n)
        payments=payments+1
        credit(self,n)
        t.fire("save_state",during)
        error("post-payment callback failed")
    end
    open()
    g:Action_Move(o[805],"actor_trade_bag")
    assert(offer.indx_id[805])
    g:TMode_Sell()
    assert(#world.queue==1 and funds==1000 and store.sale().items[805])
    g:TMode_RefreshInventories()
    if not offer.indx_id[805] then offer:AddItem(o[805]) end
    assert(g:TMode_Sell()==false)
    offer:AddItem(o[804])
    assert(g:TMode_Sell()==false and #world.queue==1 and funds==1000)
    offer:Reinit({})
    t.hide()
    t.reload()
    world:flush()
    t.frame(250)
    local paid=t.reload()
    t.frame(250)
    assert(not store.sale() and payments==1 and funds==1100 and cash==1900 and npc.children[805]==o[805])
    restore(during)
    t.frame(60000)
    t.reload()
    t.frame(60000)
    assert(store.sale().phase=="paying" and store.sale().payment.actor==1000 and not t.tx.busy())
    assert(t.tx.using(805) and not t.tx.using(803) and payments==1 and funds==1100 and cash==1900)
    restore(paid)
    actor.give_money=credit
    npc:transfer_item(o[805],actor)
    world:flush()
    funds,cash=1000,2000
    placement()
    print("PASS #31 ordinary repeat and mixed duplicate blocked across refresh and reload, one verified native payment")

    open()
    for _,id in ipairs({805,806}) do g:Action_Move(o[id],"actor_trade_bag") end
    assert(offer.indx_id[805] and offer.indx_id[805]==offer.indx_id[806])
    g:TMode_Sell()
    t.hide()
    assert(#world.queue==2 and funds==1000)
    world:deliver()
    t.frame(250)
    assert(funds==1000 and cash==2000)
    t.reload()
    world:flush()
    t.frame(250)
    assert(funds==1200 and cash==1800 and not store.sale())
    for _,id in ipairs({805,806}) do
        assert(npc.children[id]==o[id])
        npc:transfer_item(o[id],actor)
    end
    world:flush()
    funds,cash=1000,2000
    placement()
    print("PASS #31 ordinary native stack waits for every receipt, interrupted payment never replays")

    open()
    deep()
    drag(804)
    E.inventory_tetris_window.close(s)
    g:Action_Move(o[805],"actor_trade_bag")
    g:TMode_Sell()
    assert(#world.queue==2)
    t.hide()
    cash=0
    world:flush()
    t.frame(250)
    world:flush()
    local belt=actor.is_on_belt
    actor.is_on_belt=function(self,obj) return obj==o[805] or belt and belt(self,obj) end
    t.reload()
    cash=2000
    returned()
    actor.is_on_belt=belt
    assert(o[805]:parent()==actor and store.count(812)==1)
    print("PASS #31 auto-equipped actor receipt completes mixed rollback")

    open()
    root(803)
    enter(829)
    drag(826)
    g:TMode_Sell()
    assert(#world.queue==3)
    t.hide()
    local first=world:deliver()
    t.frame(250)
    assert(math.abs(t.mass()+first:weight()-before)<.0001 and funds==1000)
    cash=0
    world:flush()
    t.frame(250)
    assert(#world.queue==3 and funds==1000)
    t.reload()
    t.frame(60000)
    assert(#world.queue==3 and funds==1000)
    world:flush()
    t.frame(250)
    placement()
    assert(not t.tx.busy())
    cash=2000
    print("PASS #31 full grid, equipped, reserved and loaded guards, funds lost during dispatch, interrupted stack return")
    open()
    deep()
    double(804)
    E.inventory_tetris_window.close(s)
    root(803)
    enter(829)
    drag(826,nil,true)
    assert(not offer.indx_id[827] and not offer.indx_id[828])
    E.inventory_tetris_window.close(s)
    root(818)
    sweep(813)
    assert(g:Cond_Move(o[805],"actor_trade_bag",nil,"actor_trade"))
    g:Action_Move(o[805],"actor_trade_bag")
    g:TMode_UpdatePrice(g.player_trade_price,g.player_trade_sell,"actor_trade")
    assert(price=="400 RU",price)
    g:TMode_Sell()
    assert(store.sale() and #world.queue==4 and funds==1000)
    g:TMode_Sell()
    assert(#world.queue==4)
    g.CC.npc_trade:AddItem(o[804])
    assert(g:TMode_Buy()==false and #world.queue==4)
    g.CC.npc_trade:Reinit({})
    t.hide()
    world:deliver(2)
    t.frame(60000)
    assert(#world.queue==3 and funds==1000 and store.sale())
    local save=t.reload()
    assert(save.inventory_tetris_storage.version==7 and #world.queue==3)
    local bad=save.inventory_tetris_storage
    bad.sales[1].items[804].path[2].key=0
    assert(not pcall(E.inventory_tetris_persistence.decode,bad,{}))
    world:flush()
    local actual=world.server[805]
    actual.parent_id=actor:id()
    t.frame(250)
    assert(store.sale() and funds==1000 and not next(world.queue))
    actual.parent_id=npc:id()
    t.frame(200)
    assert(not t.tx.busy() and funds==1400 and cash==1600)
    t.reload();t.frame(500)
    local sold=0
    for _,id in ipairs({805,813,804,826}) do
        assert(npc.children[id]==o[id])
        sold=sold+o[id]:weight()
    end
    assert(funds==1400 and math.abs(t.mass()+sold-before)<.0001)
    assert(o[804]:condition()==1 and o[826]:ammo_get_count()==15 and #t.mb.get_data(813).loaded==3)
    assert(store.count(829)==2 and store.count(812)==0 and store.count(818)==1)
    print("PASS #31 mixed deep cargo, selected packet, magazine and native item, delayed receipts, reload, mass and one payment")
    open()
    root(803)
    enter(829)
    drag(827)
    assert(offer.indx_id[828] and price=="130 RU")
    g:TMode_Sell()
    t.hide()
    world:flush()
    t.frame(250)
    assert(not t.tx.busy() and funds==1530 and cash==1470 and store.count(829)==0)
    for id=827,828 do assert(npc.children[id]==o[id]);sold=sold+o[id]:weight() end
    assert(math.abs(t.mass()+sold-before)<.0001)
    print("PASS #31 complete rotated stack sale and exact money, item counts and weight")
    actor.money=nil
    actor.give_money,npc.money,npc.give_money=nil,nil,nil
    npc.alive,g.CC,g.mode,g.Item_On_Mode,g.CheckItem=alive,old,"inventory",mode,check
    E.itms_manager.play_item_sound=sound
    g.message_box,g.player_trade_price,g.player_trade_sell,g.update_info=nil,nil,nil,nil
end
