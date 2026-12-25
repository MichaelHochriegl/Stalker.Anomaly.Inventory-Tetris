-- Exercise mount gestures and asynchronous ownership changes on real
-- GAMMA inventory code, keeping the same server IDs across each reload.
return function(t)
    local E,w,a,store,mb=t.E,t.world,t.a,t.store,t.mb
    local gear,access,layout=E.inventory_tetris_equipment,E.inventory_tetris_access,E.inventory_tetris_layout
    local cfg=E.inventory_tetris_profiles.expansion_config()
    local function state() return a.inventory_tetris_state end
    local function aim(side)
        local u=assert(state().targets[side],side)
        a:Scroll_SetPos(0,true)
        t.cursor(false,a.st.ox+u.x+3,a.st.oy+u.y+4)
        assert(E.inventory_tetris_slots.target(a,state())==side)
    end
    local function fit(side,id)
        if id then
            local it=assert(t.lookup(id),id)
            t.start(it.x,it.y,layout.location(it))
        end
        aim(side)
        if id then t.key(1,false) else t.key(2,true);t.key(2,false) end
        t.settle()
        assert(state().targets[side].object==id,side.." expected "..tostring(id))
    end
    local function move(id,x,y,ok)
        local it=assert(t.lookup(id))
        t.start(it.x,it.y,layout.location(it))
        t.release(x,y,ok,true)
        t.frame()
        if ok then assert(t.lookup(id).rig and t.lookup(id).x==x) end
    end
    local function reload()
        t.hide();local save=t.reload();t.frame();t.settle();t.open()
        assert(not store.blocked() and not t.tx.busy())
        return save
    end
    local function audit()
        local lines,n=E.inventory_tetris_diagnostics.report()
        assert(n==0,table.concat(lines,"\n"))
        for _,r in store.records() do assert(store.intact(r)) end
        assert(not next(w.queue))
        assert(table.concat(mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
    end
    local original=E.SYS_GetParam
    E.SYS_GetParam=function(t,sec,k,def)
        if sec=="mag" and k=="inv_grid_height" then return 2 end
        if sec=="mag" and k=="max_mag_size" then return 30 end
        return original(t,sec,k,def)
    end
    local mag=t.objs[813]
    t.body:transfer_item(mag,t.actor);w:flush()
    mb.mags_storage[813]=mb.get_data(813)
    local pouch={"small","medium","large","tall","advanced","medical","utility"}
    for i,name in ipairs(pouch) do
        local item=t.obj(830+i,"it_pouch_"..name,.2)
        if arg[4]=="backpacks" then
            dofile("tests/backpack_finds.lua")(t,tonumber(arg[6])%2==1,item:id(),"pouch",2*i+1,6)
        else w:spawn(item) end
    end
    t.open()
    local baseline=t.mass()
    local function actual()
        assert(math.abs(t.mass()-baseline)<.0001,t.mass().." vs "..baseline)
        audit()
    end
    fit("rig",802)
    assert(state().board.rig.capacity==19)
    for i,cap in ipairs({2,4,4,3,6,4,4}) do
        fit("left",830+i)
        local grid=state().board.rig
        assert(grid.capacity==19+cap and not t.lookup(830+i) and gear.mounted(830+i))
        assert(not t.storage.open(830+i,t.objs[830+i]:section()))
        assert(not E.inventory_tetris_packs.contents()[830+i])
        fit("left")
        assert(state().board.rig.capacity==19 and t.lookup(830+i))
    end
    print("PASS all seven Smersh pouch gestures, hidden shells, original IDs and capacity removal")
    fit("left",835)
    fit("right",836)
    local g=state().board.rig
    assert(g.capacity==29 and g.profile.large==nil)
    assert(not layout.inside(g,{sec="mag",w=2,h=1},9,1,false))
    assert(not layout.inside(g,{sec="mag",w=1,h=2},11,1,false))
    assert(not layout.inside(g,{sec="medkit",w=1,h=1},9,1,false))
    assert(t.lookup(813).h==2)
    move(813,9,1,true)
    move(822,11,2,true)
    assert(access.ready_mag(mag) and access.accessible(t.objs[822]))
    assert(store.toggle_lock({ids={813},sec="mag"}))
    reload()
    assert(t.lookup(813).x==9 and t.lookup(822).x==11 and store.pinned(813))
    assert(not E.inventory_tetris_packs.contents()[813])
    actual()
    local inspect=dofile("tests/inspection.lua")(t,aim)
    inspect.worn();actual()
    local function interrupt(obj,phase)
        assert(E.inventory_tetris_pouches.change(a,state(),"left",obj))
        t.hide()
        t.frame()
        if obj then t.frame() end
        assert(#w.queue==1 and w.queue[1].item==mag)
        local save=t.reload()
        local job=save.inventory_tetris_storage.job
        assert(job.phase==phase and job.pending_mount[813])
        t.frame()
        assert(t.tx.busy() and #w.queue==1,"lost in-flight operation")
        t.frame(6500)
        assert(t.tx.busy() and #w.queue==1,"lost late pouch request")
        w:flush();t.frame(200)
        assert(#w.queue==1 and w.queue[1].item==mag,"missing reversal")
        t.reload();t.frame()
        t.frame(6500)
        assert(t.tx.busy() and #w.queue==1,"duplicate or forgotten reversal")
        t.settle();t.open()
        assert(not store.blocked() and not t.tx.busy())
        actual()
    end
    interrupt(nil,"store")
    assert(gear.mounted(835) and t.carried[813] and access.ready_mag(mag) and not store.record(835))
    assert(t.lookup(813).x==9)
    cfg.allow_loaded_removal=false
    assert(not E.inventory_tetris_pouches.change(a,state(),"left",nil))
    cfg.allow_loaded_removal=true
    fit("left")
    assert(t.lookup(822).x==11 and store.record(835).items[813].x==1)
    assert(not access.ready_mag(mag) and not t.carried[813] and store.pinned(813))
    actual()
    reload()
    local view=t.popup(t.objs[835])
    assert(view.board.capacity==6 and view.board.items[1].ids[1]==813)
    assert(not t.storage.accepts_item(view,t.lookup(822)))
    t.hide();t.open()
    cfg.allow_loaded_attachment=false
    assert(not E.inventory_tetris_pouches.change(a,state(),"left",t.objs[835]))
    cfg.allow_loaded_attachment=true
    interrupt(t.objs[835],"retrieve")
    assert(not gear.mounted(835) and not t.carried[813] and store.record(835).items[813].x==1)
    local room=mb.room_in_pouch
    mb.room_in_pouch=function() return false end
    assert(E.inventory_tetris_pouches.change(a,state(),"left",t.objs[835]))
    t.settle()
    assert(not gear.mounted(835) and not t.carried[813] and store.record(835).items[813].x==1)
    assert(state().board.rig.capacity==23 and t.lookup(822).x==11)
    mb.room_in_pouch=room
    actual()
    print("PASS save during mount, removal and compensation, no double send and binder refusal")
    fit("left",835)
    assert(access.ready_mag(mag) and t.lookup(813).x==9 and not store.record(835))
    actual()
    print("PASS loaded pouch detach, browser, mount filters, independent positions, carried state and lock")
    t.hide()
    local stamp=gear.saved().mounts.left.key
    E.se_save_var(835,nil,"inventory_tetris_mount_key",nil)
    t.fire("actor_on_item_use",t.qr)
    assert(not t.tx.busy() and not t.marker() and not next(w.queue) and t.slots[13])
    E.se_save_var(835,nil,"inventory_tetris_mount_key",stamp)
    t.fire("actor_on_item_use",t.qr);t.settle()
    local marker=assert(t.marker())
    local public=w.boxes[marker]
    for _,id in ipairs({802,835,836,813,822}) do assert(not public.children[id] and t.objs[id]:parent()==t.actor) end
    t.reload();t.frame()
    for _,o in pairs(public.children) do public:transfer_item(o,t.actor) end
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and gear.mounted(835) and gear.mounted(836))
    t.open();actual()
    assert(E.inventory_tetris_rigs.change(a,state(),nil))
    t.hide();t.frame()
    assert(#w.queue==6) -- two shells, one magazine and three stacked medkits
    w:deliver(2);w:deliver(1)
    t.reload();t.frame()
    t.settle();t.open()
    assert(gear.mounted(835) and gear.mounted(836) and access.ready_mag(mag))
    assert(t.lookup(813).x==9 and t.lookup(822).x==11)
    actual()
    fit("rig")
    assert(not t.carried[813] and store.record(802).items[835].mount=="left")
    assert(store.record(802).items[836].mount=="right" and store.record(802).items[822].x==11)
    assert(not t.lookup(835) and not t.lookup(813))
    t.hide()
    do
        local click=dofile("tests/recovery_menu.lua")(t)
        local r=store.record(802)
        local cfg=E.inventory_tetris_profiles.safety_config()
        local key=r.items[835].mount_key
        local original_weight=r.weight
        local function refused()
            local before=r.items
            assert(tonumber(click("scan"):match("^%d+"))>0)
            assert(tonumber(click("refresh"):match("skipped (%d+)"))>0)
            assert(r.items==before and r.weight==original_weight and not next(w.queue))
        end
        E.se_save_var(835,nil,"inventory_tetris_mount_key",key+500)
        refused()
        E.se_save_var(835,nil,"inventory_tetris_mount_key",key)
        r.items[813].x=11 -- magazine in a medical pouch
        refused()
        cfg.audit_pouches=false
        assert(tonumber(click("refresh"):match("skipped (%d+)"))>0)
        cfg.audit_pouches=true
        r.items[813].x=9
        local read=mb.get_data
        mb.get_data=function() return nil end
        refused()
        mb.get_data=read
        assert(click("scan"):find("^0 checks"))
        assert(click("refresh"):find("skipped 0"))
        print("PASS MCM validates both mounts, stamp, filters, magazine binding and recovery with logging off")
    end
    reload()
    inspect.stored();actual()
    local v=t.popup(t.objs[802])
    assert(v.board.capacity==29 and #v.board.items==2 and v.board.cells[1][9].ids[1]==813)
    assert(v.board.cells[2][11].ids[1]==822)
    inspect.window(false);actual()
    dofile("tests/mounts.lua")(t,actual,fit,aim)
    t.hide();t.open()
    actual()
    local case=t.popup(t.objs[801])
    assert(t.storage.quick_deposit(a,state(),nil,{view=case,board=case.board},t.lookup(802)))
    t.settle();t.hide()
    assert(store.record(801).items[802] and store.intact(store.record(801)))
    local placement=store.record(802).items[813]
    local x=placement.x
    placement.x=20
    t.fire("actor_on_item_use",t.qr)
    assert(not t.tx.busy() and not t.marker() and not next(w.queue) and t.slots[13])
    placement.x=x
    print("PASS Quick Release rejected orphaned lane nested in armor case before removing backpack")
    t.fire("actor_on_item_use",t.qr);t.settle()
    public=w.boxes[assert(t.marker())]
    assert(public.children[801] and not public.children[802] and not public.children[835] and not public.children[813])
    -- Work directly inside the marked stash. A removed loaded pouch
    -- becomes its own public root. Reload while it is still there.
    local function marker_rig(check)
        t.loot(public)
        t.gui:InitProperties(t.objs[801],"npc_bag")
        t.menu.clicked=assert(t.menu.entries.st_it_open)
        t.U.UICellProperties.OnListItemDbClicked(t.menu)
        t.frame(300)
        local armor=assert(state().window).view
        if check then inspect.nested(armor.board.items[1]) end
        local v=assert(t.storage.enter(armor,armor.board.items[1]))
        t.frame(300)
        assert(v.path[1].source.kind=="release" and v.path[2].id==802)
        return v
    end
    local v=marker_rig(true)
    inspect.window(true)
    local mounts=E.inventory_tetris_mounts
    local src=v.path[1].source
    assert(mounts.move(a,state(),{id=835,view=v,side="left"},{public=src}))
    t.settle();t.hide();t.reload();t.frame()
    assert(t.marker()==src.id and public.children[835] and not public.children[813] and store.pinned(813))
    assert(store.record(835).items[813] and not t.carried[813] and store.intact(store.record(801)))
    v=marker_rig()
    assert(mounts.move(a,state(),{id=835,public=v.path[1].source},{view=v,side="left"}))
    t.settle();t.hide()
    assert(not public.children[835] and store.record(802).items[813].x==9 and not store.record(835))
    print("PASS manage locked magazine pouch in a Quick Release armor case before and after reload")
    t.reload();t.frame()
    for _,o in pairs(public.children) do public:transfer_item(o,t.actor) end
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and store.intact(store.record(801)))
    t.open()
    case=t.popup(t.objs[801])
    local rig=case.board.items[1]
    local x,y,turn=E.inventory_tetris_shortcuts.vacancy(state().board,rig,false)
    assert(t.storage.transfer(a,state(),case,rig,false,x,y,turn,false))
    t.settle();t.hide();t.open()
    fit("rig",802)
    assert(t.lookup(813).x==9 and t.lookup(822).x==11 and gear.mounted(835) and gear.mounted(836))
    assert(access.ready_mag(mag) and store.pinned(813))
    actual()
    print("PASS Quick Release excludes worn mounts and returns nested armor case, rig, loaded pouches and mixed magazine")
    fit("right")
    local medical=store.record(836)
    assert(medical.count==3 and medical.items[822].x==1 and medical.items[824].y==2)
    assert(not access.accessible(t.objs[822]) and access.ready_mag(mag))
    cfg.allow_unequipped_open=false
    assert(not t.storage.open(836,t.objs[836]:section()))
    cfg.allow_unequipped_open=true
    fit("left")
    t.hide()
    t.fire("actor_on_item_use",t.qr);t.settle()
    public=w.boxes[assert(t.marker())]
    assert(public.children[835] and public.children[836] and not public.children[813] and not public.children[822])
    t.reload();t.frame()
    for _,o in pairs(public.children) do public:transfer_item(o,t.actor) end
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and store.record(835).items[813] and store.record(836).count==3)
    t.open();actual()
    fit("right",835);fit("left",836)
    assert(t.lookup(813).x==11 and t.lookup(822).x==9)
    assert(t.lookup(822).y==2 and #t.lookup(822).ids==3 and access.accessible(t.objs[824]))
    reload()
    assert(access.ready_mag(mag) and store.pinned(813) and t.lookup(813).x==11)
    assert(t.gui:Action_Drop(t.objs[835],"actor_bag")==false)
    assert(t.gui:Action_Move(t.objs[836],"actor_bag")==false)
    actual()
    print("PASS opposite-side remount, three physical medical items, field access and shell protection")
    fit("left")
    local utility=t.popup(t.objs[837])
    local ammo=t.lookup(817)
    assert(not t.storage.accepts_item(utility,t.lookup(813)))
    assert(t.storage.transfer(a,state(),utility,ammo,true,2,2,false,false))
    t.settle();t.hide();t.open()
    assert(not access.accessible(t.objs[817]))
    fit("left",837)
    assert(t.lookup(817).x==10 and t.lookup(817).y==2 and access.accessible(t.objs[817]))
    aim("rig");t.frame(E.inventory_tetris_profiles.tooltip_config().delay_ms+1)
    local contents=state().tip.data.mounts
    assert(contents.left.rows[1].quantity=="x"..(30*#t.lookup(817).ids))
    assert(contents.right.rows[1].quantity=="3/30 mixed")
    assert(access.ready_mag(mag) and t.lookup(813).x==11)
    actual()
    print("PASS detached utility deposit, ready rounds on mounting, magazine exclusion and other lane unchanged")
    -- Assault Mk II takes two short sleeves, so transfer the same locked
    -- mixed magazine into a medium pouch before continuing the swaps.
    move(813,1,1,true)
    fit("right")
    fit("right",832)
    move(813,11,1,true)
    assert(access.ready_mag(mag) and store.pinned(813))
    t.hide()
    w:spawn(t.obj(838,"it_rig_field_mk2",1.65))
    w:spawn(t.obj(839,"it_rig_assault_mk2",2.3))
    w:spawn(t.obj(840,"it_rig_patrol",.9))
    baseline=baseline+4.85
    t.open()
    dofile("tests/modular.lua")(t,actual,fit,aim,reload)
    t.hide()
    E.SYS_GetParam=original
    mb.mags_storage[813],t.carried[813]=nil,nil
end
