-- Real bag keyboard and native loot handlers, with delayed engine receipts.
return function(t)
    local E,w,a,gui=t.E,t.world,t.a,t.gui
    local gear,layout,store=E.inventory_tetris_equipment,E.inventory_tetris_layout,t.store
    local src=gui.CC.npc_bag
    local sys=E.SYS_GetParam
    E.SYS_GetParam=function(k,sec,name,def)
        if sec=="mag" and name=="inv_grid_height" then return 2 end
        if sec=="it_rig_smersh" or sec=="it_pouch_advanced" then
            if name=="inv_grid_width" then return sec=="it_rig_smersh" and 2 or 1 end
            if name=="inv_grid_height" then return sec=="it_rig_smersh" and 3 or 2 end
        end
        return sys(k,sec,name,def)
    end
    local function state() return a.inventory_tetris_state end
    local function aim(slot)
        local u=assert(state().targets[slot],slot)
        a:Scroll_SetPos(0,true)
        t.cursor(false,a.st.ox+u.x+3,a.st.oy+u.y+4)
        assert(E.inventory_tetris_slots.target(a,state())==slot)
    end
    local function equip(slot,id)
        local it=assert(t.lookup(id))
        t.start(it.x,it.y,false)
        aim(slot)
        t.key(1,false)
        t.settle()
        assert(state().targets[slot].object==id)
    end
    local function grab(slot)
        aim(slot)
        t.key(1,true)
        assert(state().take and state().take.id)
    end
    local function position(id,x,y,turned)
        local it=assert(t.lookup(id),id)
        assert(not it.rig and it.x==x and it.y==y and (not not it.rotated)==turned,
            string.format("expected %d,%d, got %d,%d",x,y,it.x,it.y))
    end
    local function land(slot,id,x,y,turned)
        grab(slot)
        local d=state().take
        assert(d.dx==0 and d.dy==0)
        if turned then t.key(19,true);t.key(19,false) end
        local col=turned and d.item.h-1 or 0
        assert(d.dx==col and d.dy==0)
        t.hover(x+col,y,false)
        local p=assert(state().last_preview,"missing slot landing preview")
        assert(p.ok and p.x==x and p.y==y and not p.rig and state().preview[1]:IsShown())
        t.key(1,false)
        assert(not state().take and not state().preview[1]:IsShown())
        t.settle()
        position(id,x,y,turned)
    end
    w:spawn(t.obj(835,"it_pouch_advanced",.2))
    t.loot(t.stash)
    -- Press between frames, before the next loot-side hover pass.
    local ci=src.cell[src.indx_id[807]]
    local pos=ci.cell:GetWndPos()
    t.cursor(true,src.st.ox+pos.x+3,src.st.oy+pos.y+3)
    src.hover.idx=false
    assert(src:GetCell_Focused(true)==ci)
    t.key(1,true)
    assert(state().loot and state().loot.item.ids[1]==807,"first mouse-down missed live source")
    src.hover.idx=false
    -- Force a real invalidation too. The held source is independent.
    t.fire("actor_item_to_ruck",t.objs[800])
    gui.tg_info=1
    a:Update()
    gui.tg_info=nil
    t.hover(12,4,false)
    gui.update_info=true
    a:Update()
    assert(state().last_preview and state().last_preview.ok and state().preview[1]:IsShown())
    -- A ruck notification between the last preview and mouse-up can
    -- coincide with GAMMA scheduling its weight/price refresh.
    t.fire("actor_item_to_ruck",t.objs[800])
    assert(state().dirty and gui.update_info)
    t.key(1,false)
    assert(#w.queue==1 and w.queue[1].to==t.actor,"first drag lost during info refresh")
    w:flush();t.refresh()
    position(807,12,4,false)
    t.hide()
    print("PASS first stash drag through native info refresh to exact backpack cell")
    -- A projected closed case is rebuilt under a motionless cursor. It
    -- must not poison a later deliberate release over empty backpack cells.
    t.loot(t.stash)
    local held=t.drag(804)
    local target=assert(t.lookup(800))
    t.hover(target.x,target.y,false)
    assert(state().loot.last and state().loot.last.shell==target)
    t.fire("actor_item_to_ruck",t.objs[800])
    a:Update()
    assert(not state().last_preview and state().loot.blocked_point)
    t.key(1,false)
    assert(#w.queue==0 and not gui.item_in_hold and not t.tx.busy())
    assert(t.drag(held)==held)
    t.hover(target.x,target.y,false)
    t.fire("actor_item_to_ruck",t.objs[800])
    a:Update()
    t.hover(13,4,false)
    assert(state().last_preview.ok and not state().last_preview.direct)
    t.key(1,false)
    assert(#w.queue==1 and w.queue[1].item==t.objs[held],"green grid drop rejected after crossing rebuilt case")
    w:flush();t.refresh()
    position(held,13,4,false)
    t.hide()
    print("PASS green stash drop after crossing a refreshed case")
    -- Another pickup reaches the ruck after a rotated green preview.
    -- Neither native hit testing nor a later mouse position owns this drop.
    -- SortingPlus uses the icon axis for incremental AddItem.
    local axis=E.utils_xml.get_item_axis
    E.utils_xml.get_item_axis=function(sec,...)
        if sec=="it_pouch_advanced" or sec=="mag" then return {w=1,h=2} end
        return axis(sec,...)
    end
    t.actor:transfer_item(t.objs[835],t.stash); w:flush()
    t.loot(t.stash)
    local function turn()
        assert(t.drag(835,false,.65,.8)==835)
        assert(state().loot.dy==1 and not state().loot.centered)
        t.hover(12,7,false)
        t.key(19,true);t.key(19,false)
        local p=assert(state().last_preview)
        assert(p.ok and p.rot and p.x==12 and p.y==7 and not p.rig)
    end
    local options=E.inventory_tetris_profiles.loot_config()
    local checked,dispatched=0,0
    local cond,move=gui.Cond_Move,gui.Action_Move
    function gui:Cond_Move(...)
        checked=checked+1
        return cond(self,...)
    end
    function gui:Action_Move(...)
        dispatched=dispatched+1
        return move(self,...)
    end
    local function wait_for_sort()
        turn()
        src.deferred=true
        t.key(1,false)
        assert(not gui.item_in_hold and not src.hold.idx and #w.queue==0)
        a:Update()
        src.deferred=nil
    end
    local function untouched()
        a:Update();a:Update()
        assert(#w.queue==0 and dispatched==0 and t.stash.children[835] and not E.inventory_tetris_loot.requested(835))
    end
    assert(options.grid_wait_ms==350)
    options.grid_wait_ms=0
    wait_for_sort();untouched()
    options.grid_wait_ms=350
    wait_for_sort();t.frame(351);untouched()
    wait_for_sort();t.key(8,true);t.key(8,false);untouched()
    wait_for_sort();t.hide();t.loot(t.stash);untouched()
    wait_for_sort()
    w.server[835].parent_id=t.body:id()
    a:Update()
    w.server[835].parent_id=t.stash:id()
    untouched()
    wait_for_sort();t.hidden(835);a:Update();t.hidden(nil);untouched()
    wait_for_sort();t.fire("server_entity_on_unregister",{id=835});untouched()
    wait_for_sort()
    local other=assert(t.lookup(807))
    assert(layout.move(state().board,other,13,7,false,false))
    untouched()
    assert(layout.move(state().board,other,12,4,false,false))
    -- A case appearing under the last green rectangle is not a request
    -- for a direct deposit, even before a new preview has been drawn.
    turn()
    local case=assert(t.lookup(800))
    local x,y=case.x,case.y
    assert(layout.move(state().board,case,12,7,false,false))
    t.key(1,false)
    assert(not gui.item_in_hold and not t.tx.busy())
    assert(layout.move(state().board,case,x,y,false,false))
    untouched()
    wait_for_sort()
    local cell=src.cell[src.indx_id[835]]
    cell.ID=held
    a:Update()
    cell.ID=835
    untouched()
    assert(checked==0)
    wait_for_sort();t.veto(835);a:Update();t.veto(nil);untouched()
    assert(checked==1,"native veto bypassed or retried")
    local send=gui.Action_Move
    local refused=0
    gui.Action_Move=function() refused=refused+1 return false end
    wait_for_sort();a:Update();gui.Action_Move=send;untouched()
    assert(checked==2 and refused==1,"native action retried")
    -- The ruck callback can precede both the list addition and update_info.
    turn()
    w:spawn(t.obj(837,"early_pickup",.1))
    t.fire("actor_item_to_ruck",t.objs[837])
    gui.update_info=false
    t.key(1,false)
    t.veto(835);t.refresh();a:Update();t.veto(nil);untouched()
    assert(checked==3,"player list rebuild swallowed the released drag")
    print("PASS guarded green drop cancellation, expiry, close, search, unregistration, occupied cells, reuse and veto")
    -- 807 and the medkit already occupy 12-13,4. Box in both sides
    -- and the bottom. Only the two horizontal cells remain.
    for id=838,841 do w:spawn(t.obj(id,"blocker_"..id,.001)) end
    t.refresh()
    for i,cell in ipairs({{11,5},{14,5},{12,6},{13,6}}) do
        local it=assert(t.lookup(837+i))
        t.start(it.x,it.y,false)
        t.release(cell[1],cell[2],true,false)
    end
    -- Grab the upper part of the pouch and check both ends on an
    -- unobstructed row, then the assisted position in the tight gap.
    assert(t.drag(835,false,.25,.15)==835)
    local grip=state().loot
    assert(grip.dy==0 and math.abs(grip.gy-.3)<.001)
    src:On_Drag(false,src.hold.tg+200)
    t.hover(17,5,false)
    t.key(19,true);t.key(19,false)
    assert(grip.dx==1 and grip.dy==0 and state().last_preview.x==16)
    t.key(19,true);t.key(19,false)
    assert(grip.dx==0 and grip.dy==0 and state().last_preview.x==17)
    t.key(19,true);t.key(19,false)
    t.hover(14,5,false)
    assert(not state().last_preview.ok)
    gui.update_info=true
    t.hover(12,5,false)
    assert(state().last_preview.ok and state().last_preview.x==12,"stale red outline while updating info")
    local pane=state().panes[false]
    local ico=src.hold.ico
    src:On_Drag(false,src.hold.tg+210)
    assert(ico:IsShown() and ico:GetHeading()~=0)
    assert(math.abs(ico.x-(a.st.ox+pane.left+12*pane.dx))<.001)
    assert(math.abs(ico.y-(a.st.oy+pane.top+4.5*pane.dy))<.001)
    gui.update_info=false
    t.hover(13,5,false)
    local outline=assert(state().last_preview)
    assert(outline.ok and outline.x==12 and outline.y==5 and outline.rot,"missed right half of tight gap")
    gui.update_info=true
    w:spawn(t.obj(836,"other_pickup",.1))
    t.fire("actor_item_to_ruck",t.objs[836])
    a:Update()
    assert(state().last_preview.ok and state().last_preview.x==12 and state().loot.grid.dx==1)
    t.key(1,false)
    assert(ico:GetHeading()==0 and not ico:IsShown())
    assert(not gui.item_in_hold and not src.hold.idx and #w.queue==0)
    t.cursor(false,3,7)
    t.refresh();a:Update()
    assert(#w.queue==1 and w.queue[1].item==t.objs[835],"lost rotated drop across delayed pickup")
    assert(checked==4 and dispatched==1)
    gui.Cond_Move,gui.Action_Move=cond,move
    w:flush();t.refresh()
    position(835,12,5,true)
    assert(t.notifications[835]==1)
    -- Outbound over a native list there is no grid to snap to.
    -- The right square stays under the cursor even outside the list.
    t.start(13,5,false)
    a:On_Drag(false,a.hold.tg+200)
    t.cursor(true,20,20)
    assert(state().drag.dx==1 and not state().last_preview)
    local pitch=(pane.dy-pane.gapy)*E.inventory_tetris_profiles.field().icon_scale/100
    assert(a.hold.ico:GetHeading()~=0 and math.abs(a.hold.ico.h-2*pitch)<.001)
    assert(math.abs(a.hold.ico.x+pitch*state().ratio/2-20)<.001)
    t.key(1,false)
    assert(not state().drag and a.hold.ico:GetHeading()==0)
    print("PASS both halves of a surrounded gap during rotation, info update and delayed release")
    t.hide()
    print("PASS green rotated drop keeps its cell across a delayed pickup and cursor movement")
    t.open()
    equip("rig",802)
    grab("rig")
    t.hover(15,7,false)
    assert(not state().last_preview.ok or state().last_preview.x~=15,"rig crossed Combat seam")
    t.key(12,true);t.key(12,false)
    land("rig",802,13,7,false)
    equip("rig",802)
    equip("left",835)
    -- Use actual mixed magazine rounds in the fitted lane.
    t.hide()
    t.mb.mags_storage[813]=t.mb.get_data(813)
    t.loot(t.body)
    t.drag(813,false,.4,.85)
    assert(state().loot.dy==1)
    t.hover(9,2,true)
    local mark=assert(state().last_preview)
    assert(mark.ok and mark.rig and mark.x==9 and mark.y==1)
    t.key(1,false)
    assert(#w.queue==1 and w.queue[1].item==t.objs[813])
    w:flush();t.refresh()
    local it=assert(t.lookup(813))
    assert(it.rig and it.x==9 and it.y==1,("mag at %d,%d rig=%s"):format(it.x,it.y,tostring(it.rig)))
    assert(w.server[813].parent_id==t.actor:id() and not t.body.children[813] and #w.queue==0)
    t.hide()
    t.open()
    assert(t.lookup(813).rig and E.inventory_tetris_access.ready_mag(t.objs[813]))
    print("PASS corpse magazine grabbed by lower cell into worn Smersh expansion pouch")
    grab("rig")
    t.hover(1,1,false)
    assert(state().last_preview and not state().last_preview.ok)
    t.key(1,false)
    assert(gear.rig_id()==802 and not t.tx.busy())
    land("left",835,11,7,true)
    assert(store.record(835).items[813])
    equip("left",835)
    land("rig",802,16,7,true)
    assert(store.record(802).items[813] and store.record(802).items[835])
    t.hide();t.reload();t.frame();t.settle();t.open()
    position(802,16,7,true)
    equip("rig",802)
    assert(gear.mounted(835) and t.lookup(813).x==9)
    print("PASS exact empty and loaded slot drops, invalid cell refusal, rotation and saved coordinates")
    t.hide()
    local function send()
        grab("rig")
        t.cursor(true,src.scroll.ox+8,src.scroll.oy+20)
        t.key(1,false)
        assert(not state().take and not gui.item_in_hold)
    end
    local function take()
        t.drag(802)
        aim("rig")
        t.key(1,false)
        assert(not state().loot and not gui.item_in_hold and not src.scroll_pause)
    end
    local function refresh_until_idle()
        for i=1,16 do
            w:flush()
            t.refresh()
            if not t.tx.busy() and #w.queue==0 then t.refresh();return end
        end
        error(t.tx.status())
    end
    local function worn()
        assert(gear.rig_id()==802 and gear.mounted(835) and t.lookup(813).x==9)
        assert(t.objs[802]:parent()==t.actor and not t.lookup(802) and not t.lookup(835))
        assert(t.objs[813]:parent()==t.actor and E.inventory_tetris_access.ready_mag(t.objs[813]))
        assert(store.pinned(813) and store.count(802)==0 and not state().review)
        assert(table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
    end
    local function stowed()
        assert(not gear.rig_id() and t.stash.children[802]==t.objs[802])
        local r=assert(store.record(802))
        assert(store.intact(r,nil,true) and r.items[835].mount=="left" and r.items[813].x==9)
        for _,id in ipairs({835,813}) do
            assert(w.server[id].parent_id==r.box and not t.lookup(id) and not t.stash.children[id])
        end
        assert(store.pinned(813) and not t.lookup(802) and not state().review)
    end
    t.loot(t.stash)
    assert(store.toggle_lock({ids={813},sec="mag"}))
    t.veto(802);send();t.veto(nil)
    assert(not t.tx.busy() and #w.queue==0)
    worn()
    send()
    assert(t.tx.busy(),"no direct rig deposit")
    refresh_until_idle();stowed()
    assert(src.indx_id[802] and not a.indx_id[802])
    t.veto(802);take();t.veto(nil)
    assert(not t.tx.busy() and #w.queue==0)
    stowed()
    take()
    assert(t.tx.busy() and #w.queue==1 and w.queue[1].item==t.objs[802],"no direct rig pickup")
    refresh_until_idle();worn()
    assert(a.indx_id[802] and not src.indx_id[802] and t.notifications[802]==1)
    t.hide()
    print("PASS loaded rig to stash and back, mounted locked mixed magazine and two native vetoes")
    local cfg=E.inventory_tetris_profiles.loot_config()
    t.open()
    land("left",835,11,7,false)
    t.hide();t.loot(t.stash)
    send();refresh_until_idle()
    assert(t.stash.children[802]==t.objs[802] and not gear.rig_id() and not store.record(802))
    take();refresh_until_idle()
    assert(gear.rig_id()==802 and t.notifications[802]==2 and not t.lookup(802))
    equip("left",835)
    worn()
    print("PASS empty rig with no locker across native same-session loot refreshes")
    cfg.rig_slot_transfers=false
    send()
    assert(not t.tx.busy() and #w.queue==0)
    cfg.rig_slot_transfers=true
    send();t.frame()
    assert(#w.queue==2 and t.tx.busy())
    t.hide();t.settle();t.loot(t.stash);worn()
    -- No free backpack cell is needed in either direction.
    local free=state().board.capacity-state().board.used
    t.hide()
    for i=1,free do w:spawn(t.obj(1000+i,"filler_"..i,.001)) end
    t.loot(t.stash)
    assert(state().board.used==state().board.capacity and not state().review)
    send();t.frame()
    assert(#w.queue==2)
    w:deliver(2);t.frame()
    assert(#w.queue==1 and w.queue[1].item~=t.objs[802])
    w:flush();t.frame();t.frame()
    assert(#w.queue==1 and w.queue[1].item==t.objs[802] and w.queue[1].to==t.stash)
    t.hide();t.reload();t.frame()
    assert(t.tx.busy() and #w.queue==1)
    t.settle();t.loot(t.stash);stowed()
    t.hidden(802);take();t.hidden(nil)
    assert(not t.tx.busy() and #w.queue==0)
    take()
    assert(#w.queue==1 and w.queue[1].to==t.actor)
    t.hide();t.reload();t.frame()
    assert(t.tx.busy() and #w.queue==1)
    t.settle();t.loot(t.stash);worn()
    assert(state().board.used==state().board.capacity)
    t.hide()
    print("PASS full backpack, delayed rig receipts both ways across saves, pre-dispatch close, search and config")
    E.utils_xml.get_item_axis=axis
    E.SYS_GetParam=sys
end
