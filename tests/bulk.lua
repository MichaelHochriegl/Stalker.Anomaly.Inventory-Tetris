-- Real dialog gestures, asynchronous owner changes and independent saves.
return function(t)
    local E,key,store,tx,world=t.E,t.key,t.store,t.tx,t.world
    local function state() return t.a.inventory_tetris_state end
    local function point(w,x,y)
        t.cursor(false,w.x+w.left+(x-.5)*w.dx,w.y+w.top+(y-.5)*w.dy)
    end
    local function open(id,y)
        t.popup(t.objs[id])
        local w=state().window
        w.x,w.y=715,y or 10
        return w
    end
    local function aim(id)
        local it=assert(t.lookup(id),id)
        t.hover(it.x,it.y,E.inventory_tetris_layout.location(it))
    end
    local function click(k)
        key(k,true);key(1,true);key(1,false);key(k,false)
    end
    local function select()
        for id=822,823 do aim(id);click(26) end
        local n=0
        for _ in pairs(assert(state().selection).chosen) do n=n+1 end
        assert(n==2)
    end
    local function drag(w,x,y)
        key(1,true);assert(state().select_drag)
        point(w,x,y);key(1,false)
    end
    local function window(w)
        point(w,1,1);click(26)
        point(w,2,1);click(26)
        point(w,1,1)
    end
    local function loose(id)
        local src=t.gui.CC.npc_bag
        src:Update()
        local ci=assert(src.cell[src.indx_id[id]])
        t.cursor(true,src.st.ox+ci.cell.x+4,src.st.oy+ci.cell.y+4)
        src:Update()
        local actual=E.inventory_tetris_window.selection_panel(t.gui)
        assert(actual and actual==ci,("aim #%d got %s at %s %s"):format(id,tostring(actual and actual.ID),ci.cell.x,ci.cell.y))
    end
    local function flush()
        for i=1,16 do
            world:flush();t.refresh()
            if not tx.busy() then return end
        end
        error(tx.status())
    end
    assert(E.inventory_tetris_equipment.wear(t.objs[802]))
    t.open()
    select();aim(822);click(E.DIK_keys.DIK_LSHIFT)
    assert(not state().selection and t.lookup(822).rig and t.lookup(823).rig)
    select();aim(822);click(E.DIK_keys.DIK_LSHIFT)
    assert(not state().selection and not t.lookup(822).rig and not t.lookup(823).rig)
    local w=open(800)
    select();aim(822)
    local policy=w.board.policy
    local max=policy.max_weight
    policy.max_weight=.3 -- each fits alone, combined mass is .4
    click(56)
    assert(state().selection and not tx.busy() and not store.record(800))
    policy.max_weight=max
    click(56)
    assert(tx.busy() and not state().selection,tx.status())
    t.settle()
    assert(store.count(800)==2)
    local r=store.record(800)
    assert(r.items[822].x==1 and r.items[823].x==2 and store.intact(r))
    local other=open(814,380)
    window(w);drag(other,1,1)
    assert(tx.busy(),tx.status())
    -- A new limit after mouse-up must reject the entire queued batch.
    policy.max_weight=.3
    t.frame()
    assert(not tx.busy() and not next(world.queue) and store.count(800)==2)
    policy.max_weight=max
    t.frame()
    window(w);drag(other,1,1)
    assert(tx.busy(),tx.status())
    t.frame()
    assert(#world.queue==2,tx.status())
    world:deliver()
    t.hide()
    local original=t.reload()
    local saved=original.inventory_tetris_storage
    assert(saved.version==8 and tx.busy(),tx.status())
    -- Invalid receipt data must suspend storage without replaying it.
    local bad={}
    t.fire("save_state",bad)
    bad.inventory_tetris_storage.job.issued[807]=true
    t.fire("load_state",bad)
    assert(store.blocked() and #world.queue==1)
    t.fire("load_state",original)
    t.fire("actor_on_first_update")
    assert(tx.busy() and not store.blocked())
    local locker=store.record(814).box
    t.objs[locker]=nil
    t.frame()
    assert(#world.queue==1 and tx.busy())
    t.objs[locker]=world.boxes[locker]
    t.frame();assert(#world.queue==2)
    world:deliver(2)
    t.frame(30000)
    assert(tx.busy() and #world.queue==1)
    t.reload();t.frame()
    assert(#world.queue==1 and tx.busy(),tx.status())
    t.settle()
    assert(store.count(800)==2 and store.count(814)==0)
    t.open()
    w=open(800);other=open(814,380)
    window(w);click(56)
    assert(tx.busy())
    t.settle()
    assert(store.count(814)==2 and store.count(800)==0)
    window(other);key(1,true);t.hover(1,6,false);key(1,false)
    assert(tx.busy(),tx.status())
    t.settle()
    assert(t.lookup(822).x==1 and t.lookup(823).x==2 and t.lookup(822).y==6)
    print("PASS multi-selection direct windows, partial delivery, timeout, repeated reload, quick and positional withdrawal")

    -- A selected parent cannot go into its open child. The browser
    -- reserves both shells, including a parent behind a separate view.
    t.hide();t.open()
    local pack=open(803)
    assert(t.storage.transfer(t.a,state(),pack.view,t.lookup(800),true,1,1,false,false))
    t.settle()
    local child=assert(t.storage.enter(pack.view,pack.board.items[1],true))
    assert(t.storage.locked(803) and t.storage.locked(800))
    aim(803);click(26)
    assert(not state().selection and not tx.busy())
    t.storage.close(child)
    t.hide();t.open()
    pack=open(803)
    point(pack,1,1);click(26);click(56)
    t.settle()
    assert(t.lookup(800) and store.count(803)==0)
    t.loot(t.stash)
    select();aim(822);key(1,true);t.cursor(true,20,20)
    t.veto(823);key(1,false);t.veto(nil)
    assert(not tx.busy() and #world.queue==0 and state().selection)
    aim(822);key(1,true);t.cursor(true,20,20);key(1,false)
    assert(tx.busy() and #world.queue==2,tx.status())
    world:deliver()
    t.hide();t.reload();t.frame()
    assert(tx.busy() and #world.queue==2,tx.status())
    t.settle()
    assert(t.objs[822]:parent()==t.actor and t.objs[823]:parent()==t.actor)
    t.loot(t.stash)
    select();aim(822);key(1,true);t.cursor(true,20,20);key(1,false)
    flush()
    assert(t.stash.children[822] and t.stash.children[823])
    loose(804);click(26);loose(807);click(26)
    local q=assert(state().selection)
    assert(q.loose and state().active_selection[2].shown)
    loose(807);key(1,true);t.hover(1,6,false)
    t.hidden(804);key(1,false);t.hidden(nil)
    assert(not tx.busy() and #world.queue==0)
    loose(804);click(26);loose(807);click(26)
    loose(807);key(1,true);t.hover(1,6,false);key(1,false)
    assert(tx.busy() and #world.queue>=2,tx.status())
    flush()
    assert(t.lookup(804) and t.lookup(807) and t.notifications[804]==1 and t.notifications[807]==1)
    t.hide()
    print("PASS multi-selection native stash, per-member veto, hidden loot, whole stacks and native callbacks")

    -- Pack and unpack at the same stash without actor transit. The two
    -- native items use different sections and child bindings.
    t.actor:transfer_item(t.objs[803],t.stash)
    t.actor:transfer_item(t.objs[807],t.stash)
    world:flush()
    t.loot(t.stash)
    t.gui:IT_Open(803,"npc_bag")
    w=state().window
    w.x,w.y=715,10
    loose(822);click(26);loose(807);click(26);click(56)
    assert(tx.busy(),tx.status())
    t.frame()
    for _,e in ipairs(world.queue) do assert(e.from==t.stash and e.to~=t.actor) end
    flush()
    r=assert(store.record(803))
    assert(r.items[807] and r.items[822])
    for _,it in ipairs(w.board.items) do point(w,it.x,it.y);click(26) end
    key(1,true);t.cursor(true,20,20);key(1,false)
    assert(tx.busy(),tx.status())
    flush()
    assert(t.stash.children[807] and t.stash.children[822] and store.count(803)==0)
    t.hide()
    t.stash:transfer_item(t.objs[803],t.actor)
    t.stash:transfer_item(t.objs[807],t.actor)
    world:flush()
    print("PASS multi-selection mixed same-stash packing and unpacking without actor transit")

    -- A pickup into carried storage is two distinct requests per ID.
    -- Interrupted private delivery must undo both legs in reverse order.
    t.loot(t.body)
    w=open(803)
    loose(808);click(26);loose(809);click(26);click(56)
    assert(tx.busy() and #world.queue==2,tx.status())
    world:flush();t.refresh();t.frame()
    assert(#world.queue==2,tx.status())
    world:deliver()
    t.hide();t.reload();t.settle()
    for id=808,809 do assert(t.body.children[id]==t.objs[id]) end
    t.loot(t.body)
    w=open(803)
    loose(808);click(26);loose(809);click(26);drag(w,1,1)
    assert(tx.busy(),tx.status())
    flush()
    r=assert(store.record(803))
    assert(r.items[808] and r.items[809] and store.intact(r))
    t.hide()
    print("PASS multi-selection corpse pickup into carried storage, two-leg reversal and original IDs")

    t.actor:transfer_item(t.objs[803],t.stash)
    world:flush()
    t.open();t.hide()
    t.fire("actor_on_item_use",t.qr)
    t.settle()
    local id=assert(t.marker())
    local public=world.boxes[id]
    assert(public.children[804] and public.children[807])
    t.loot(public)
    loose(804);click(26);loose(807);click(26)
    assert(state().selection and state().selection.loose)
    key(1,true);t.hover(1,1,true);key(1,false)
    assert(tx.busy() and #world.queue>=2,tx.status())
    flush()
    assert(t.marker()==id and not t.slots[13] and not public.children[804] and not public.children[807])
    t.hide()
    for _,obj in pairs(public.children) do public:transfer_item(obj,t.actor) end
    world:flush();t.frame(550);t.settle()
    assert(not t.marker() and t.slots[13]==t.pack and store.intact(store.record(803)))
    print("PASS multi-selection Quick Release partial pickup and exact pack reclaim")
end
