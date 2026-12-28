-- Continue with the alpha.4 fixtures. Prove each request goes straight
-- between the current loot owner and the expected physical locker.
return function(t)
    local E,gui,tx,world,store=t.E,t.gui,t.tx,t.world,t.store
    local actor,bag,rig,tool,clip=t.actor,t.objs[803],t.objs[812],t.objs[807],t.objs[813]
    local cfg=E.inventory_tetris_profiles.same_source_config()
    local panel=gui.CC.npc_bag
    local function state() return t.a.inventory_tetris_state end
    local function locker(id) return world.boxes[assert(store.record(id)).box] end
    local function settle()
        t.settle();t.refresh();t.frame(300)
        assert(not tx.busy() and not next(world.queue))
    end
    local function release(ok)
        t.key(1,false)
        if gui.holding_ctrl then t.key(8,false) end
        assert(not state().loot and not panel.hold.idx and not gui.item_in_hold and not panel.scroll_pause)
        assert((not not tx.busy())==ok and #world.queue==0,tx.status())
    end
    local function unpack_item(v,id,blank,ok)
        local it=t.item(v,id)
        local w=state().window
        assert(w.view==v)
        t.point(it.x,it.y)
        t.key(1,true)
        assert(w.drag and w.drag.item==it)
        if blank then
            t.cursor(true,20,20)
            if w.drag.stash and ok~=false then
                assert(w.drag.unpack and w.drag.unpack.ok and w.mark:IsShown())
            end
        else
            t.cursor(false,w.x+16,w.y+w.height-12)
            if ok~=false then assert(w.return_zone:IsShown() and w.mark:IsShown()) end
        end
        release(ok~=false)
    end
    local function to_grid(id,x,y,ok,stack,rotate)
        t.drag(id,stack)
        t.point(x,y)
        if rotate then t.key(19,true);t.key(19,false) end
        local aim=assert(state().loot.last)
        assert(aim.local_move and (not not aim.ok)==ok,aim.reason or "grid preview")
        release(ok)
    end
    local function to_icon(id,target,ok)
        t.drag(id)
        local ci=panel.cell[assert(panel.indx_id[target])]
        local c=ci.cell
        t.cursor(true,panel.st.ox+c.x+1,panel.st.oy+c.y+1)
        local aim=assert(state().loot.last)
        assert(aim.local_move and aim.shell.public and aim.shell.ids[1]==target)
        assert((not not aim.ok)==ok,aim.reason)
        assert(state().public_mark:IsShown())
        release(ok)
        assert(not state().public_mark:IsShown())
    end
    local function dispatched(from,to,id,count)
        assert(tx.status():find("same_source"))
        t.frame()
        assert(#world.queue==(count or 1),tx.status())
        for _,e in ipairs(world.queue) do
            assert(e.from==from and e.to==to and (not id or e.item:id()==id))
            assert(e.from~=actor and e.to~=actor)
        end
    end
    for _,npc in ipairs({t.stash,t.body}) do
        t.send(bag,actor,npc)
        local before=t.mass()
        local kg=bag:weight()
        local calls=t.notifications[807]
        local v=t.nested(npc)
        cfg.container_to_loose=false
        unpack_item(v,807,false,false)
        cfg.container_to_loose=true
        unpack_item(v,807,npc==t.body)
        dispatched(locker(802),npc,807)
        settle()
        assert(panel.indx_id[807] and tool:parent()==npc and not t.lookup(807))
        assert(t.mass()==before and math.abs(bag:weight()-kg+.25)<.0001)
        t.hide();t.reload();t.intact()
        assert(tool:parent()==npc and math.abs(t.mass()+bag:weight()+tool:weight()-t.initial)<.0001)
        v=t.nested(npc)
        local source_key=npc==t.stash and "allow_stashes" or "allow_corpses"
        cfg[source_key]=false
        to_grid(807,3,2,false)
        cfg[source_key]=true
        cfg.open_containers=false
        to_grid(807,3,2,false)
        cfg.open_containers=true
        cfg.nested_containers=false
        to_grid(807,3,2,false)
        cfg.nested_containers=true
        t.hidden(807);to_grid(807,3,2,false);t.hidden(nil)
        t.veto(807)
        t.drag(807);t.point(3,2);release(false)
        t.veto(nil)
        -- Repacking does not add the weight of the loose object twice,
        -- but a tighter limit inside the bag still applies.
        local param=E.SYS_GetParam
        E.SYS_GetParam=function(k,sec,name,def)
            if sec=="stash" and name=="capacity" then return kg end
            return param(k,sec,name,def)
        end
        local armor=E.inventory_tetris_profiles.case("it_case_armor")
        local limit=armor.max_weight
        armor.max_weight=store.record(801).weight+.1
        to_grid(807,3,2,false)
        armor.max_weight=limit
        to_grid(807,3,2,true)
        dispatched(npc,locker(802),807)
        E.SYS_GetParam=param
        settle()
        assert(not panel.indx_id[807] and t.placed(807,802).x==3)
        assert(t.mass()==before and math.abs(bag:weight()-kg)<.0001 and calls==t.notifications[807])
        t.hide();t.reload();t.check_parent(npc)

        t.loot(npc)
        local root=t.opened(bag)
        unpack_item(root,812,false)
        dispatched(locker(803),npc,812)
        settle()
        assert(rig:parent()==npc and t.placed(813,812) and not panel.indx_id[813])
        t.hide();t.reload()
        t.loot(npc)
        to_icon(812,803,true)
        dispatched(npc,locker(803),812)
        settle()
        t.hide();t.reload();t.check_parent(npc)
        assert(t.placed(812,803) and t.placed(813,812) and not t.mb.is_carried_mag(813))
        assert(table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
        t.send(bag,npc,actor)
        t.reload();t.intact()
        assert(math.abs(t.mass()-t.initial)<.0001)
    end
    print("PASS same-source nested stash and body, footer, empty panel, filters, veto and closed backpack with loaded rig")

    -- In-flight private exits must never be treated as player receipts.
    -- Restore to the original owner through two loads, one during undo.
    local function interrupted(from,to,npc)
        local delivered=world:deliver(#world.queue)
        assert(delivered:parent()==to)
        world.queue={}
        t.hide()
        local saved=t.reload().inventory_tetris_storage
        assert(saved.version==5 and saved.job.context.public.id==npc:id() and saved.job.started)
        assert(not saved.job.context.loot and not next(saved.job.context.player))
        t.frame(500)
        assert(#world.queue==1 and world.queue[1].item==delivered and world.queue[1].from==to
            and world.queue[1].to==from)
        t.reload();t.frame(500)
        assert(#world.queue==1 and world.queue[1].item==delivered,"compensation replayed")
        t.settle();t.reload()
        assert(delivered:parent()==from and not tx.busy() and not next(world.queue))
    end
    local stash=t.stash
    t.loot(stash)
    unpack_item(t.popup(bag),812,true)
    t.frame()
    interrupted(locker(803),stash,stash)
    assert(t.placed(812,803) and t.placed(813,812))

    -- Move directly from a rig inside a carried pack to the loose stash.
    local function carried()
        t.loot(stash)
        t.popup(bag)
        t.enter(1,1,801)
        return t.enter(1,1,802)
    end
    local inner=carried()
    local external=E.inventory_tetris_profiles.external_config()
    external.allow_stash_deposits=false
    unpack_item(inner,807,true,false)
    external.allow_stash_deposits=true
    t.veto(807);unpack_item(inner,807,true,false);t.veto(nil)
    local param=E.SYS_GetParam
    local limit=100
    E.SYS_GetParam=function(k,sec,name,def)
        if sec=="stash" and name=="capacity" then return limit end
        return param(k,sec,name,def)
    end
    unpack_item(inner,807,true)
    limit=.1
    t.frame(300)
    E.SYS_GetParam=param
    assert(not tx.busy() and not next(world.queue) and t.placed(807,802))
    inner=carried()
    unpack_item(inner,807,true)
    t.hide();t.frame(300)
    assert(not tx.busy() and not next(world.queue) and t.placed(807,802))
    inner=carried()
    unpack_item(inner,807,true)
    t.frame()
    interrupted(locker(802),stash,stash)
    inner=carried()
    unpack_item(inner,807,true)
    t.frame()
    assert(#world.queue==1 and world.queue[1].from==locker(802) and world.queue[1].to==stash)
    settle()
    assert(bag:parent()==actor and tool:parent()==stash and not t.lookup(807))
    assert(math.abs(t.mass()+tool:weight()-t.initial)<.0001)
    t.drag(807);t.point(3,2);t.key(1,false)
    assert(world:deliver()==tool)
    t.refresh()
    settle();t.hide();t.reload();t.intact()
    assert(t.placed(807,802) and math.abs(t.mass()-t.initial)<.0001)
    print("PASS carried nested rig to loose stash, veto, capacity recheck, cancellation, rollback and original item return")
    t.send(bag,actor,stash)
    -- A loaded container is one item throughout, even when reloading
    -- between the successful physical handover and the placement commit.
    t.loot(stash)
    local root=t.opened(bag)
    unpack_item(root,812,false)
    dispatched(locker(803),stash,812)
    interrupted(locker(803),stash,stash)
    t.check_parent(stash)
    t.placed(813,812)
    t.loot(stash)
    root=t.opened(bag)
    unpack_item(root,812,false)
    dispatched(locker(803),stash,812)
    settle()
    t.loot(stash)
    root=t.opened(bag)
    -- Simulated native hold without a pointer hit uses the middle
    -- column of the rotated 3x2 rig. Its saved origin stays at 11,3.
    to_grid(812,12,3,true,false,true)
    dispatched(stash,locker(803),812)
    interrupted(stash,locker(803),stash)
    assert(rig:parent()==stash and t.placed(813,812))
    t.loot(stash)
    root=t.opened(bag)
    to_grid(812,12,3,true,false,true)
    dispatched(stash,locker(803),812)
    settle();t.hide();t.reload();t.check_parent(stash)
    local saved=t.placed(812,803)
    assert(saved.rotated and saved.x==11 and saved.y==3 and t.placed(813,812))
    print("PASS same-source loaded Smersh rollback both ways, rotated placement, exact nested locker and mass")
    local v=t.nested(stash)
    unpack_item(v,807,false)
    gui.npc_id=t.body:id()
    t.frame()
    assert(not tx.busy() and not next(world.queue) and t.placed(807,802))
    v=t.nested(stash)
    unpack_item(v,807,false)
    dispatched(locker(802),stash,807)
    interrupted(locker(802),stash,stash)
    t.check_parent(stash)
    assert(t.placed(807,802).x==3)

    -- Miss the deadline, then deliver after a load. An inventory with
    -- a recycled owner ID must not satisfy the private withdrawal.
    v=t.nested(stash)
    unpack_item(v,807,false)
    dispatched(locker(802),stash,807)
    local delayed=table.remove(world.queue)
    t.frame(6100);t.frame(500)
    assert(not tx.busy() and t.placed(807,802))
    t.hide();t.reload()
    local stamp=E.se_load_var(stash:id(),nil,"inventory_tetris_public_key")
    E.se_save_var(stash:id(),nil,"inventory_tetris_public_key",stamp+100)
    world.queue={delayed}
    world:flush();t.frame(1500)
    assert(store.record(802).items[807] and tool:parent()==stash)
    E.se_save_var(stash:id(),nil,"inventory_tetris_public_key",stamp)
    t.frame(1500)
    assert(not store.record(802).items[807] and tool:parent()==stash)
    assert(math.abs(t.mass()+bag:weight()+tool:weight()-t.initial)<.0001)
    v=t.nested(stash)
    to_grid(807,3,2,true)
    dispatched(stash,locker(802),807)
    interrupted(stash,locker(802),stash)
    assert(tool:parent()==stash and not store.record(802).items[807])
    v=t.nested(stash)
    to_grid(807,3,2,true)
    t.hidden(807);t.frame(300);t.hidden(nil)
    assert(not tx.busy() and not next(world.queue) and tool:parent()==stash)
    v=t.nested(stash)
    to_grid(807,3,2,true)
    dispatched(stash,locker(802),807)
    delayed=table.remove(world.queue)
    t.frame(6100);t.frame(500);t.hide();t.reload()
    assert(not tx.busy() and tool:parent()==stash)
    world.queue={delayed}
    world:flush();t.frame(1500)
    t.check_parent(stash)
    assert(t.placed(807,802).x==3 and t.placed(807,802).y==2)
    print("PASS same-source partner change, hidden after release, interrupted moves both ways and late receipts with recycled owner")

    local function medical()
        t.loot(stash)
        t.opened(bag)
        return t.enter(8,1,800)
    end
    v=medical()
    unpack_item(v,804,false)
    dispatched(locker(800),stash,nil,3)
    interrupted(locker(800),stash,stash)
    t.check_parent(stash)
    for id=804,806 do t.placed(id,800) end
    v=medical()
    unpack_item(v,804,false)
    dispatched(locker(800),stash,nil,3)
    settle();t.hide();t.reload()
    local loot=E.inventory_tetris_profiles.loot_config()
    loot.enabled=false
    t.loot(stash)
    t.opened(bag)
    t.hidden(805);to_grid(804,8,1,false,true);t.hidden(nil)
    cfg.closed_containers=false
    to_grid(804,8,1,false,true)
    cfg.closed_containers=true
    t.veto(806)
    t.drag(804,true);t.point(8,1);release(false)
    t.veto(nil)
    to_grid(804,8,1,true,true)
    dispatched(stash,locker(800),nil,3)
    interrupted(stash,locker(800),stash)
    for id=804,806 do assert(stash.children[id] and not store.record(800).items[id]) end
    t.loot(stash)
    t.opened(bag)
    to_grid(804,8,1,true,true)
    dispatched(stash,locker(800),nil,3)
    settle();t.hide();t.reload()
    loot.enabled=true
    for id=804,806 do
        t.placed(id,800)
        assert(t.notifications[id]==1)
    end
    t.check_parent(stash)
    t.send(bag,stash,actor)
    t.reload();t.intact()
    print("PASS same-source nested closed case, independent Ctrl stack, partial rollback both directions and native veto")

    return function(public,last_rig)
        last_rig()
        t.loot(public)
        local v=t.opened(rig)
        local before=t.mass()
        unpack_item(v,813,false)
        dispatched(locker(812),public,813)
        interrupted(locker(812),public,public)
        last_rig()
        t.loot(public)
        v=t.opened(rig)
        unpack_item(v,813,false)
        dispatched(locker(812),public,813)
        settle()
        assert(not store.record(812) and public.children[813]==clip)
        t.hide();t.reload();t.frame(500)
        assert(t.marker()==public:id() and not t.slots[13] and t.mass()==before)
        t.loot(public)
        cfg.allow_quick_release=false
        to_icon(813,812,false)
        cfg.allow_quick_release=true
        to_icon(813,812,true)
        t.hide();t.frame();t.reload()
        assert(not tx.busy() and not store.record(812) and public.children[813]==clip)
        t.loot(public)
        to_icon(813,812,true)
        t.frame()
        assert(#world.queue==1 and world.queue[1].from==public and world.queue[1].to==locker(812))
        interrupted(public,locker(812),public)
        assert(t.marker()==public:id() and not t.slots[13] and public.children[813]==clip)
        t.loot(public)
        to_icon(813,812,true)
        dispatched(public,locker(812),813)
        settle()
        t.hide();t.reload();t.frame(500)
        last_rig()
        t.placed(813,812)
        assert(t.mass()==before)
        t.loot(public)
        gui:test_take_all()
        assert(#world.queue==1 and world:deliver()==rig)
        t.refresh();t.frame(500);t.settle()
        assert(not t.marker() and t.slots[13]==t.pack and rig:parent()==actor)
        t.reload();t.intact()
        t.placed(813,812)
        assert(not t.mb.is_carried_mag(813) and table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
        assert(math.abs(t.mass()-t.initial)<.0001)
        print("PASS local Quick Release mixed magazine, locker replacement, saved marker and original pack on final loaded rig")
    end
end
