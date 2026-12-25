-- GAMMA can present the same item with two different cell rectangles.
-- Load the active GRIP icon definition and Looting Takes Time's presorter.
return function(t)
    local E,src=t.E,t.gui.CC.npc_bag
    local sec="ammo_9x19_ap"
    local ltx=t.upstream("Kos' GRIP v1.6 (GAMMA Remastered Icon Pack)","configs/mod_system_zzzzzzz_GRIP_ammo.ltx")
    local body=assert(ltx:match("!%["..sec.."%]([^!]+)"))
    local icon={class="AMMO_S",kind="w_ammo"}
    for key,v in body:gmatch("(inv_grid_%w+)%s*=%s*(%d+)") do icon[key]=tonumber(v) end
    assert(icon.inv_grid_width==4 and icon.inv_grid_height==2 and icon.inv_grid_scale==2)
    local original=E.SYS_GetParam
    local original_ammo=E.IsAmmo
    E.IsAmmo=function(o) return o:section()==sec or original_ammo(o) end
    E.SYS_GetParam=function(kind,name,key,default)
        if name==sec and icon[key] then return icon[key] end
        return original(kind,name,key,default)
    end
    -- SortingPlus uses the icon axis for incremental actor AddItem and
    -- section dimensions for a full rebuild. Exercise both for this item.
    local old_axis=E.utils_xml.get_item_axis
    local hd=t.upstream("HD_Inventory_Icons_Framework","scripts/aaa_rax_icon_override_mcm.script")
    local axis=assert(hd:match("function utils_xml.get_item_axis%b().-\nend\n"))
    local xml={}
    setfenv(assert(loadstring(axis)),{utils_xml=xml,icon_override={section_exist=function() return false end},
        ini_sys={r_float_ex=function(_,name,key) return E.SYS_GetParam(2,name,key) end}})()
    E.utils_xml.get_item_axis=function(name,...)
        if name==sec then return xml.get_item_axis(name,...) end
        return old_axis(name,...)
    end
    local search=t.upstream("Looting_takes_time_REDUX_by_Priler_update_2_2026-07-01","scripts/zzzz_loot_searching.script")
    local get=assert(search:match("local function get_sort_info%(sec%).-\nend\n"))
    local dims=setfenv(assert(loadstring("local sort_cache={w={},h={},k={}}\n"..get.."return get_sort_info")),E)()
    local raw_w,raw_h=dims(sec)
    local auto=E.inventory_tetris_distribution
    local function run()
        for i=1,100 do
            t.world:flush()
            if t.gui:IsShown() then t.refresh() else t.frame() end
            if not t.tx.busy() and not auto.pending() and not E.inventory_tetris_pickups.status() and #t.world.queue==0 then return end
        end
        error("transfer stalled")
    end
    local function loot(id,owner,raw)
        t.actor:transfer_item(t.objs[id],owner)
        t.world:flush()
        t.loot(owner)
        src:RemoveItem_byID(id)
        local old=src.FindFreeCell
        local pos={row=src.row_end+1,col=1,w=raw and raw_w or 2,h=raw and raw_h or 1}
        local f=assert(search:match("function utils_ui.UICellContainer:FindFreeCell%b().-\nend\n"))
        local container={}
        setfenv(assert(loadstring(f)),{utils_ui={UICellContainer=container},presort_grid=true,cur_npc_id=owner:id(),
            item_positions={[owner:id()]={[id]=pos}},baseFindFreeCell=old})()
        src.FindFreeCell=container.FindFreeCell
        local idx=assert(src:AddItem(t.objs[id]))
        src.FindFreeCell=old
        src:Update()
        local area=src.cell[idx].area
        assert(area.w==pos.w and area.h==pos.h)
        local p=t.a.inventory_tetris_state.panes[false]
        local cell=src.cell[idx].cell
        assert(math.abs(cell.w-(2*p.dx-p.gapx))<.001 and math.abs(cell.h-(p.dy-p.gapy))<.001)
        return idx,area
    end
    local function check(id,w,h)
        local r=assert(t.store.record(814))
        local p=assert(r.items[id])
        assert(p.w==w and p.h==h,("9x19 AP stored %dx%d instead of %dx%d"):format(p.w,p.h,w,h))
        assert(t.objs[id]:parent()==t.world.boxes[r.box] and t.store.intact(r))
        return p
    end
    local fills={[815]=15,[816]=15,[821]=15,[822]=3}
    for id in pairs(fills) do t.objs[id].ammo_get_count=function() return fills[id] end end
    t.objs[822].condition=function() return .91 end
    local function badge(text)
        local w=t.a.inventory_tetris_state.window
        local labels=w.ui.pools.label
        local small=w.dy*E.device().height/768<36
        assert((not not w.strip)==small)
        if small then text=text:sub(2) end
        for i=1,labels.n do
            if labels[i].shown and labels[i].text==text then return true end
        end
        return false
    end
    assert(t.store.mark_route(814,"it_case_ammo","preferred"))
    local idx,area=loot(815,t.body,true)
    t.gui:On_CC_Mouse1_DB("npc_bag",idx)
    run()
    local p=check(815,2,1)
    assert(area.w==4 and area.h==2)
    t.hide()
    for _,id in ipairs({816,821,822}) do
        loot(id,t.stash,false)
        t.gui:LMode_TakeAll()
        run()
        local q=check(id,2,1)
        assert(p.x==q.x and p.y==q.y)
        t.hide()
    end
    -- Older versions assigned a separate cell to the last three rounds
    -- and sometimes saved raw texture dimensions for a presorted item.
    local save={}
    t.fire("save_state",save)
    local old=save.inventory_tetris_storage.records[814]
    old.ammo_grouped=nil
    old.items[822].x=3
    local bad=old.items[815]
    bad.w,bad.h=4,2
    t.fire("load_state",save)
    t.fire("actor_on_first_update")
    t.open()
    local v=t.popup(t.objs[814])
    local b=v.board
    assert(b.used==2 and b.capacity==12 and #b.items==1 and #b.items[1].ids==4)
    assert(b.items[1].rounds==48 and badge("x48") and not badge("x4"))
    for id in pairs(fills) do assert(check(id,2,1).x==p.x) end
    assert(t.store.record(814).weight==old.weight and t.store.record(814).count==4)
    fills[822]=2
    t.frame(300)
    assert(badge("x47") and not badge("x48"))
    fills[822]=3
    t.frame(300)
    assert(badge("x48"))
    -- A deliberate split after migration must survive subsequent opens.
    assert(t.storage.move(v,v.board.items[1],3,1,false,true))
    t.frame()
    t.hide()
    t.reload()
    t.open()
    v=t.popup(t.objs[814])
    assert(v.board.used==4 and badge("x15") and badge("x33"))
    -- Rotate just the destination, grab the right half of the source,
    -- then release over the bottom cell of the vertical stack.
    assert(t.storage.move(v,v.board.cells[1][1],1,1,true,false))
    t.frame()
    t.point(4,1)
    t.key(1,true)
    t.point(1,2)
    local win=t.a.inventory_tetris_state.window
    assert(win.mark.shown and math.abs(win.mark.w-win.dx)<.001 and math.abs(win.mark.h-win.dy*2)<.001)
    assert(win.ui.merge_badge[3].shown and win.mark.rgb[4]==218)
    t.key(1,false)
    t.frame()
    b=v.board
    assert(b.used==2 and badge("x48") and #b.items[1].ids==4 and b.items[1].rotated)
    assert(t.storage.move(v,b.items[1],1,1,false,false))
    t.frame()
    b=v.board
    print("PASS 9x19 x48 from four IDs, legacy split repair, live refill, deliberate split, reload and merge")
    local it=b.items[1]
    assert(it.x==p.x and it.y==p.y and it.w==2 and it.h==1)
    check(815,2,1)
    local s=t.a.inventory_tetris_state
    t.point(it.x,it.y)
    t.key(1,true)
    assert(s.window.drag and s.window.drag.item.w==2 and s.window.drag.item.h==1)
    t.point(3,3)
    assert(s.window.mark.shown and math.abs(s.window.mark.w-2*s.window.dx)<.001 and math.abs(s.window.mark.h-s.window.dy)<.001)
    t.key(1,false)
    t.frame()
    p=check(815,2,1)
    assert(p.x==3 and p.y==3 and check(816,2,1).x==3)
    t.hide()
    t.reload()
    t.open()
    v=t.popup(t.objs[814])
    assert(v.board.used==2 and #v.board.items==1 and v.board.items[1].x==3 and badge("x48"))
    -- Withdraw through the last two free squares. The old 4x2 drag
    -- footprint would have failed collision even with a scaled actor bag.
    s=t.a.inventory_tetris_state
    t.point(3,3)
    t.key(1,true)
    t.hover(s.board.cols-1,s.board.rows,false)
    assert(s.last_preview and s.last_preview.ok)
    t.key(1,false)
    t.settle()
    local taken=t.lookup(815) or t.lookup(816)
    assert(taken and taken.w==2 and taken.h==1 and taken.x==s.board.cols-1 and taken.y==s.board.rows)
    for id,rounds in pairs(fills) do
        assert(t.objs[id]:parent()==t.actor and t.objs[id]:ammo_get_count()==rounds)
        assert(t.lookup(id)==taken,"ammo split on return to backpack")
    end
    local ci=taken.ci
    local is_item,counter=t.U.IsItem,ci.cnt
    t.U.IsItem=function(kind,name) return kind=="ammo" and name==sec end
    local counter_xml=E.CScriptXmlInit()
    counter_xml:ParseFile("inventory_tetris.xml")
    ci.cnt=counter_xml:InitStatic("caption",ci.cell)
    ci:Add_Counter(nil,t.objs[ci.ID],sec)
    assert(ci.cnt.shown and ci.cnt.text=="x48")
    ci:Update(t.objs[ci.ID])
    if s.panes[false].dy*E.device().height/768<36 then
        assert(not ci.cnt.shown and s.overlays[ci].label.text=="48")
        E.inventory_tetris_view.restore_cell(s,ci,false)
        assert(ci.cnt.shown and ci.cnt.text=="x48" and not s.overlays[ci].root.shown)
        E.inventory_tetris_view.draw_item(s,taken)
    end
    t.U.IsItem,ci.cnt=is_item,counter
    print("PASS GAMMA native counter still reports x48 after withdrawal into the last two cells")
    t.hide()
    print("PASS 9x19 AP HD sizing, raw body and scaled stash, old saved stack, two-cell drag and reload")
    loot(817,t.body,true)
    v=t.popup(t.objs[814])
    s=t.a.inventory_tetris_state
    t.cursor(false,s.window.x+80,s.window.y+10)
    t.key(1,true)
    t.cursor(false,850,90)
    t.key(1,false)
    t.drag(817,false,.8,.25)
    assert(s.loot.dx==1 and s.loot.dy==0)
    t.point(2,1)
    assert(s.loot_hint.x==1 and s.loot_hint.y==1)
    assert(s.loot_hint and s.loot_hint.ok and s.loot_hint.width==2 and s.loot_hint.height==1)
    assert(s.loot_hint.hint=="Take    x30")
    t.key(19,true)
    t.key(19,false)
    t.point(4,2)
    assert(s.loot.dx==0 and s.loot.dy==1 and s.loot_hint.x==4 and s.loot_hint.y==1)
    assert(s.loot_hint and s.loot_hint.ok and s.loot_hint.width==1 and s.loot_hint.height==2)
    t.key(1,false)
    run()
    p=check(817,2,1)
    assert(p.rotated and p.x==4 and p.y==1)
    t.hide()
    local saved={}
    t.fire("save_state",saved)
    local rotated=saved.inventory_tetris_storage.records[814].items[817]
    rotated.w,rotated.h=4,2
    t.fire("load_state",saved)
    t.fire("actor_on_first_update")
    t.open()
    v=t.popup(t.objs[814])
    p=check(817,2,1)
    assert(p.rotated and p.x==4 and p.y==1 and v.board.cells[2][4].ids[1]==817 and badge("x30"))
    t.hide()
    loot(818,t.stash,true)
    s=t.a.inventory_tetris_state
    t.drag(818,false,.85,.4)
    assert(s.loot.dx==1 and s.loot.dy==0 and math.abs(s.loot.gx-1.7)<.001)
    t.hover(s.board.cols-1,s.board.rows,false)
    assert(s.last_preview and s.last_preview.ok and s.last_preview.x==s.board.cols-1) -- top up the prior withdrawal
    t.hover(s.board.cols-3,s.board.rows,false)
    assert(s.last_preview and s.last_preview.ok)
    t.key(1,false)
    run()
    local placed=assert(t.lookup(818))
    assert(placed.x==s.board.cols-4 and placed.y==s.board.rows and placed.w==2 and placed.h==1)
    t.hide()
    print("PASS HD raw loot drag, rotation at the right edge, saved rotated footprint and direct backpack placement")
    local world=t.world
    world:drop(t.objs[819])
    t.fire("actor_on_item_before_pickup",t.objs[819],{})
    world:pickup(t.objs[819])
    run()
    check(819,2,1)
    -- Simulate a sorter reserving raw icon units on the actor side too.
    -- Keep that reservation intact and reject it if it changes mid-gesture.
    loot(820,t.stash,true)
    local find=t.a.FindFreeCell
    t.a.FindFreeCell=function(self,obj,name)
        if obj and obj:id()==820 then
            local row=self.row_end+1
            while #self.grid<row+raw_h-1 do self:Grow() end
            return self:TakeRoom(row,1,raw_w,raw_h)
        end
        return find(self,obj,name)
    end
    s=t.a.inventory_tetris_state
    t.drag(820)
    t.hover(s.board.cols-6,s.board.rows,false)
    assert(s.last_preview and s.last_preview.ok)
    t.key(1,false)
    run()
    t.a.FindFreeCell=find
    placed=assert(t.lookup(820))
    local native=placed.ci.area
    assert(native.w==4 and native.h==2)
    assert(placed.x==s.board.cols-6 and placed.y==s.board.rows and placed.w==2 and placed.h==1)
    local bag=E.inventory_tetris_inventory
    assert(bag.current(s,bag.snapshot()))
    native.w=2
    assert(not bag.current(s,bag.snapshot()))
    native.w=4
    -- Drag across two different HD reservations. Only the displayed
    -- footprint matters. A hit on the far edge must keep the target.
    local dest=assert(t.lookup(815))
    local ax,ay=dest.x,dest.y
    t.start(placed.x,placed.y,false)
    t.key(19,true)
    t.key(19,false)
    t.release(ax+1,ay,true,false)
    t.settle()
    dest=assert(t.lookup(815))
    assert(dest==t.lookup(820) and dest.x==ax and dest.y==ay and not dest.rotated)
    assert(E.inventory_tetris_cases.rounds(dest,t.objs)==78)
    t.hide()
    -- Drag the third loose stack from the stash onto those same rounds.
    -- The actor receives the single native ID before the UI regroups.
    loot(818,t.stash,true)
    s=t.a.inventory_tetris_state
    t.drag(818,false,.2,.4)
    t.hover(ax+1,ay,false)
    assert(s.last_preview.ok and s.last_preview.x==ax and s.last_preview.y==ay)
    assert(s.last_preview.merge==dest.ids[1] and s.merge_badge[3].shown)
    t.key(1,false)
    run()
    t.settle()
    dest=assert(t.lookup(815))
    assert(dest==t.lookup(818) and dest.x==ax and dest.y==ay)
    assert(E.inventory_tetris_cases.rounds(dest,t.objs)==108)
    t.hide()
    t.reload()
    t.open()
    assert(E.inventory_tetris_cases.rounds(t.lookup(818),t.objs)==108)
    print("PASS rotated case merge, opposite-end HD drag, stash top-up and exact 108 rounds after reload")
    t.hide()
    print("PASS HD ground pickup and raw actor reservation with stale-cell rejection")
    local previous=E.aaa_rax_icon_override_mcm
    local override={inv_grid_width=5,inv_grid_height=3,inv_grid_scale=2}
    E.aaa_rax_icon_override_mcm={icon_override={section_exist=function(_,name) return name==sec end,
        r_float_ex=function(_,name,key) return override[key] end}}
    local w,h=E.inventory_tetris_inventory.footprint(sec)
    assert(w==3 and h==2)
    override.inv_grid_width,override.inv_grid_height,override.inv_grid_scale=2,1,nil
    w,h=E.inventory_tetris_inventory.footprint(sec)
    assert(w==2 and h==1)
    E.aaa_rax_icon_override_mcm=previous
    E.utils_xml.get_item_axis=old_axis
    E.SYS_GetParam=original
    E.IsAmmo=original_ammo
end
