-- Accumulate transfers on the same actor and same server objects. Changing
-- the order of the save, engine delivery and receipt exercises different
-- paths from a sequence of freshly initialized one-shot fixtures.
return function(t)
    local E,w,store,tx=t.E,t.world,t.store,t.tx
    local boxes=t.storage
    local rounds=tonumber(arg[5]) or 24
    assert(rounds>0 and rounds==math.floor(rounds))
    -- Use a private reproducible stream. Never perturb GAMMA's RNG.
    local seed_value=tonumber(arg[6])
    local check_release
    if t.found then check_release=dofile("tests/backpack_finds.lua")(t,seed_value%2==1) end
    if arg[4]=="backpacks" then
        dofile("tests/backpack_finds.lua")(t,seed_value%2==0,801,"case",11,6)
    end
    local rng=seed_value
    local function random(n)
        rng=rng*48271%2147483647
        return 1+rng%n
    end
    local function deliver(n)
        for i=1,n do w:deliver(random(#w.queue)) end
    end
    local assault=t.objs[812]:section()=="it_rig_assault_mk2"
    local left=not rng or random(2)==1
    local right=assault or random(2)==1
    local function side(id)
        if id==812 then return right and "right" or "left" end
        return left and "left" or "right"
    end
    local function column(id)
        return (id==812 and assault and 11 or 9)+(side(id)=="right" and 2 or 0)
    end
    local function base(id) return id==812 and assault and 24 or 19 end
    local styles={"small","medium","large","tall","advanced"}
    local style=rng and random(assault and 2 or #styles) or 2
    local sleeve="it_pouch_"..styles[style]
    local cells=({2,4,4,3,6})[style]
    local cargo=(not assault and random(2)==1) and "it_pouch_utility" or "it_pouch_medical"
    local load=t.mb.get_data(813)
    if rng and random(2)==1 then load.loaded={} end
    local original_load=table.concat(load.loaded,",")
    local badge=original_load=="" and "0" or "3 mixed"
    if rng then
        print("Seed",seed_value,t.objs[812]:section(),side(802),side(812),sleeve,cargo,badge)
    end
    local reloads,moves,rollbacks,releases=0,0,0,0
    local function seed(host,id,x,y,attachment)
        local obj=t.objs[id]
        local r=store.record(host) or store.reference(boxes.kind(t.objs[host]:section()),t.objs[host],true)
        local box=w.boxes[r.box]
        obj:parent():transfer_item(obj,box)
        w:flush()
        local hint={sec=obj:section(),x=x,y=y,manual=true}
        if attachment then
            hint={sec=obj:section(),mount=attachment,mount_key=store.mark_mount(id)}
        elseif id==827 then
            hint.w,hint.h,hint.rig=1,1,true
        elseif id==813 then
            hint.w,hint.h,hint.ready,hint.rig=1,1,true,true
        end
        assert(store.reconcile(r,store.children(box),{[id]=hint}))
    end
    seed(802,817,2,3)
    seed(802,822,4,3)
    w:spawn(t.obj(825,sleeve,.38))
    seed(812,825,nil,nil,side(812))
    seed(812,813,column(812),1)
    w:spawn(t.obj(826,cargo,.2))
    w:spawn(t.obj(827,"medkit",.1))
    seed(802,826,nil,nil,side(802))
    seed(802,827,column(802)+1,2)
    seed(801,802,1,1)
    seed(801,812,3,1)
    -- Include a stale position on the cutaway bags. Their first cell is
    -- outside the map. Opening the shell must find a legal bay instead.
    seed(803,801,1,1)
    -- Different shells can have identical section IDs. Track each
    -- instance through mount exchanges, quarantined transfers and QR.
    local labels={}
    for i,id in ipairs({803,801,802,812,825,826,t.slots[13]:id()}) do
        local sec=t.objs[id]:section()
        local edit=assert(store.edit_label(id,sec))
        assert(store.apply_label(edit,"Gear "..id,i))
        labels[id]={key=w.label_keys[id],sec=sec,color=i}
    end
    local function verify_labels()
        for id,expected in pairs(labels) do
            local m=assert(store.label(id,expected.sec),"missing label "..id)
            assert(m.key==expected.key and m.color==expected.color and m.name=="Gear "..id)
        end
    end
    local function reload()
        reloads=reloads+1
        local save=t.reload()
        verify_labels()
        return save
    end
    assert(store.toggle_lock({ids={813},sec="mag"}))
    local baseline=t.mass()
    local original=t.slots[13]
    local first,second=802,812
    local magazine,medical=812,802
    local swaps,reversed=0,0
    local tags={}
    for _,id in ipairs({802,812,801}) do
        local r=store.record(id)
        tags[id]={box=r.box,key=r.key}
    end
    local function verify()
        verify_labels()
        assert(not E.inventory_tetris_crafting.eligible(803,t.objs[803]:section(),t.actor:id()))
        local seen={}
        local function item(o,owner)
            local id=o:id()
            assert(not seen[id] and o:parent()==owner and w.server[id].parent_id==owner:id(),"owner "..id)
            seen[id]=true
        end
        t.actor:iterate_ruck(function(_,o) item(o,t.actor) end)
        if t.slots[13] then item(t.slots[13],t.actor) end
        for _,box in pairs(w.boxes) do
            for _,obj in pairs(box.children) do item(obj,box) end
        end
        for id in pairs(w.server) do assert(seen[id] or w.boxes[id],"lost ID "..id) end
        local lines,n=E.inventory_tetris_diagnostics.report()
        assert(n==0,table.concat(lines,"\n"))
        for id,tag in pairs(tags) do
            local r=assert(store.record(id))
            assert(r.box==tag.box and r.key==tag.key and store.intact(r))
        end
        assert(store.record(802).items[817] and store.record(magazine).items[813] and store.pinned(813))
        assert(table.concat(t.mb.get_data(813).loaded,",")==original_load and t.mb.get_data(813).mark=="ap" and not t.carried[813])
        local rig=store.record(magazine)
        local other=store.record(medical)
        assert(rig.items[825].mount==side(magazine) and rig.items[813].x==column(magazine) and rig.items[813].ready)
        assert(not store.record(825) and E.inventory_tetris_pouches.mounts(rig.items)[side(magazine)].id==825)
        assert(other.items[826].mount==side(medical) and other.items[827].x==column(medical)+1 and other.items[827].y==2)
        assert(not store.record(826) and not other.items[825] and not rig.items[827])
        assert(store.record(first).items[822] and not store.record(second).items[822])
        assert(t.slots[13]==original and not t.marker() and not tx.busy() and not next(w.queue))
        assert(math.abs(t.mass()-baseline)<.0001,"mass drift "..t.mass().." vs "..baseline)
        local records=0
        for _,r in store.records() do
            assert(not r.stationary and not r.pinned and not r.forward and not r.arrivals and not r.awaiting)
            records=records+1
        end
        local physical=0
        for id,box in pairs(w.boxes) do
            if box~=t.body and box~=t.stash then
                assert(box:section()=="it_storage_box" and w.server[id] and not box.pinned)
                physical=physical+1
            end
        end
        assert(records==4 and physical==records and not store.has_quarantine(),"locker leak "..records)
    end
    local function find(view,id)
        for _,it in ipairs(view.board.items) do
            for _,member in ipairs(it.ids) do if member==id then return it end end
        end
        error("missing window item "..id)
    end
    -- Verify the view from the armor case after each swap or rollback.
    -- The base may contain the same medical section as a mounted pouch.
    local function preview(parent,id)
        local it=find(parent,id)
        t.point(it.x,it.y)
        t.frame(E.inventory_tetris_profiles.tooltip_config().delay_ms+1)
        local s=t.a.inventory_tetris_state
        assert(s.tip_visible and s.tip.id==id and not s.tooltip_failed)
        local data=s.tip.data
        local lane=assert(data.mounts[side(id)])
        assert(lane.used==1 and #lane.rows==1)
        assert(data.base_capacity==base(id))
        assert(data.used==1+data.base_used)
        if id==magazine then
            assert(lane.sec==sleeve and lane.rows[1].quantity==badge)
        else
            assert(lane.sec==cargo and lane.rows[1].quantity=="x1")
        end
        assert(not tx.busy() and not next(w.queue))
    end
    local function transfer(step)
        t.open()
        local parent=t.popup(t.objs[803])
        local armor=find(parent,801)
        local profile=E.inventory_tetris_equipment.backpack(t.objs[803]:section())
        assert(parent.board.capacity==profile.capacity and parent.board.used==6)
        assert(armor.w==2 and armor.h==3 and E.inventory_tetris_layout.inside(profile,armor,armor.x,armor.y,armor.rotated))
        assert(boxes.enter(parent,armor))
        t.frame()
        local function child(id)
            local v=assert(boxes.enter(parent,find(parent,id),true))
            assert(boxes.read(v) and v.board and #v.path==3)
            if id==magazine then
                assert(v.board.capacity==base(id)+cells and v.board.cells[1][column(id)].ids[1]==813)
                for _,it in ipairs(v.board.items) do assert(it.ids[1]~=825) end
            end
            return {view=v,board=v.board}
        end
        local from,to=child(first),child(second)
        local views={[first]=from.view,[second]=to.view}
        local function swap()
            return E.inventory_tetris_mounts.move(t.a,t.a.inventory_tetris_state,
                {view=views[magazine],id=825,side=side(magazine)},
                {view=views[medical],id=826,side=side(medical)})
        end
        if step==1 then
            local config=E.inventory_tetris_profiles.expansion_config()
            config.allow_nested_mounts=false
            assert(not swap() and not tx.busy())
            config.allow_nested_mounts=true
        end
        assert(swap())
        t.frame()
        assert(#w.queue==4,step.." / "..#w.queue.." "..tx.status())
        t.fire("actor_on_item_use",t.qr)
        assert(not t.marker() and #w.queue==4)
        if step%5==0 or (rng and random(3)==1) then
            boxes.close(from.view);boxes.close(to.view)
            t.hide()
            if step%10==0 then
                -- No forward packet has landed yet. The original owner
                -- alone cannot prove a timed out swap is safe to forget.
                reload();t.frame();t.frame(6500)
                assert(tx.busy() and #w.queue==4,"forgot delayed swap before first delivery")
            end
            local landed=rng and random(5)-1 or 2
            if rng then deliver(landed) else w:deliver(2);w:deliver(1) end
            reload();t.frame()
            assert(#w.queue==4)
            if rng then deliver(4) else w:flush() end
            t.frame()
            assert(#w.queue==4-landed)
            reload();t.frame()
            assert(#w.queue==4-landed)
            if step%10==0 and landed<4 then
                t.frame(6500)
                assert(tx.busy() and #w.queue==4-landed)
                reload();t.frame()
                assert(tx.busy() and #w.queue==4-landed)
            end
            if rng and #w.queue>0 then
                -- Simulate an out-of-order locker stream after reversal.
                local offline=tags[magazine].box
                t.objs[offline]=nil
                deliver(#w.queue)
                t.frame(7000)
                assert(tx.busy() and #w.queue==0)
                t.objs[offline]=w.boxes[offline]
                reload();t.frame()
            end
            t.settle();verify()
            reversed=reversed+1
            t.open()
            parent=t.popup(t.objs[803])
            assert(boxes.enter(parent,find(parent,801)))
            t.frame()
            from,to=child(first),child(second)
        else
            magazine,medical=medical,magazine
            swaps=swaps+1
            if rng then
                deliver(random(4))
                t.frame()
                deliver(#w.queue)
            end
            t.settle()
            assert(boxes.read(from.view) and boxes.read(to.view))
            from.board,to.board=from.view.board,to.view.board
        end
        preview(parent,magazine)
        preview(parent,medical)
        local ok,reason=boxes.quick_deposit(t.a,t.a.inventory_tetris_state,from,to,find(from.view,822))
        assert(ok,reason)
        t.frame()
        assert(#w.queue==1 and w.queue[1].item==t.objs[822])
        boxes.close(from.view);boxes.close(to.view)
        t.hide()
        if step%4==0 then
            -- Deliver, reload before the receipt, then reload with the
            -- reversal queued. The second load must issue no duplicate.
            w:flush();reload();t.frame()
            assert(#w.queue==1)
            reload();t.frame()
            assert(#w.queue==1 and w.queue[1].to:id()==tags[first].box)
            if step%8==0 then
                t.frame(6500)
                assert(not tx.busy() and #w.queue==1)
                reload();t.frame()
                assert(#w.queue==1)
            end
            rollbacks=rollbacks+1
        else
            first,second=second,first
            moves=moves+1
        end
        t.settle();reload();t.frame()
        verify()
    end
    local function equip(obj)
        t.open()
        t.gui:Action_Equip(obj,"actor_bag")
        t.settle()
        assert(t.slots[13]==obj)
        t.hide()
    end
    local function release(step)
        equip(t.objs[803])
        assert(not E.inventory_tetris_crafting.eligible(803,t.objs[803]:section(),t.actor:id()))
        assert(math.abs(t.mass()-baseline)<.0001)
        local safety=E.inventory_tetris_profiles.safety_config()
        local read=t.mb.get_data
        if step==2 then
            -- Installed binder, temporarily missing record. Default preflight
            -- cancels before dispatch. The optional check applies only to
            -- descendants, so an opt-out can move this sealed case.
            t.mb.get_data=function(id) if id~=813 then return read(id) end end
            t.fire("actor_on_item_use",t.qr)
            t.frame();t.frame()
            assert(not t.marker() and not tx.busy() and not next(w.queue))
            assert(t.slots[13]==t.objs[803] and t.objs[801]:parent()==t.actor)
            safety.verify_nested_magazines=false
        end
        t.fire("actor_on_item_use",t.qr)
        if step==1 then
            -- Let all public cargo arrive. While the nested magazine reads
            -- back with a different load, no marker may be published.
            t.frame();t.frame()
            assert(#w.queue==1 and w.queue[1].item==t.objs[803])
            w:flush();t.frame()
            assert(#w.queue>0)
            w:flush()
            local actual=load.loaded
            load.loaded=#actual==0 and {"ammo"} or {"other_ammo","ammo","ammo"}
            t.frame();t.frame()
            assert(tx.busy() and not t.marker() and #w.queue==0,"published a changed nested magazine")
            assert(tx.status():find("magazine #813",1,true))
            load.loaded=actual
            local old=w.server[813].parent_id
            w.server[813].parent_id=t.actor:id()
            t.frame()
            assert(tx.busy() and not t.marker() and #w.queue==0,"ignored a changed nested owner")
            assert(tx.status():find("nested storage #801",1,true))
            w.server[813].parent_id=old
        end
        t.settle()
        if step==2 then
            t.mb.get_data=read
            safety.verify_nested_magazines=true
        end
        local id=assert(t.marker())
        verify_labels()
        assert(not store.label(id,"inv_backpack"))
        local public=w.boxes[id]
        if check_release then check_release(id) end
        local locker=assert(store.record(id)).box
        assert(w.server[803].parent_id==locker and not public.children[803])
        assert(not E.inventory_tetris_crafting.eligible(803,t.objs[803]:section(),locker))
        assert(public.children[801] and not public.children[802] and not public.children[813] and not public.children[825]
            and not public.children[826] and not public.children[827])
        local inner=tags[802].box
        if step%3==0 then t.objs[inner]=nil end
        reload();t.frame()
        assert(t.marker()==id and store.intact(store.record(801)))
        verify_labels()
        if check_release then check_release(id) end
        assert(not E.inventory_tetris_crafting.eligible(803,t.objs[803]:section(),locker))
        t.objs[inner]=w.boxes[inner]
        for _,obj in pairs(public.children) do public:transfer_item(obj,t.actor) end
        if rng then
            if random(3)==1 then reload();t.frame(6500) end
            assert(t.marker()==id and not t.slots[13])
            w.defer_take_callback=random(2)==1
            deliver(#w.queue)
            if w.defer_take_callback then
                if random(2)==1 then t.frame(550) end
                t.fire("actor_on_item_take_from_box",public,t.objs[801])
                w.defer_take_callback=false
            end
        else w:flush() end
        if step==2 then
            -- Empty public loot can be observed one tick before the
            -- callback. Reload after validation but before shell dispatch.
            if not tx.busy() then t.frame(550) end
            assert(tx.busy() and not next(w.queue))
            local job=reload().inventory_tetris_storage.job
            assert(job.kind=="release" and job.new and not job.returns and job.phase=="store")
            assert(t.marker()==id and not next(w.queue))
        elseif step%2==0 then reload() end
        t.frame(550)
        if step%5==0 then
            t.frame()
            assert(#w.queue==1 and w.queue[1].item==t.objs[803])
            if step%10==0 then
                -- Keep the actual request in flight past a timeout and
                -- ask to reclaim again, including after a reload.
                t.frame(6100);t.frame(6100)
                assert(store.record(id).return_pending)
                reload()
                assert(not E.inventory_tetris_crafting.eligible(803,t.objs[803]:section(),w.server[803].parent_id))
                E.inventory_tetris_release.request(id)
                t.frame(500)
                assert(not tx.busy() and #w.queue==1)
            else
                w:flush()
                reload() -- shell received, marker still present
            end
        end
        t.settle();t.frame(500)
        assert(not t.marker() and t.slots[13]==t.objs[803] and not w.boxes[id])
        verify_labels()
        assert(not E.inventory_tetris_crafting.eligible(803,t.objs[803]:section(),t.actor:id()))
        assert(math.abs(t.mass()-baseline)<.0001)
        equip(original)
        reload();t.frame()
        verify()
        releases=releases+1
    end
    for step=1,rounds do
        transfer(step)
        release(step)
    end
    dofile("tests/release_pair.lua")(t,equip,seed_value and seed_value%2==1)
    verify()
    print(string.format("PASS endurance %d nested rig loaded pouch swaps, %d interrupted pouch swaps",swaps,reversed))
    print(string.format("PASS endurance %d nested moves, %d interrupted reversals, %d Quick Releases, %d reloads",
        moves,rollbacks,releases,reloads))
end
