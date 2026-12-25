-- Real player-grid gestures, binder state and asynchronous locker receipts.
return function(t)
    local E,w,a,store=t.E,t.world,t.a,t.store
    local gear,access=E.inventory_tetris_equipment,E.inventory_tetris_access
    local name,bw,bh,mw,mh,x,y,turned,pouch,side=unpack(t.sample)
    local rig,mag=t.objs[802],t.objs[813]
    local sys=E.SYS_GetParam
    E.SYS_GetParam=function(k,sec,param,default)
        if sec=="mag" then
            if param=="inv_grid_height" then return mh end
            if param=="inv_grid_width" then return mw end
            if param=="max_mag_size" then return 30 end
        end
        return sys(k,sec,param,default)
    end
    t.body:transfer_item(mag,t.actor)
    w:flush()
    t.mb.mags_storage[813]=t.mb.get_data(813)
    if pouch then w:spawn(t.obj(830,"it_pouch_"..pouch,.2)) end
    local baseline=t.mass()
    local function state() return a.inventory_tetris_state end
    local function audit()
        assert(not t.tx.busy() and not next(w.queue) and not store.blocked())
        assert(math.abs(t.mass()-baseline)<.0001,name.." mass drift")
        local lines,n=E.inventory_tetris_diagnostics.report()
        assert(n==0,table.concat(lines,"\n"))
        for _,r in store.records() do assert(store.intact(r)) end
        local data=assert(t.mb.get_data(813))
        assert(data.mark=="ap" and table.concat(data.loaded,",")=="ammo,other_ammo,ammo")
        assert(store.pinned(813))
    end
    local function restart()
        t.hide();t.reload();t.frame();t.settle();t.open()
        audit()
    end
    local function target(slot,id)
        if id then
            local it=assert(t.lookup(id))
            t.start(it.x,it.y,E.inventory_tetris_layout.location(it))
        end
        local u=assert(state().targets[slot],slot)
        a:Scroll_SetPos(0,true)
        t.cursor(false,a.st.ox+u.x+3,a.st.oy+u.y+4)
        assert(E.inventory_tetris_slots.target(a,state())==slot)
        if id then t.key(1,false) else t.key(2,true);t.key(2,false) end
        t.settle()
        assert(state().targets[slot].object==id,name.." "..slot)
    end
    local function position(it)
        assert(it.x==x and it.y==y and it.w==mw and it.h==mh and (not not it.rotated)==(not not turned),name)
    end
    local function worn()
        assert(gear.rig()==rig and t.carried[813] and access.ready_mag(mag))
        assert(not E.inventory_tetris_crafting.eligible(802,rig:section(),t.actor:id()))
        if pouch then assert(not E.inventory_tetris_crafting.eligible(830,t.objs[830]:section(),t.actor:id())) end
        if pouch then assert(gear.mounted_object(side)==t.objs[830]) end
        assert(mag:parent()==t.actor and t.lookup(813).rig)
        position(t.lookup(813))
        audit()
    end
    local function packed()
        local shell=assert(t.lookup(802))
        assert(shell.w==bw and shell.h==bh and not shell.rig and not gear.rig())
        local r=assert(store.record(802))
        assert(not E.inventory_tetris_crafting.eligible(802,rig:section(),t.actor:id()))
        if pouch then assert(not E.inventory_tetris_crafting.eligible(830,t.objs[830]:section(),r.box)) end
        assert(w.boxes[r.box].children[813]==mag and not access.ready_mag(mag) and not t.carried[813])
        if pouch then assert(r.items[830].mount==side and w.boxes[r.box].children[830]==t.objs[830]) end
        position(r.items[813])
        audit()
        return r
    end
    local function release(stowed)
        t.hide()
        t.fire("actor_on_item_use",t.qr);t.settle()
        local id=assert(t.marker())
        local public=assert(w.boxes[id])
        assert(public.children[802]==(stowed and rig or nil))
        assert(not public.children[813] and not public.children[830])
        t.reload();t.frame()
        assert(id==t.marker() and not t.slots[13])
        -- Leave the loaded rig until last. The shell can only return once.
        for n,o in pairs(public.children) do if n~=802 then public:transfer_item(o,t.actor) end end
        w:flush()
        if stowed then
            t.frame(550);t.reload();t.frame()
            assert(id==t.marker() and not t.slots[13] and not t.tx.busy())
            public:transfer_item(rig,t.actor)
            w:flush()
        end
        t.frame(550);t.settle()
        assert(not t.marker() and t.slots[13]==t.pack and not w.boxes[id])
        restart()
    end

    t.open()
    assert(t.lookup(802).w==bw and t.lookup(802).h==bh,name)
    target("rig",802)
    if pouch then target(side,830) end
    local it=assert(t.lookup(813))
    t.start(it.x,it.y,E.inventory_tetris_layout.location(it))
    if (not not it.rotated)~=(not not turned) then t.key(19,true);t.key(19,false) end
    local drag=state().drag
    t.release(x+drag.dx,y+drag.dy,true,true)
    t.frame()
    assert(store.toggle_lock({ids={813},sec="mag"}))
    restart();worn()
    release(false);worn()
    target("rig")
    local original=packed()
    restart()
    release(true)
    local restored=packed()
    assert(restored.key==original.key and restored.box==original.box)
    target("rig",802)
    restart();worn()
    t.hide()
    E.SYS_GetParam=sys
    t.mb.mags_storage[813],t.carried[813]=nil,nil
    print("PASS rig cycle "..name.." saved positions, mixed rounds, lock, worn and stowed Quick Release")
end
