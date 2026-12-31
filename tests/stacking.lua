-- Fresh character with the default policy, using native cells, real
-- storage transactions and the same mouse handling as the inventory.
return function(t)
    local E,objs,ui=t.E,t.objs,t.a
    local profiles=E.inventory_tetris_profiles
    local get,kind,upgraded=E.SYS_GetParam,E.IsItem,E.utils_item.has_upgrades
    local reader=t.mb.get_data
    local fmj="ammo_9x18_fmj"
    local ltx=t.upstream("Kos' GRIP v1.6 (GAMMA Remastered Icon Pack)","configs/mod_system_zzzzzzz_GRIP_ammo.ltx")
    local body=assert(ltx:match("!%["..fmj.."%]([^!]+)"))
    local icon={class="AMMO_S",kind="w_ammo"}
    for k,n in body:gmatch("(inv_grid_%w+)%s*=%s*(%d+)") do icon[k]=tonumber(n) end
    assert(icon.inv_grid_width==4 and icon.inv_grid_height==2 and icon.inv_grid_scale==2)
    local is_ammo=E.IsAmmo
    E.IsAmmo=function(o) return o:section()==fmj or is_ammo(o) end
    local function live(id) return assert(t.lookup(id),id) end
    E.SYS_GetParam=function(a,sec,k,d)
        if sec==fmj and icon[k] then return icon[k] end
        if sec=="part" and k=="kind" then return "i_part" end
        if sec=="box_matches" and k=="use_condition" then return true end
        return get(a,sec,k,d)
    end
    E.utils_item.has_upgrades=function() return false end
    E.IsItem=function(k,sec)
        if k=="multiuse" and sec=="box_matches" then return 5 end
        if kind then return kind(k,sec) end
    end
    t.mb.get_data=function(id)
        if id==819 then return {section="mag",loaded={},is_weapon=false} end
        return reader(id)
    end
    for id,n in pairs({[815]=.44,[816]=.91,[817]=.44}) do objs[id].condition=function()return n end end
    for id,n in pairs({[822]=2,[823]=5,[824]=5,[825]=2}) do objs[id].get_remaining_uses=function()return n end end
    for id,n in pairs({[826]=15,[827]=3,[828]=30}) do objs[id].ammo_get_count=function()return n end end
    objs[827].condition=function()return .985 end
    ui.stack,ui.priler_stacking=true,true
    assert(profiles.individual("medkit") and profiles.individual("part"))
    dofile("tests/stash_stacking.lua")(t)
    for id=831,834 do t.actor:transfer_item(objs[id],t.stash) end
    t.world:flush()
    t.loot(t.stash)
    local src=t.gui.CC.npc_bag
    assert(src.indx_id[804] and src.indx_id[804]==src.indx_id[805] and src.indx_id[805]==src.indx_id[806])
    assert(src.indx_id[831] and src.indx_id[831]==src.indx_id[832] and src.indx_id[831]~=src.indx_id[833])
    t.hide()
    for id=831,834 do t.stash:transfer_item(objs[id],t.actor) end
    for _,id in ipairs({804,805,806}) do t.stash:transfer_item(objs[id],t.actor) end
    for _,id in ipairs({810,811,813}) do t.body:transfer_item(objs[id],t.actor) end
    t.world:flush()
    dofile("tests/bolt_pocket.lua")(t)
    local function pos(x,y)
        return {sec=fmj,x=x,y=y,w=2,h=1,manual=true,rotated=false}
    end
    local save={}
    t.fire("save_state",save)
    assert(save.inventory_tetris_stacking.matches and save.inventory_tetris_stacking.box_matches)
    assert(save.inventory_tetris_stacking.bandit_patch and save.inventory_tetris_stacking.stalker_patch)
    -- Simulate a pre-patch save with two deliberately separate positions.
    save.inventory_tetris_stacking={matches=true,box_matches=true}
    save.inventory_tetris={version=4,cols=18,worn={id=802,sec=objs[802]:section()},items={[826]=pos(4,3),[827]=pos(8,3),[828]=pos(12,3)}}
    for id=831,832 do
        save.inventory_tetris.items[id]={sec="bandit_patch",x=id-830,y=3,w=1,h=1,manual=true,rotated=false}
    end
    t.fire("load_state",save)
    t.fire("actor_on_first_update")
    t.open()
    local s=ui.inventory_tetris_state
    local mass=t.mass()
    local function separate()
        for _,id in ipairs({804,805,806,810,811,822,825}) do assert(#live(id).ids==1,id) end
        assert(live(820)==live(821) and #live(820).ids==2)
        assert(live(823)==live(824) and #live(823).ids==2)
        assert(live(823)~=live(820))
    end
    separate()
    assert(#live(826).ids==1 and live(827).x==8 and live(828).x==12)
    local cases=E.inventory_tetris_cases
    assert(live(831)~=live(832) and live(833)==live(834) and #live(833).ids==2)
    assert(not cases.stack_target(s.board,live(833),2,3,false))
    assert(t.store.toggle_lock(live(832)))
    assert(not cases.stack_target(s.board,live(831),2,3,false))
    assert(t.store.toggle_lock(live(832))==false)
    t.start(1,3,false)
    t.release(2,3,true,false)
    t.settle()
    local function patches()
        assert(live(831)==live(832) and #live(831).ids==2 and live(831).x==2 and live(831).y==3)
        assert(live(833)==live(834) and #live(833).ids==2 and live(833)~=live(831))
        assert(not next(t.world.queue) and math.abs(t.mass()-mass)<.0001)
    end
    patches()
    assert(t.store.toggle_lock(live(826)))
    assert(not cases.stack_target(s.board,live(827),4,3,false))
    assert(t.store.toggle_lock(live(826))==false)
    assert(cases.stack_target(s.board,live(827),5,3,false)==live(826))
    assert(not cases.stack_target(s.board,live(822),live(823).x,live(823).y,false))
    local x1,y1=live(823).x,live(823).y
    assert(not cases.stack_target(s.board,live(820),x1,y1,false))
    local function merge(id,to,total)
        local item,dest=live(id),live(to)
        assert(item.w==2 and item.h==1)
        t.start(item.x+1,item.y,false)
        t.release(dest.x+1,dest.y,true,false)
        assert(ui.st:IsShown() and not s.staged and s.board and live(id)==live(to))
        t.settle()
        local result=live(to)
        assert(live(id)==result and result.x==dest.x and result.y==dest.y)
        assert(E.inventory_tetris_cases.rounds(result,objs)==total)
        assert(not next(t.world.queue) and math.abs(t.mass()-mass)<.0001)
    end
    merge(827,826,18)
    merge(826,828,48)
    t.hide()
    t.reload()
    t.open()
    assert(#live(826).ids==3 and live(826).x==12)
    patches()
    print("PASS faction patch loot, upgraded save, automatic and manual stacks, locks, IDs and mass after reload")
    separate()
    local function split(it,x,y,rig,ok)
        -- The three physical packets are #828 (30), #826 (15), #827 (3).
        local id,keep
        for _,candidate in ipairs({828,826,827}) do
            if live(candidate)==it then
                if not id then id=candidate else keep=candidate end
            end
        end
        t.key(9,true)
        t.start(it.x+(ok and 0 or 1),it.y,it.rig)
        assert(s.drag.split and s.drag.split.ids[1]==id)
        t.release(x+(ok and 0 or 1),y,ok,rig)
        assert(ui.st:IsShown() and not s.staged and s.board)
        if ok then assert(live(id)~=live(keep)) end
        t.key(9,false)
        t.settle()
        if ok then
            local moved,rest=live(id),live(keep)
            assert(moved~=rest and moved.x==x and moved.y==y and (not not moved.rig)==rig)
            assert(rest.x==it.x and rest.y==it.y and #rest.ids==#it.ids-1)
            assert(cases.rounds(moved,objs)+cases.rounds(rest,objs)==48)
        else assert(live(id)==live(keep) and #live(id).ids==3) end
        assert(not s.partial and math.abs(t.mass()-mass)<.0001)
        return id,keep
    end
    -- Keep both original cells occupied until the partial move commits.
    split(live(826),11,3,false,false)
    local head,keep=split(live(826),4,3,false,true)
    t.hide()
    t.reload()
    t.open()
    assert(#live(head).ids==1 and live(head).x==4 and #live(keep).ids==2 and live(keep).x==12)
    -- Top up an occupied destination with one ID, leaving the other at 12.
    local moved,rest=split(live(keep),4,3,false,true)
    assert(live(moved)==live(head) and #live(head).ids==2 and #live(rest).ids==1)
    merge(head,rest,48)
    head,keep=split(live(826),2,1,true,true)
    t.start(12,3,false)
    t.release(2,1,true,true)
    t.settle()
    assert(#live(head).ids==3 and live(head).rig)
    head,keep=split(live(head),6,1,true,true)
    t.start(6,1,true)
    t.release(2,1,true,true)
    t.settle()
    assert(#live(head).ids==3)
    -- Same gesture without moving still quick-transfers the entire stack.
    t.key(9,true)
    t.start(2,1,true)
    t.key(1,false)
    t.key(9,false)
    t.settle()
    assert(not live(head).rig and #live(head).ids==3 and cases.rounds(live(head),objs)==48)
    print("PASS Shift-drag single pack in backpack, to and within worn rig, rejected overlap, Shift-click whole stack and save/load")
    local function put(v,id,x,y)
        assert(t.storage.transfer(ui,s,v,live(id),true,x,y,false,false))
        t.settle()
    end
    local function close() E.inventory_tetris_window.close(s) end
    local v=t.popup(objs[814])
    for id=815,817 do put(v,id,id-814,1) end
    local function parts()
        assert(v.board.used==3 and #v.board.items==3)
        for i,c in ipairs({"44%","91%","44%"}) do
            local it=v.board.cells[1][i]
            assert(it.ids[1]==814+i and #it.ids==1)
            assert(s.window.details[it]:find(c,1,true))
            if s.window.strip then assert(s.window.readouts[it]==c) end
        end
    end
    parts()
    t.hide()
    t.reload()
    t.open()
    v=t.popup(objs[814])
    parts()
    close()
    v=t.popup(objs[818])
    put(v,813,1,1)
    put(v,819,2,1)
    assert(#v.board.items==2 and #v.board.items[1].ids==1 and #v.board.items[2].ids==1)
    if s.window.strip then
        for _,it in ipairs(v.board.items) do
            assert(s.window.readouts[it]==E.inventory_tetris_cases.magazine_info(it,it.ids[1]).badge)
        end
    end
    close()
    v=t.popup(objs[830])
    put(v,820,1,1)
    put(v,822,2,1)
    put(v,823,3,1)
    put(v,825,1,2)
    assert(v.board.used==4 and #v.board.cells[1][1].ids==2 and #v.board.cells[1][3].ids==2)
    close()
    v=t.popup(objs[829])
    put(v,826,1,1)
    assert(v.board.items[1].rounds==48)
    local x,y=E.inventory_tetris_layout.vacancy(s.board,v.board.items[1],false,false)
    assert(x and y)
    local function take()
        assert(t.storage.transfer(ui,s,v,v.board.items[1],false,x,y,false,false,true))
        t.settle()
    end
    take()
    take()
    take()
    assert(#live(826).ids==3 and live(826).x==x and live(826).y==y and t.store.count(829)==0)
    assert(E.inventory_tetris_cases.rounds(live(826),objs)==48)
    -- Place two separate stacks in an ordinary spare backpack, then
    -- merge them inside it and withdraw all three IDs back to the actor.
    close()
    v=t.popup(objs[803])
    assert(t.storage.transfer(ui,s,v,live(826),true,1,1,false,false,true))
    t.settle()
    local remaining=t.lookup(827) or t.lookup(826)
    assert(remaining and #remaining.ids==2)
    put(v,remaining.ids[1],3,1)
    assert(v.board.used==4)
    assert(t.storage.move(v,v.board.cells[1][1],3,1,false,false))
    t.frame()
    assert(v.board.used==2 and v.board.cells[1][3].rounds==48)
    assert(t.storage.transfer(ui,s,v,v.board.cells[1][3],false,x,y,false,false))
    t.settle()
    assert(#live(826).ids==3 and t.store.count(803)==0)
    put(v,831,1,1)
    t.hide()
    t.reload()
    t.open()
    v=t.popup(objs[803])
    local stored=v.board.cells[1][1]
    assert(v.board.used==1 and stored.sec=="bandit_patch" and #stored.ids==2)
    assert(t.storage.transfer(ui,s,v,stored,false,2,3,false,false))
    t.settle()
    assert(t.store.count(803)==0)
    patches()
    print("PASS faction patch stack stored in a spare pack, reloaded and withdrawn with both original IDs")
    t.hide()
    for id,n in pairs({[826]=15,[827]=3,[828]=30}) do
        assert(objs[id]:ammo_get_count()==n and objs[id]:condition()==(id==827 and .985 or 1))
    end
    dofile("tests/trade.lua")(t)
    E.IsAmmo=is_ammo
    ui.priler_stacking=nil
    E.SYS_GetParam,E.IsItem,E.utils_item.has_upgrades=get,kind,upgraded
    t.mb.get_data=reader
    print("PASS fresh individual PVC conditions, magazines, medkits, loose matches, full and partial boxes, 9x18 FMJ drag, native head promotion and repeated ammo withdrawal")
end
