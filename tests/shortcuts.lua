-- Exercise real dialog key edges and the asynchronous storage journal.
return function(t)
    local E,gui,a,store,key=t.E,t.gui,t.a,t.store,t.key
    local function state() return a.inventory_tetris_state end
    local function aim(id)
        local it=assert(t.lookup(id))
        t.hover(it.x,it.y,E.inventory_tetris_layout.location(it))
        return it
    end
    local function click(...)
        local mods={...}
        for _,k in ipairs(mods) do key(k,true) end
        key(1,true)
        key(1,false)
        for i=#mods,1,-1 do key(mods[i],false) end
        assert(not state().quick_press and not state().drag and not gui.item_in_hold)
        t.frame()
    end
    local function popup(id,y)
        local v=t.popup(t.objs[id])
        local w=state().window
        w.x,w.y=715,y or 10
        assert(w.view==v and w.board)
        return w
    end
    local function point(w,id)
        for _,it in ipairs(w.board.items) do
            for _,member in ipairs(it.ids) do
                if member==id then
                    t.cursor(false,w.x+w.left+(it.x-.5)*w.dx,w.y+w.top+(it.y-.5)*w.dy)
                    return it
                end
            end
        end
        error("missing window item "..id)
    end
    local function guarded(id)
        local o=t.objs[id]
        assert(store.guarded(id,"quick") and store.guarded(id,"overflow") and store.guarded(id,"automatic"))
        assert(gui:Action_Drop(o,"actor_bag")==false)
        assert(gui:Action_Drop_All(o,"actor_bag")==false)
        local old=gui.mode
        gui.mode="trade"
        local offer=gui.CC.actor_trade
        gui.CC.actor_trade={indx_id={[id]=1}}
        assert(gui:TMode_Sell()==false and gui:Action_Donate(o)==false)
        gui.CC.actor_trade=offer
        assert(gui:Action_Move(o,"actor_trade_bag")==false and gui:Cond_Move(o,"actor_bag")==false)
        gui.mode=old
        assert(not t.tx.busy() and #t.world.queue==0)
    end
    t.open()
    local stack=aim(822)
    local n=#stack.ids
    assert(n>1)
    click(8,56)
    assert(store.pinned(822))
    for _,id in ipairs(stack.ids) do assert(store.pinned(id)) end
    assert(aim(822).fixed and state().locks[t.lookup(822).ci].label.text=="L")
    guarded(822)
    local excess={rig=state().board.rig,rows=state().board.rows,items={{sec=stack.sec,ids=stack.ids,excess=true}}}
    assert(#E.inventory_tetris_ground.prepare(a,excess,false).drop==0)
    click(9)
    assert(not t.lookup(822).rig)
    local w=popup(800)
    aim(822)
    click(56)
    assert(not t.tx.busy() and not store.record(800))
    assert(t.storage.transfer(a,state(),w.view,t.lookup(822),true,1,1,false,false))
    t.settle()
    assert(store.count(800)==n and point(w,822).fixed)
    guarded(800)
    assert(store.lock_marker(t.lookup(800))=="L*")
    click(56)
    assert(not t.tx.busy() and store.count(800)==n)
    t.hide()
    t.reload()
    t.open()
    guarded(800)
    w=popup(800)
    point(w,822)
    click(56,8)
    assert(not store.pinned(822) and not store.guarded(800,"drop") and not point(w,822).fixed)
    click(56)
    t.settle()
    assert(t.lookup(822) and not store.record(800))
    print("PASS lock, manual stow, nested sell/drop/quick guards, reload, window unlock and focused withdrawal")
    aim(822)
    key(56,true);key(1,true);key(56,false);key(1,false)
    assert(not t.tx.busy() and not state().quick_press)
    local cfg=E.inventory_tetris_profiles.quick_config()
    cfg.player_quantity="one"
    local one=aim(822).ids[1]
    click(184)
    t.settle()
    assert(store.count(800)==1 and store.record(800).items[one])
    cfg.player_quantity="stack"
    local other
    for _,id in ipairs(stack.ids) do if id~=one then other=id end end
    aim(other)
    click(56)
    t.settle()
    local together=point(w,one)
    assert(store.count(800)==n and #together.ids==n)
    cfg.use_shift_withdrawal=true
    click(56)
    t.settle()
    cfg.use_shift_withdrawal=false
    assert(store.count(800)==n-1)
    aim(together.ids[1])
    click(56)
    t.settle()
    assert(store.count(800)==n)
    local second=popup(814,370)
    cfg.between_windows=false
    point(w,822)
    click(56)
    assert(not t.tx.busy() and store.count(800)==n and not store.record(814))
    cfg.between_windows=true
    point(w,822)
    key(56,true);key(1,true)
    assert(state().quick_press)
    state().window=w
    key(1,false);key(56,false)
    assert(not t.tx.busy() and store.count(800)==n)
    state().window=second
    point(w,822)
    click(56)
    t.settle()
    assert(state().window==second and store.count(814)==n and not store.record(800))
    assert(not t.lookup(822))
    print("PASS changed chord cancels, Alt-click to focused case and direct transfer from a background window")
    t.loot(t.stash)
    popup(800)
    local src=gui.CC.npc_bag
    local ci=src.cell[src.indx_id[804]]
    local id=ci.ID
    local function loose()
        t.cursor(true,src.st.ox+ci.cell.x+4,src.st.oy+ci.cell.y+4)
        src:Update()
        click(56)
    end
    t.hidden(id);loose()
    assert(not t.tx.busy() and t.stash.children[id])
    t.hidden(nil);loose()
    assert(t.tx.busy() and #t.world.queue==1)
    for i=1,20 do
        t.world:flush()
        t.refresh()
        if not t.tx.busy() then break end
    end
    assert(store.record(800).items[id] and store.intact(store.record(800)) and store.count(800)==1)
    assert(t.notifications[id]==1 and not t.stash.children[id])
    t.hide()
    print("PASS Alt-click loot checks reveal and sends one physical object through the verified receipt")
    t.actor:transfer_item(t.objs[821],t.stash)
    t.world:flush()
    t.loot(t.stash)
    gui:IT_Open(821,"npc_bag")
    local remote=assert(state().window)
    remote.x,remote.y=715,10
    ci=src.cell[src.indx_id[id==804 and 805 or 804]]
    id=ci.ID
    cfg.from_loot=false
    loose()
    assert(not t.tx.busy() and t.stash.children[id])
    cfg.from_loot=true
    loose()
    assert(t.tx.busy())
    for i=1,20 do
        for _,e in ipairs(t.world.queue) do assert(e.to~=t.actor and e.from~=t.actor) end
        t.world:flush()
        t.refresh()
        if not t.tx.busy() then break end
    end
    assert(store.record(821).items[id] and t.stash.children[821] and not t.notifications[id])
    t.hide()
    print("PASS same-stash Alt-click honors the loot switch and never transfers to the actor")
    local item={ids={807},sec="tool"}
    assert(store.toggle_lock(item))
    t.loot(t.stash)
    gui:On_CC_Mouse1_DB("npc_bag",src.indx_id[807])
    assert(#t.world.queue==0)
    gui:Action_Move_All(t.objs[807],"npc_bag")
    assert(#t.world.queue==0)
    gui:LMode_TakeAll()
    t.world:flush()
    assert(t.stash.children[807] and t.objs[807]:parent()==t.stash)
    t.refresh()
    gui:Action_Move(t.objs[807],"npc_bag")
    t.world:flush()
    t.refresh()
    assert(t.objs[807]:parent()==t.actor and store.pinned(807))
    gui:LMode_PutAll()
    t.world:flush()
    assert(t.objs[807]:parent()==t.actor)
    t.hide()
    local stamp=t.world.locks[807]
    t.world.locks[807]=nil
    assert(not store.pinned(807))
    t.world.locks[807]=stamp
    assert(store.pinned(807))
    print("PASS Take All, Move All, deliberate manual recovery, overflow and recycled ID guards")
end
