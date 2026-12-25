return function(t,actual,fit,aim)
    local E,w,a,store=t.E,t.world,t.a,t.store
    local gear,access,tx=E.inventory_tetris_equipment,E.inventory_tetris_access,t.tx
    local cfg=E.inventory_tetris_profiles.expansion_config()
    local function state() return a.inventory_tetris_state end
    local function window(id)
        for _,win in ipairs(state().windows) do
            if win.view.path[#win.view.path].id==id then return win end
        end
        error("window missing "..id)
    end
    local function on(win,side)
        local m=assert(win.mounts[side],side)
        t.cursor(false,win.x+m.x+6,win.y+m.y+6)
    end
    local function press(win,side)
        on(win,side)
        t.key(1,true)
        assert(win.drag and win.drag.mount and win.drag.mount.side==side)
    end
    local function drop(win,side)
        on(win,side)
        t.key(1,false)
        assert(tx.busy(),tx.status())
    end
    local function request(from,to)
        local ok,why=E.inventory_tetris_mounts.move(a,state(),from,to)
        assert(ok,why)
    end
    local function settle()
        t.settle();t.frame(300)
        assert(not tx.busy() and not store.blocked())
        actual()
    end
    local function rig(id,side)
        local r=store.record(id)
        local ref=r and E.inventory_tetris_pouches.mounts(r.items)[side]
        return {id=ref and ref.id,side=side,view=window(id).view}
    end
    local function reset()
        t.hide();t.reload();t.frame();t.settle();t.open()
        assert(not store.blocked())
        actual()
    end
    local function move_window(win,x)
        t.cursor(false,win.x+90,win.y+10)
        t.key(1,true)
        assert(win.moving)
        t.cursor(false,x+90,130)
        t.key(1,false)
    end
    local first=window(802)
    assert(first.mounts.left.id==835 and first.mounts.right.id==836)
    for _,flag in ipairs({"allow_stowed_mounts","allow_mount_swaps","allow_mount_transfers",
            "allow_loaded_removal","allow_loaded_attachment"}) do
        cfg[flag]=false
        assert(not E.inventory_tetris_mounts.move(a,state(),rig(802,"left"),rig(802,"right")))
        assert(not tx.busy() and not next(w.queue))
        cfg[flag]=true
    end
    press(first,"left");drop(first,"right");settle()
    assert(first.mounts.right.id==835 and first.mounts.left.id==836)
    assert(store.record(802).items[813].x==11 and store.record(802).items[822].x==9)
    assert(not t.carried[813] and store.pinned(813))
    on(first,"right");t.key(2,true);t.key(2,false)
    assert(tx.busy())
    settle()
    assert(store.record(835).items[813].x==1 and not store.record(802).items[813])
    local it=assert(t.lookup(835))
    local x,y=it.x,it.y
    t.start(it.x,it.y,false);drop(first,"left");settle()
    assert(first.mounts.left.id==835 and not store.record(835) and store.record(836).count==3)
    local returned=assert(t.lookup(836))
    assert(returned.x==x and returned.y==y and store.record(836).items[822].y==2)
    t.start(returned.x,returned.y,false);drop(first,"left");settle()
    assert(first.mounts.left.id==836 and store.record(835).items[813].x==1)
    it=assert(t.lookup(835))
    t.start(it.x,it.y,false);drop(first,"right");settle()
    assert(first.mounts.right.id==835 and not store.record(835))
    print("PASS open Smersh swap, detach, reattach, LTX gates and locked magazine")
    cfg.show_empty_mounts=false
    t.popup(t.objs[812])
    local second=window(812)
    assert(second.mounts.left.hidden)
    move_window(second,415)
    press(first,"right");t.frame()
    assert(not second.mounts.left.hidden)
    drop(second,"left");settle()
    cfg.show_empty_mounts=true
    assert(not store.record(802).items[835] and store.record(812).items[813].x==9)
    local function exchange()
        request(rig(802,"left"),rig(812,"left"))
    end
    -- Failure publishing the second owner must undo the first as well.
    local original=store.reconcile
    local n=0
    exchange()
    t.frame();w:flush()
    store.reconcile=function(...)
        n=n+1
        if n==2 then error("injected mount weight failure") end
        return original(...)
    end
    t.frame()
    store.reconcile=original
    assert(n==2 and tx.busy() and store.record(802).items[836] and store.record(812).items[835])
    t.hide();t.reload();t.frame();t.settle();t.open();actual()
    assert(not store.has_quarantine() and not store.blocked())
    t.popup(t.objs[802]);t.popup(t.objs[812])
    exchange()
    t.hide()
    local prepared=t.reload()
    assert(prepared.inventory_tetris_storage.job.phase=="prepare" and not next(w.queue))
    local corrupt=prepared.inventory_tetris_storage
    local ctx=corrupt.job.context
    local old=ctx.owners[802].key
    ctx.owners[802].key=old+1
    ctx.paths[1][1].key=ctx.owners[ctx.paths[1][1].id].key
    ctx.paths[2][1].key=ctx.owners[ctx.paths[2][1].id].key
    assert(not pcall(E.inventory_tetris_persistence.decode,corrupt,{mount=true}),"accepted rebound owner")
    ctx.owners[802].key=old
    for _,path in ipairs(ctx.paths) do path[1].key=ctx.owners[path[1].id].key end
    assert(pcall(E.inventory_tetris_persistence.decode,corrupt,{mount=true}))
    local p=ctx.moves[835].after
    p.mount_key=0
    assert(not pcall(E.inventory_tetris_persistence.decode,corrupt,{mount=true}),"accepted missing stamp")
    p.mount_key=ctx.moves[835].before.mount_key
    corrupt.job.context.moves[813].dst=65535
    assert(not pcall(E.inventory_tetris_persistence.decode,corrupt,{mount=true}),"accepted missing locker")
    t.frame();t.settle();t.open();actual()
    assert(store.record(802).items[836].mount=="left" and store.record(812).items[813].x==9)
    t.popup(t.objs[802]);t.popup(t.objs[812])
    exchange()
    t.hide();t.frame()
    assert(#w.queue==6)
    w:deliver(2);w:deliver(3)
    local save=t.reload()
    assert(save.inventory_tetris_storage.job.kind=="mount" and not store.blocked())
    t.frame()
    assert(#w.queue==6 and tx.busy())
    t.reload();t.frame()
    assert(#w.queue==6)
    w:flush();t.frame()
    assert(#w.queue==4)
    t.reload();t.frame()
    assert(#w.queue==4)
    t.settle();t.open();actual()
    assert(store.record(802).items[836].mount=="left" and store.record(812).items[813].x==9)
    t.popup(t.objs[802]);t.popup(t.objs[812])
    exchange();t.frame();w:flush()
    local loaded=t.mb.get_data(813).loaded
    local function waiting()
        t.frame()
        assert(tx.busy() and not next(w.queue) and store.record(812).items[813])
        assert(not store.record(802).items[813] and not t.carried[813])
    end
    t.mb.get_data(813).loaded={}
    waiting()
    t.mb.get_data(813).loaded={"ammo","ammo","other_ammo"}
    waiting()
    t.mb.get_data(813).loaded=loaded
    settle()
    print("PASS pouch commits wait for Priler round count and original order")
    assert(store.record(802).items[813].x==9 and store.record(812).items[823].x==9)
    reset()
    print("PASS two open rigs exchange loaded pouches and reverse interrupted, out-of-order receipts across three saves")
    fit("rig",812)
    t.popup(t.objs[802])
    local function swap()
        request(rig(802,"left"),{side="left"})
        settle()
    end
    local binder_room=t.mb.room_in_pouch
    t.mb.room_in_pouch=function()return false end
    swap()
    assert(gear.mounted(836) and not t.carried[813] and store.record(802).items[813])
    t.mb.room_in_pouch=binder_room
    swap()
    assert(gear.mounted(835) and access.ready_mag(t.objs[813]) and store.pinned(813))
    assert(store.record(802).items[836].mount=="left" and not access.accessible(t.objs[822]))
    reset()
    assert(access.ready_mag(t.objs[813]))
    t.popup(t.objs[802])
    -- Save after a partial handover out of the worn rig. Restore the
    -- original mount and binder flag before accepting another release.
    request({side="left",id=835},rig(802,"left"))
    t.hide();t.frame()
    assert(#w.queue==6 and not t.carried[813])
    w:deliver(2);w:deliver(1)
    t.reload();t.frame();t.settle();t.open();actual()
    assert(gear.mounted(835) and access.ready_mag(t.objs[813]) and store.pinned(813))
    t.popup(t.objs[802])
    aim("left");t.key(1,true);drop(window(802),"left");settle()
    assert(gear.mounted(836) and not t.carried[813] and not access.ready_mag(t.objs[813]))
    aim("left");t.key(1,true);drop(window(802),"right");settle()
    assert(not gear.mounted(836) and store.record(802).items[822].x==11)
    t.hide();t.open();fit("rig")
    reset()
    print("PASS worn-to-stored swap, Priler refusal compensation and worn-only access after reload")

    -- A stowed rig in an external owner is edited in place. The actor
    -- never receives either the loaded pouch or any of its descendants.
    local function external(npc)
        t.loot(npc)
        t.gui:InitProperties(t.objs[802],"npc_bag")
        t.menu.clicked=assert(t.menu.entries.st_it_open)
        t.U.UICellProperties.OnListItemDbClicked(t.menu)
        t.frame(300)
        return window(802)
    end
    for _,npc in ipairs({t.stash,t.body}) do
        t.hide()
        t.actor:transfer_item(t.objs[802],npc);w:flush()
        local win=external(npc)
        cfg.allow_external_mounts=false
        assert(not E.inventory_tetris_mounts.move(a,state(),rig(802,"left"),{public=win.view.path[1].source}))
        cfg.allow_external_mounts=true
        local target={public=win.view.path[1].source}
        t.veto(813)
        assert(not E.inventory_tetris_mounts.move(a,state(),rig(802,"left"),target))
        t.veto(nil)
        request(rig(802,"left"),target)
        t.hide();t.frame()
        assert(not tx.busy() and not next(w.queue) and store.record(802).items[835])
        win=external(npc)
        on(win,"left");t.key(2,true);t.key(2,false)
        assert(tx.busy())
        t.frame()
        assert(#w.queue==2)
        for _,e in ipairs(w.queue) do assert(e.to~=t.actor and e.from~=t.actor) end
        t.settle();t.refresh();t.frame(300)
        assert(npc.children[835] and not npc.children[813] and store.record(835).items[813].x==1)
        assert(not access.ready_mag(t.objs[813]) and store.pinned(813))
        -- Losing search visibility before dispatch cancels the entire
        -- handover without taking the public pouch through the actor.
        t.drag(835);on(win,"left");t.key(1,false)
        assert(tx.busy())
        t.hidden(835);t.frame();t.hidden(nil)
        assert(not tx.busy() and not next(w.queue) and npc.children[835] and store.record(835).items[813])
        t.refresh();t.frame(300)
        t.drag(835);on(win,"left");t.key(1,false)
        assert(tx.busy())
        t.settle();t.refresh();t.frame(300)
        assert(npc.children[802] and not npc.children[835] and store.record(802).items[835].mount=="left")
        assert(store.record(802).items[813].x==9 and not store.record(835))
        t.hide()
        npc:transfer_item(t.objs[802],t.actor);w:flush()
        reset()
    end
    print("PASS stash and corpse right-click detach and public drag to mount without player pickup")
    -- Check both halves of a cross-boundary exchange. Deposits back
    -- onto dead bodies stay off under the shipping external settings.
    fit("rig",812)
    t.popup(t.objs[802])
    request(rig(802,"right"),{side="right"})
    settle()
    assert(gear.mounted(836))
    for _,npc in ipairs({t.body,t.stash}) do
        t.hide();t.actor:transfer_item(t.objs[802],npc);w:flush()
        external(npc)
        local function cross()
            return E.inventory_tetris_mounts.move(a,state(),{side="right",id=836},rig(802,"left"))
        end
        if npc==t.body then
            assert(not cross() and not tx.busy() and gear.mounted(836))
        else
            t.veto(813)
            assert(not cross() and not tx.busy() and gear.mounted(836))
            t.veto(nil)
            assert(cross())
            t.settle();t.refresh();t.frame(300)
            assert(gear.mounted(835) and access.ready_mag(t.objs[813]) and store.record(802).items[822].x==9)
            assert(store.pinned(813) and not access.accessible(t.objs[822]))
            request({side="right",id=835},rig(802,"left"))
            t.settle()
            assert(gear.mounted(836) and not t.carried[813])
        end
        t.hide();npc:transfer_item(t.objs[802],t.actor);w:flush()
        reset()
    end
    t.popup(t.objs[802])
    request({side="right",id=836},rig(802,"right"))
    settle()
    t.hide();t.open();fit("rig")
    reset()
    print("PASS worn and stash loaded swap with both native permissions, default corpse refusal and field access")

    -- A backpack can be the source of a loose pouch and an ancestor
    -- of the destination rig. Keep the parent and rotated contents once.
    local pack=t.popup(t.objs[803])
    local function into_pack(id)
        local it=t.lookup(id)
        local x,y,turn=E.inventory_tetris_shortcuts.vacancy(pack.board,it,false)
        assert(t.storage.transfer(a,state(),pack,it,true,x,y,turn,false))
        settle()
    end
    into_pack(802)
    local rig_view=assert(t.storage.enter(pack,pack.board.items[1],true))
    assert(t.storage.read(rig_view))
    local function left() return {view=rig_view,side="left",id=835} end
    assert(not E.inventory_tetris_mounts.move(a,state(),left(),{view=pack,x=1,y=1}))
    assert(not tx.busy() and store.intact(store.record(803)))
    local windows=E.inventory_tetris_profiles.transfers_config()
    windows.allow_nested=false
    assert(not E.inventory_tetris_mounts.move(a,state(),left(),{view=pack}))
    windows.allow_nested=true
    request(left(),{view=pack,x=6,y=1,rotated=true})
    settle()
    assert(store.record(803).items[835].rotated and store.record(835).items[813].x==1)
    assert(not store.record(802).items[813] and store.intact(store.record(803)))
    assert(t.storage.read(rig_view) and rig_view.board)
    request({view=pack,id=835},{view=rig_view,side="left"})
    settle()
    assert(not store.record(835) and store.record(802).items[813].x==9)
    t.storage.close(rig_view)
    assert(store.pinned(813) and not t.carried[813] and store.intact(store.record(803)))
    local it=pack.board.items[1]
    local x,y,turn=E.inventory_tetris_shortcuts.vacancy(state().board,it,false)
    assert(t.storage.transfer(a,state(),pack,it,false,x,y,turn,false))
    settle()
    reset()
    print("PASS detach into the same backpack as the nested rig, preserve rotation, reject overlaps and restore cargo")
end
