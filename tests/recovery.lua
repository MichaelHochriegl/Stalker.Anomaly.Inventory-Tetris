-- Recovery with independent ALife delivery, game time and save boundaries.
return function(t)
    local world,frame,store=t.world,t.frame,t.store
    local original=t.slots[13]
    local click=dofile("tests/recovery_menu.lua")(t)
    local cfg=t.E.inventory_tetris_profiles.recovery_config()
    t.open()
    local v=t.popup(t.objs[800])
    assert(click("refresh"):find("Close inventory"))
    assert(#world.queue==0 and not store.record(800))
    assert(t.storage.transfer(t.a,t.a.inventory_tetris_state,v,t.lookup(822),true,1,1,false,false))
    t.settle()
    t.hide()
    local med=store.record(800)
    local weight=t.mass()
    do
        local safety=t.E.inventory_tetris_profiles.safety_config()
        local clock=t.E.time_global
        local now,reads=clock(),0
        local box=world.boxes[med.box]
        local iterate=box.iterate_inventory_box
        t.E.time_global=function() return now end
        box.iterate_inventory_box=function(...)
            reads=reads+1
            return iterate(...)
        end
        safety.storage_refresh_ms=250
        store.refresh(true)
        for i=1,249 do now=now+1;store.refresh() end
        assert(reads==1)
        now=now+1
        store.refresh();store.refresh(true)
        assert(reads==3)
        safety.storage_refresh_ms=1000
        box.iterate_inventory_box,t.E.time_global=iterate,clock
        store.refresh(true)
        print("PASS LTX storage refresh interval, idle scan suppression and forced checks")
    end
    do
        local cfg=t.E.inventory_tetris_profiles.safety_config()
        local board={items={{sec=med.sec,index=1,ids={800},excess=true}},rig={rows=0},rows=0}
        local function proposal() return t.E.inventory_tetris_ground.prepare(t.a,board,false) end
        assert(not store.pinned(800) and not proposal().marked[1] and store.hold_overflow(800))
        cfg.protect_loaded_overflow=false
        assert(proposal().marked[1] and not store.hold_overflow(800))
        cfg.protect_loaded_overflow=true
        local real=world.boxes[med.box]
        t.objs[med.box]=nil
        assert(not proposal().marked[1] and not t.objs[med.box])
        t.objs[med.box]=real
        print("PASS loaded case held on overflow with online and offline lockers, LTX opt-out")
    end
    local function verify()
        assert(store.record(800).key==med.key and store.record(800).items[822])
        assert(world.boxes[med.box].children[822]==t.objs[822])
        assert(math.abs(t.mass()-weight)<.0001)
        assert(store.intact(store.record(800)))
        local lines,issues=t.E.inventory_tetris_diagnostics.report()
        assert(issues==0,table.concat(lines,"\n"))
    end
    -- Simulate immediate reuse of a cargo ID with the same section and
    -- parent before the handover journal even exists.
    t.fire("actor_on_item_use",t.qr)
    assert(t.tx.busy())
    t.fire("server_entity_on_unregister",world.server[801])
    frame();frame()
    assert(not t.tx.busy() and not t.marker() and #world.queue==0 and t.slots[13]==original,
        "accepted a replacement cargo ID on release")
    verify()
    t.fire("actor_on_item_use",t.qr)
    frame();frame()
    assert(#world.queue==1 and world.queue[1].item==original)
    world:flush()
    frame()
    -- Delay the entire public batch until after the private locker
    -- returned the backpack, well past the old cleanup timer.
    assert(#world.queue>0)
    local public=world.queue
    world.queue={}
    t.reload()
    frame()
    assert(#world.queue==1)
    -- Alpha 9 tracked return origins but only saved reverse request IDs
    -- on same-source jobs. Migrate the verified actor request on load.
    local old=t.reload()
    local job=old.inventory_tetris_storage.job
    old.inventory_tetris_storage.revision=nil
    assert(job.phase=="rollback" and job.returns[original:id()]==job.old.box)
    job.compensation=nil
    t.fire("load_state",old)
    t.fire("actor_on_first_update")
    frame()
    assert(#world.queue==1,"replayed an alpha 9 return")
    local late=table.remove(world.queue)
    assert(late.item==original)
    frame(6100)
    local id=assert(t.marker())
    assert(store.record(id).return_pending,"lost pending rollback of released pack")
    click("release")
    assert(store.record(id).return_pending and #world.queue==0)
    t.reload()
    frame(500);frame(500)
    assert(not t.tx.busy() and #world.queue==0 and t.marker()==id)
    world.queue={late}
    world:flush()
    frame(500)
    assert(not t.marker() and store.record(id).outbound and t.slots[13]==original)
    assert(not store.retire(store.record(id)),"retired a destination with pending cargo")
    verify()
    t.reload();frame(20000)
    assert(world.boxes[id] and world.boxes[store.record(id).box] and not t.marker())
    world.queue=public
    world:flush()
    frame(500)
    assert(t.marker()==id and world.boxes[id].children[800]==t.objs[800])
    assert(store.record(800).items[822] and not store.record(id).outbound)
    for _,obj in pairs(world.boxes[id].children) do world.boxes[id]:transfer_item(obj,t.actor) end
    world:flush();frame(500)
    assert(not t.marker() and not store.record(id) and #world.queue==0)
    t.reload();frame(500)
    verify()
    print("PASS beta delayed release rollback, original pack across saves and later public case delivery")
    do
        -- An event for the pack itself can also be slower than cleanup.
        local cfg=t.E.inventory_tetris_profiles.safety_config()
        cfg.transfer_timeout_ms,cfg.recovery_timeout_ms,cfg.release_poll_ms=2000,3100,500
        t.open();t.hide()
        t.fire("actor_on_item_use",t.qr)
        frame();frame()
        local pending=table.remove(world.queue)
        assert(pending.item==original and not t.slots[13])
        frame(1900)
        assert(t.tx.busy())
        frame(200);frame(3500)
        t.reload();frame(10000)
        assert(store.releasing(original:id()) and world.boxes[pending.to:id()]==pending.to)
        assert(t.slots[13]==original)
        t.fire("actor_on_item_use",t.qr)
        assert(not t.tx.busy() and #world.queue==0)
        -- A native transfer takes the equipped shell out of its slot.
        t.actor:move_to_ruck(original)
        world.queue={pending}
        world:flush()
        frame(550);frame(550);t.settle()
        assert(t.slots[13]==original and not t.marker() and not world.boxes[pending.to:id()])
        assert(not store.releasing(original:id()))
        cfg.transfer_timeout_ms,cfg.recovery_timeout_ms,cfg.release_poll_ms=6000,6000,300
        verify()
        print("PASS private release destination survives timeouts, reload and attempted second deployment")
    end
    -- Build a second branch with a loaded rig. Bad snapshots below are
    -- copies. The underlying server inventories must never change.
    local pack=store.reference("pack",t.objs[803],true)
    local armor=store.reference("case",t.objs[801],true)
    local rig=store.reference("rig",t.objs[802],true)
    for _,pair in ipairs({{rig,817},{armor,802},{pack,801},{pack,800}}) do
        local r,id=pair[1],pair[2]
        local locker=world.boxes[r.box]
        t.actor:transfer_item(t.objs[id],locker)
        world:flush()
        assert(store.reconcile(r,store.children(locker)))
    end
    local good=t.reload()
    do
        local r=store.record(802)
        r.weight,r.count=19,5
        store.record(801).weight=30
        store.record(803).weight=44
        cfg.refresh_storage=false
        assert(click("refresh"):find("Disabled") and r.count==5)
        cfg.refresh_storage=true
        local token=world.tags[r.box]
        world.tags[r.box]=token+1
        click("refresh")
        assert(r.count==5 and store.record(803).weight==44)
        world.tags[r.box]=token
        click("refresh")
        assert(r.count==1 and store.intact(store.record(803)))
        assert(math.abs(r.weight-.2)<.0001 and math.abs(store.record(803).weight-good.inventory_tetris_storage.records[803].weight)<.0001)
        assert(#world.queue==0)
        print("PASS MCM refresh checks a whole nested branch before repairing counts and mass")
    end
    do
        local host,child,se=world.boxes[rig.box],t.objs[803],world.server[803]
        local owner,parent=child.owner,se.parent_id
        host.children[803],child.owner,se.parent_id=child,host,rig.box
        assert(not store.reconcile(store.record(802),store.children(host)))
        assert(not store.record(802).items[803] and store.count(802)==1)
        host.children[803],child.owner,se.parent_id=nil,owner,parent
        assert(store.intact(store.record(803)))
        print("PASS live locker cannot adopt its ancestor")
    end
    local function damaged(change,ids)
        local bad={}
        t.fire("save_state",bad)
        change(bad.inventory_tetris_storage.records)
        t.fire("load_state",bad);t.fire("actor_on_first_update")
        assert(not store.blocked() and t.tx.hold_drops())
        for _,id in ipairs(ids) do
            local r=store.record(id)
            assert(store.conflict(id) and not store.valid(r) and not store.retire(r))
        end
        local lines,n=t.E.inventory_tetris_diagnostics.report()
        assert(n>0 and table.concat(lines," "):find("isolated",1,true))
        assert(#world.queue==0 and world.boxes[rig.box].children[817]==t.objs[817])
        t.fire("load_state",good);t.fire("actor_on_first_update")
        assert(store.intact(store.record(803)) and not store.conflict(803))
        verify()
    end
    damaged(function(r) r[802].items[803]={sec=pack.sec} end,{803,801,802})
    damaged(function(r) r[802].items[822]={sec="medkit"} end,{800,802,801,803})
    damaged(function(r) r[802].box=med.box end,{800,802,801,803})
    print("PASS cyclic storage, duplicate child and shared locker isolated without touching the original tree")

    -- External removal of the armor shell must never free its loaded
    -- rig, promote the rig into the pack, or redirect it to a new host.
    world.boxes[pack.box].children[801]=nil
    t.fire("server_entity_on_unregister",world.server[801])
    world.server[801],t.objs[801]=nil,nil
    local lost=t.reload().inventory_tetris_storage.lost[armor.key]
    assert(lost.box==armor.box and lost.items[802] and not store.record(801))
    assert(store.count(803)==1 and store.record(803).items[800] and store.intact(store.record(803)))
    assert(world.boxes[armor.box].children[802]==t.objs[802] and store.intact(store.record(802)))
    local lines,n=t.E.inventory_tetris_diagnostics.report()
    assert(n==1 and table.concat(lines," "):find("quarantined",1,true))
    assert(#world.queue==0)
    print("PASS external loss of a nested shell preserves both lockers and the remaining pack branch")
    local spare=world:spawn(t.obj(825,"it_case_armor",1.3))
    local second=world:spawn(t.obj(826,"it_case_armor",1.3))
    assert(click("scan"):find("Multiple"))
    assert(click("reconnect"):find("first"))
    world:drop(second)
    local before=world.serial
    do
        local clean=t.reload()
        -- Inject a destruction notification while the test world still
        -- exposes the same ID, section and parent. A stale record alone
        -- may never adopt this apparent replacement.
        t.fire("server_entity_on_unregister",world.server[armor.box])
        assert(t.reload().inventory_tetris_storage.lost[armor.key].recovery_invalid==armor.box)
        assert(click("scan"):find("No unique") and not store.record(825))
        t.fire("load_state",clean);t.fire("actor_on_first_update")
        print("PASS quarantine refuses recycled locker even with matching section, token and children")
    end
    local function scan()
        local msg=click("scan")
        assert(msg:find("spare #825",1,true),msg)
        assert(not store.record(825) and not world.tags[825])
    end
    scan()
    click("reconnect",true)
    t.reload();frame()
    assert(not store.record(825) and click("reconnect"):find("first"))
    scan();frame(cfg.confirmation_ms+1)
    assert(click("reconnect"):find("expired"))
    scan()
    local tag=world.tags[rig.box]
    world.tags[rig.box]=tag+1
    assert(click("reconnect"):find("changed"))
    world.tags[rig.box]=tag
    scan()
    world:drop(spare)
    assert(click("reconnect"):find("changed"))
    world:pickup(spare)
    scan()
    t.fire("server_entity_on_unregister",world.server[825])
    assert(click("reconnect"):find("first"))
    scan()
    cfg.reconnect=false
    assert(click("reconnect"):find("Disabled"))
    cfg.reconnect=true
    t.objs[armor.box]=nil
    scan()
    assert(click("reconnect"):find("Reconnected"))
    assert(not store.has_quarantine() and t.tx.hold_drops() and store.intact(store.record(825)))
    assert(store.record(825).box==armor.box and world.tags[825]==armor.key and world.serial==before)
    assert(not next(world.queue) and world.boxes[armor.box].children[802]==t.objs[802])
    assert(math.abs(spare:weight()-1.3-armor.weight)<.0001)
    t.objs[armor.box]=world.boxes[armor.box]
    t.reload();frame()
    assert(store.record(825).items[802] and store.record(802).items[817] and not store.has_quarantine())
    weight=weight+.3 -- mass difference between the two shells
    verify()
    assert(click("reconnect"):find("first"))
    print("PASS MCM reconnect, ambiguity, expiration, changed nested token, recycled spare, offline locker and saved recovery")
    t.open()
    local v=t.popup(spare)
    assert(v.board and v.board.items[1].ids[1]==802)
    assert(t.storage.enter(v,v.board.items[1]))
    frame()
    assert(v.board.items[1].ids[1]==817)
    t.hide()
    print("PASS reopened original Smersh and exact contents through the recovered spare")
    local E=t.E
    local registry=E.alife_storage_manager.get_state().player_created_stashes
    t.fire("actor_on_item_use",t.qr);t.settle()
    local id=assert(t.marker())
    local public=world.boxes[id]
    assert(public.children[825] and not public.children[802])
    E.level.map_remove_object_spot(id,"treasure_player")
    registry[id]=nil
    cfg.restore_markers=false
    click("release")
    assert(not t.marker() and not registry[id])
    cfg.restore_markers=true
    local key=world.tags[original:id()]
    world.tags[original:id()]=key+1
    click("release")
    assert(not t.marker() and not registry[id])
    world.tags[original:id()]=key
    click("release");click("release")
    assert(t.marker()==id and registry[id]==original:section() and #world.queue==0)
    for _,obj in pairs(public.children) do public:transfer_item(obj,t.actor) end
    world:flush()
    store.record(id).was_full=false -- an empty deployment or a previously vetoed return
    cfg.resume_empty_release=false
    click("release")
    assert(not t.tx.busy() and not store.record(id).request)
    cfg.resume_empty_release=true
    click("release")
    assert(store.record(id).request)
    frame();frame()
    assert(t.tx.busy() and #world.queue==1)
    click("release")
    assert(#world.queue==1)
    local event=table.remove(world.queue)
    frame(6100);frame(6100);frame(600)
    assert(store.record(id).return_pending)
    t.reload();click("release");click("release")
    assert(not next(world.queue) and store.record(id).return_pending and t.marker()==id)
    world.queue={event}
    world:flush();frame(500);t.settle()
    assert(not t.marker() and not registry[id] and t.slots[13]==original)
    assert(store.intact(store.record(825)) and store.record(802).items[817])
    verify()
    print("PASS MCM Quick Release marker restoration, stale token, paused reclaim, no replay and recovered nested rig")
end
