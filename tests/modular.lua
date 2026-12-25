-- Continue with the same locked magazine, three medical items and loose
-- rounds from the Smersh fixture. The three rigs have different base widths.
return function(t,actual,fit,aim,reload)
    local E,w,a,store=t.E,t.world,t.a,t.store
    local gear,access,tx=E.inventory_tetris_equipment,E.inventory_tetris_access,t.tx
    local function state() return a.inventory_tetris_state end
    local function move(from,to,expected)
        local ok,why=E.inventory_tetris_mounts.move(a,state(),from,to)
        assert((not not ok)==expected,why)
        if not expected then assert(not tx.busy() and not next(w.queue)) end
        t.settle();t.frame(300)
        actual()
    end
    local function check_rig(sec,cap,left,right)
        local s=state()
        assert(gear.rig():section()==sec and s.board.rig.capacity==cap)
        for side,enabled in pairs({left=left,right=right}) do
            assert((s.targets[side]~=nil)==enabled)
            if not enabled then assert(not s.slot_pool[side].edge.shown,"lingering "..side) end
        end
        actual()
    end

    local field=t.popup(t.objs[838])
    assert(state().window.mounts.left and not state().window.mounts.right)
    move({id=832,side="right"},{view=field,side="left"},false)
    move({id=837,side="left"},{view=field,side="left"},true)
    assert(store.record(838).items[817].x==9 and not access.accessible(t.objs[817]))
    local assault=t.popup(t.objs[839])
    move({view=field,side="left",id=837},{view=assault,side="right"},false)
    move({id=836},{view=assault,side="left"},false)
    move({id=836},{view=assault,side="right"},true)
    move({id=832,side="right"},{view=assault,side="left"},true)
    assert(store.record(839).items[813].x==11 and store.record(839).items[822].x==13)
    assert(not t.carried[813] and store.pinned(813))
    reload()
    fit("rig",839)
    check_rig("it_rig_assault_mk2",32,true,true)
    assert(access.ready_mag(t.objs[813]) and t.lookup(813).x==11 and t.lookup(822).x==13)
    assert(t.lookup(822).y==2 and #t.lookup(822).ids==3)

    -- The forward leg accepts a magazine. The reverse leg must refuse
    -- medical on Assault left, both in the preview and on mouse-up.
    aim("left");t.key(1,true);aim("right")
    assert(state().targets.right.edge.rgb[2]==225)
    t.key(1,false)
    assert(not tx.busy() and not next(w.queue) and gear.mounted_object("left"):id()==832)
    fit("right")
    move({side="left",id=832},{side="right"},true)
    assert(t.lookup(813).x==13 and access.ready_mag(t.objs[813]))
    reload()
    fit("rig",838)
    check_rig("it_rig_field_mk2",22,true,false)
    assert(t.lookup(817).x==9 and access.accessible(t.objs[817]) and not t.carried[813])
    fit("left",836)
    assert(store.record(837).items[817].x==2 and t.lookup(822).x==8)

    assault=t.popup(t.objs[839])
    local win=state().window
    -- Move the window clear of the worn rig on the narrow test viewport.
    t.cursor(false,win.x+90,win.y+10)
    t.key(1,true)
    t.cursor(false,505,130)
    t.key(1,false)
    local function drag_right(valid)
        aim("left");t.key(1,true)
        assert(state().take and state().take.id==836)
        local right=win.mounts.right
        t.cursor(false,win.x+right.x+5,win.y+right.y+5)
        assert(win.mounts.left.fit==false and right.fit==valid)
        assert(win.mounts.left.rim.rgb[2]==225 and right.rim.rgb[2]==(valid and 119 or 225))
        t.key(1,false)
        assert((not not tx.busy())==valid)
        t.settle();actual()
    end
    drag_right(false)
    assert(gear.mounted_object("left"):id()==836 and store.record(839).items[813].x==13)
    move({id=832,side="right",view=assault},{side="left"},false)
    move({id=832,side="right",view=assault},{side="left",view=assault},true)
    drag_right(true)
    assert(store.record(839).items[822].x==13 and not gear.mounted(836))
    reload()
    fit("left",837)
    check_rig("it_rig_field_mk2",22,true,false)
    print("PASS worn and open Field Mk II/Assault Mk II loaded swaps, reverse rejection, drag feedback and stable side offsets")

    local armor=t.popup(t.objs[801])
    assert(t.storage.quick_deposit(a,state(),nil,{view=armor,board=armor.board},t.lookup(839)))
    t.settle();t.hide()
    t.fire("actor_on_item_use",t.qr);t.settle()
    local marker=assert(t.marker())
    local public=w.boxes[marker]
    assert(public.children[801] and store.record(801).items[839])
    for _,id in ipairs({838,837,817,839,832,813,836,822,823,824}) do assert(not public.children[id]) end
    t.reload();t.frame()
    assert(t.marker()==marker and gear.mounted(837) and not t.carried[813])
    for _,obj in pairs(public.children) do public:transfer_item(obj,t.actor) end
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and store.intact(store.record(801)))
    t.open();actual()
    armor=t.popup(t.objs[801])
    local rig=armor.board.items[1]
    local x,y,turn=E.inventory_tetris_shortcuts.vacancy(state().board,rig,false)
    assert(t.storage.transfer(a,state(),armor,rig,false,x,y,turn,false))
    t.settle();reload()
    fit("rig",839)
    reload()
    check_rig("it_rig_assault_mk2",32,true,true)
    assert(store.pinned(813) and access.ready_mag(t.objs[813]) and t.lookup(813).x==11)
    assert(access.accessible(t.objs[824]) and t.lookup(822).x==13 and #t.lookup(822).ids==3)
    assert(store.record(838).items[817].x==9 and not access.accessible(t.objs[817]))
    fit("rig",840)
    check_rig("it_rig_patrol",12,false,false)
    assert(not t.carried[813] and store.record(839).items[813].x==11 and store.pinned(813))
    print("PASS Quick Release with worn Field, nested Assault, locked mixed mag, loaded medical and Patrol switch")

    -- Simulate a restart with the Assault right mount removed and its
    -- left mount limited to small sleeves. Keep both original IDs intact.
    local profiles=E.inventory_tetris_profiles
    local allowed,expanded=profiles.mount_allowed,profiles.expanded
    local ini=dofile("tests/ini.lua")
    local revised=setmetatable({ini_file=function(file)
        if file:match("pouches") then
            return ini(file,{rig_mounts={it_rig_assault_mk2="left"},mount_left={it_rig_assault_mk2="section:it_pouch_small"}})
        end
        return E.ini_file(file)
    end},{__index=E})
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_profiles.script")),revised)()
    revised.init()
    profiles.mount_allowed,profiles.expanded=revised.mount_allowed,revised.expanded
    reload()
    assault=t.popup(t.objs[839])
    assert(assault.board.capacity==32 and state().window.mounts.right.id==836)
    dofile("tests/inspection.lua")(t,aim).window(false,true)
    move({id=836,side="right",view=assault},{},true)
    assert(not state().window.mounts.right and store.record(836).count==3)
    move({id=836},{side="right",view=assault},false)
    reload()
    fit("rig",839)
    check_rig("it_rig_assault_mk2",28,true,false)
    assert(t.lookup(813).x==11 and store.pinned(813) and access.ready_mag(t.objs[813]))
    fit("left")
    move({id=832},{side="left"},false)
    assert(store.record(832).items[813].x==1 and not t.carried[813] and store.pinned(813))
    fit("left",831)
    reload()
    check_rig("it_rig_assault_mk2",26,true,false)
    assert(gear.mounted(831) and store.record(836).count==3 and store.record(832).items[813])
    profiles.mount_allowed,profiles.expanded=allowed,expanded
    print("PASS changed LTX after save, retired loaded mounts, original cargo and section-only replacement")
end
