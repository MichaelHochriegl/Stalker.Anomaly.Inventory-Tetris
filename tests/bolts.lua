-- Within the full trade fixture. Keep world.server for event delivery,
-- but reproduce the missing ALife records seen by the actual scripts.
return function(t,open,offer,packed,money)
    local E,g,a,npc,w,o=t.E,t.gui,t.actor,t.body,t.world,t.objs
    local store=t.store
    local sim,bolt,each,all=E.alife_object,E.IsBolt,a.inventory_for_each,a.iterate_inventory
    local save=E.itms_manager.save_state
    local b,c,shell=15001,15002,15003
    E.IsBolt=function(obj) return obj.throwable end
    E.alife_object=function(id)
        if not (o[id] and o[id].throwable) then return sim(id) end
    end
    function a:inventory_for_each(fn)
        self:iterate_ruck(function(_,obj) if obj~=t.slots[6] then fn(obj) end end)
    end
    a.iterate_inventory=a.iterate_ruck
    local function spawn(id,sec)
        local item=t.obj(id,sec,.01)
        item.throwable=true
        w:spawn(item)
    end
    local function erase(id)
        if o[id]:parent()==a then w:drop(o[id]) else npc.children[id]=nil end
        w.server[id],o[id]=nil,nil
    end
    spawn(b,"bolt")
    spawn(c,"bolt")
    spawn(shell,"bolt_bullet")
    local function balances(n)
        local x,y=money()
        assert(x==1000+n and y==2000-n,x.."/"..y)
    end
    local function add(...)
        for _,id in ipairs({...}) do
            g:Action_Move(o[id],"actor_trade_bag")
            assert(offer.indx_id[id],id)
        end
    end
    local function sell(n)
        g:TMode_Sell()
        assert(#w.queue==n,#w.queue)
        g:TMode_Sell()
        assert(#w.queue==n)
        t.hide()
    end
    local function state(n,m,first)
        local data={}
        if first then save(data) end
        t.fire("save_state",data)
        if not first then save(data) end
        assert((data.bolts.bolt or 0)==n and (data.bolts.bolt_bullet or 0)==m)
        return data
    end
    local function deliver(id)
        for i,event in ipairs(w.queue) do
            if event.item:id()==id then return w:deliver(i) end
        end
        error("no event for "..id)
    end
    local function reset()
        for _,id in ipairs({b,c,shell,805}) do
            if o[id]:parent()==npc then npc:transfer_item(o[id],a) end
        end
        w:flush()
        money(1000,2000)
        assert(not store.sale())
    end

    -- Use GAMMA's double-click handler, including Ctrl removal of the
    -- child before the head. All three native cells share one quote.
    open()
    packed()
    local player=g.CC.actor_trade_bag
    local board=player.inventory_tetris_state.board
    local it=board.bolts.cells[1][1]
    assert(it.bolt and #it.ids==2 and player.indx_id[b]==player.indx_id[c])
    local head=it.ids[1]
    g.holding_ctrl=false
    g:On_CC_Mouse1_DB("actor_trade_bag",it.index)
    assert(offer.indx_id[head] and not offer.indx_id[it.ids[2]])
    g:Action_Move(head,"actor_trade")
    g.update_info=nil
    player:Update()
    it=player.inventory_tetris_state.board.bolts.cells[1][1]
    g.holding_ctrl=true
    g:On_CC_Mouse1_DB("actor_trade_bag",it.index)
    g.holding_ctrl=false
    assert(offer.indx_id[b] and offer.indx_id[c] and offer.indx_id[804])
    add(shell,805)
    money(1000,2000)
    sell(5)
    w:flush()
    money(1000,0)
    t.frame(250)
    assert(#w.queue==5)
    w:flush()
    money(1000,2000)
    t.frame(250)
    assert(not store.sale() and store.count(812)==1)
    balances(0)
    print("PASS #39 native single and Ctrl stack offers mixed with packed and loose goods, full rollback")

    do
        for id=15501,15523 do spawn(id,"bolt") end
        local baseline,locker=state(25,1),o[804]:parent()
        money(1000,10000)
        open()
        packed()
        local stack=player.inventory_tetris_state.board.bolts.cells[1][1]
        assert(#stack.ids==25)
        g.holding_ctrl=true
        g:On_CC_Mouse1_DB("actor_trade_bag",stack.index)
        g.holding_ctrl=false
        add(805)
        sell(27)
        deliver(804)
        deliver(b)
        t.frame(250)
        assert(money()==1000)
        state(25,1)
        w:flush()
        t.frame(5000)
        t.frame(5000)
        local balance,cash=money()
        assert(balance==3700 and cash==7300 and not store.sale())
        state(0,1)
        for id=15501,15523 do
            assert(npc.children[id]==o[id])
            erase(id)
        end
        npc:transfer_item(o[804],locker)
        reset()
        t.fire("load_state",baseline)
        t.fire("actor_on_first_update")
        assert(store.count(812)==1)
        print("PASS #39 full 25-bolt Ctrl stack plus packed and loose goods, partial save and one payment")
    end

    open()
    add(b,805)
    t.veto(b)
    assert(g:TMode_Sell()==false)
    t.veto(nil)
    E.itms_manager.save_state=nil
    assert(g:TMode_Sell()==false)
    E.itms_manager.save_state=save
    local lookup=E.alife_object
    E.alife_object=function(id) if id~=805 then return lookup(id) end end
    assert(g:TMode_Sell()==false)
    E.alife_object=lookup
    assert(not store.sale() and not next(w.queue))
    offer:Reinit({})
    t.hide()
    -- The spawn registry identifies the bolt even when the level lookup,
    -- actor inventory and NPC inventory each supply a different handle.
    local registry,resolve,transfer=E.gameobjects_registry,E.level.object_by_id,a.transfer_item
    E.gameobjects_registry=o
    E.level.object_by_id=function(id)
        local obj=resolve(id)
        if obj and id==b then return setmetatable({},{__index=obj}) end
        return obj
    end
    a.transfer_item=function(self,obj,to)
        assert(obj:id()==b)
        transfer(self,o[b],to)
    end
    open()
    add(b)
    sell(1)
    assert(not state(2,1).inventory_tetris_storage.sales)
    t.frame(60000)
    balances(0)
    local item=w:deliver()
    local fake=setmetatable({},{__index=item})
    o[b],npc.children[b]=fake,fake
    t.frame(5000)
    balances(0)
    o[b],npc.children[b]=item,item
    a.iterate_inventory=function(self,fn) fn(self,item) end
    t.frame(5000)
    balances(0)
    a.iterate_inventory=a.iterate_ruck
    npc.children[b]=nil
    t.frame(5000)
    balances(0)
    local trader=o[npc:id()]
    o[npc:id()],o[b]=nil,nil
    t.frame(5000)
    state(2,1)
    balances(0)
    o[npc:id()],o[b]=trader,item
    npc.children[b]=item
    state(2,1,true)
    t.frame(5000)
    balances(100)
    assert(npc.children[b]==item and not store.sale())
    E.gameobjects_registry,E.level.object_by_id,a.transfer_item=registry,resolve,transfer
    local paid=state(1,1)
    t.fire("load_state",paid)
    t.fire("actor_on_first_update")
    t.frame(5000)
    balances(100)
    reset()
    print("PASS #41 single bolt, native veto, unsafe save handler, stale ID, contradictory receipts, one payment")

    open()
    add(b,c,shell,805)
    assert(offer.indx_id[b]==offer.indx_id[c])
    sell(4)
    deliver(c);deliver(805);deliver(shell)
    t.frame(5000)
    balances(0)
    local partial=state(2,1)
    local j=partial.inventory_tetris_storage.sales[1]
    assert(j.phase=="returning" and j.items[805] and j.terms.count==1 and j.terms.cancelled)
    assert(not j.items[b] and not j.terms.members[c] and not j.terms.members[shell])
    assert(store.sale().terms.count==4 and store.sale().phase=="waiting")
    w:flush()
    t.frame(5000)
    balances(400)
    state(0,0)
    for _,id in ipairs({b,c,shell,805}) do assert(npc.children[id]==o[id]) end
    reset()
    print("PASS #41 native stacked bolts, empty cartridge and ordinary item settle together after last delivery")

    local baseline=state(2,1)
    local locker=o[804]:parent()
    local profile,unclamped=npc.profile_name,npc.give_money
    npc.profile_name=function() return "fixture_sidorovich" end
    t.fire("on_specific_character_init",npc:profile_name(),{money_infinitive=true})
    npc.give_money=function() end
    open()
    packed()
    add(b,805)
    sell(3)
    deliver(805);deliver(b)
    t.frame(250)
    balances(0)
    deliver(804)
    t.frame(250)
    t.frame(5000)
    local balance,cash=money()
    assert(balance==1300 and cash==2000 and not store.sale() and store.count(812)==0)
    for _,id in ipairs({804,b,805}) do assert(npc.children[id]==o[id]) end
    state(1,1)
    npc.profile_name,npc.give_money=profile,unclamped
    npc:transfer_item(o[804],locker)
    reset()
    t.fire("load_state",baseline)
    t.fire("actor_on_first_update")
    assert(store.count(812)==1)
    print("PASS #41 unlimited trader pays once for bolt, loose item and delayed deep locker delivery")

    -- Simulate a nested save before debit, before credit and just after
    -- credit. A second load may neither pay a reduced offer nor refund
    -- throwables for an already credited transaction.
    local credit,debit=a.give_money,npc.give_money
    local before,during,after
    npc.give_money=function(self,n)
        before=state(2,1,true)
        return debit(self,n)
    end
    a.give_money=function(self,n)
        during=state(2,1)
        credit(self,n)
        after=state(1,1,true)
    end
    open()
    add(b,805)
    sell(2)
    w:flush()
    t.frame(250)
    a.give_money,npc.give_money=credit,debit
    balances(200)
    assert(before and during and after and not store.sale())
    for _,data in ipairs({before,during,after}) do
        local journal=data.inventory_tetris_storage.sales[1]
        assert(journal.phase==(data==after and "paying" or "returning"))
        assert(journal.items[805] and not journal.items[b] and journal.terms.cancelled)
        journal.phase="waiting"
        assert(not E.inventory_tetris_persistence.authorized(journal))
        journal.phase=data==after and "paying" or "returning"
    end
    local settled=state(1,1)
    t.fire("load_state",after)
    t.fire("actor_on_first_update")
    t.frame(5000)
    assert(store.sale().phase=="paying" and not t.tx.using(b) and not next(w.queue))
    balances(200)
    t.fire("load_state",settled)
    t.fire("actor_on_first_update")
    reset()
    print("PASS #41 nested saves before and after credit, no double credit or return of paid bolts")

    open()
    packed()
    add(b,shell)
    sell(3)
    w:flush()
    money(1000,0)
    t.frame(250)
    assert(#w.queue==3)
    money(1000,2000)
    deliver(b)
    t.slots[6]=o[b]
    assert(state(1,1).bolt_slot=="bolt")
    t.slots[6]=nil
    state(2,1)
    w:flush()
    t.frame(5000)
    balances(0)
    assert(not store.sale() and store.count(812)==1)
    assert(o[b]:parent()==a and o[shell]:parent()==a)
    print("PASS #41 lost funds return original bolts and packed item, equipped return counted once")

    open()
    packed()
    add(b,c,shell,805)
    sell(5)
    deliver(804);deliver(805);deliver(b);deliver(shell)
    t.frame(250)
    assert(store.count(812)==0 and #w.queue==1)
    local interrupted=state(2,1,true)
    state(2,1)
    balances(0)
    -- X-Ray discards both the pending bolt event and all three objects.
    -- Run GAMMA's installed actor_on_first_update with new identities.
    assert(table.remove(w.queue).item==o[c])
    for _,id in ipairs({b,c,shell}) do erase(id) end
    t.fire("load_state",interrupted)
    assert(not store.blocked(),store.blocked())
    assert(not t.tx.using(b) and not t.tx.using(c) and not t.tx.using(shell))
    local native=getfenv(E.itms_manager.actor_on_first_update)
    local count=0
    native.alife=function() return {} end
    native.GetItemList=function() return {} end
    native.has_alife_info=function() return true end
    native.alife_storage_manager={get_state=function() return interrupted end}
    native.alife_create_item=function(sec,owner)
        assert(owner==a)
        count=count+1
        spawn(15100+count,sec)
    end
    E.itms_manager.actor_on_first_update()
    assert(count==3)
    t.fire("actor_on_first_update")
    t.frame(250)
    assert(#w.queue==2)
    w:flush()
    t.frame(5000)
    balances(0)
    assert(not store.sale() and store.record(812).items[804] and o[805]:parent()==a)
    assert(not state(2,1).inventory_tetris_storage.sales)
    for i=1,count do erase(15100+i) end
    E.alife_object,E.IsBolt,a.inventory_for_each,a.iterate_inventory=sim,bolt,each,all
    print("PASS #41 reload mid-offer restores native bolt totals with new IDs, unwinds both stamped owners once")
end
