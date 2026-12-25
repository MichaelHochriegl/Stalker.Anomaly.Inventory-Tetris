-- Continue with the same persistent tree and game events as the alpha.3
-- pickup tests. Each simulated ALife transfer is queued until delivered.
return function(t)
    local E,gui,a,world=t.E,t.gui,t.a,t.world
    local actor,stash,body=t.actor,t.stash,t.body
    local store,tx,browser=t.store,t.tx,t.storage
    local bag,tool,clip,rig=t.objs[803],t.objs[807],t.objs[813],t.objs[812]
    local cfg=E.inventory_tetris_profiles.external_config()
    local frame,settle,hide=t.frame,t.settle,t.hide
    local function state() return a.inventory_tetris_state end
    local function opened(o)
        gui:InitProperties(o,"npc_bag")
        t.menu.clicked=assert(t.menu.entries.st_it_open)
        t.U.UICellProperties.OnListItemDbClicked(t.menu)
        frame(300)
        return assert(state().window).view
    end
    local function enter(x,y,id)
        t.point(x,y)
        t.key(2,true);t.key(2,false)
        frame(300)
        local v=assert(state().window).view
        assert(v.path[#v.path].id==id and v.board)
        return v
    end
    local function nested(npc)
        t.loot(npc)
        local root=opened(bag)
        assert(E.inventory_tetris_external.title(root.path)==(npc==body and "BODY" or "STASH"))
        local armor=enter(1,1,801)
        local inner=enter(1,1,802)
        assert(#state().windows==3 and inner.board.capacity==19)
        assert(browser.locked(803) and browser.locked(801) and browser.locked(802))
        assert(not gui:Cond_Move(bag,"npc_bag") and gui:Action_Move(bag,"npc_bag")==false)
        assert(not t.lookup(803) and not t.lookup(801) and not t.lookup(802))
        assert((not not t.lookup(807))==(tool:parent()==actor))
        assert(bag:parent()==npc and not next(world.queue))
        return inner,root,armor
    end
    local function item(v,id)
        for _,it in ipairs(v.board.items) do
            for _,n in ipairs(it.ids) do if n==id then return it end end
        end
        error("missing item "..id)
    end
    local function placed(id,owner)
        local r=assert(store.record(owner))
        assert(r.items[id] and world.boxes[r.box].children[id]==t.objs[id])
        if state().board then assert(not t.lookup(id)) end
        return r.items[id]
    end
    local function withdraw(v)
        return browser.transfer(a,state(),v,item(v,807),false,14,3,false,false,false)
    end
    local function deposit(v)
        return browser.transfer(a,state(),v,assert(t.lookup(807)),true,3,2,false,false,false)
    end
    local function check_parent(npc)
        assert(npc.children[803]==bag and bag:parent()==npc)
        t.intact()
        assert(math.abs(t.mass()+bag:weight()-t.initial)<.0001)
    end
    local function send(obj,from,to)
        from:transfer_item(obj,to)
        world:flush()
        frame(300)
    end
    t.send,t.nested,t.opened,t.enter,t.placed,t.item,t.check_parent=send,nested,opened,enter,placed,item,check_parent
    local local_release=dofile("tests/same_source.lua")(t)
    send(bag,actor,stash)
    t.loot(stash)
    local function rejected()
        assert(not gui:IT_CanOpen(bag,"npc_bag"))
        gui:IT_Open(803,"npc_bag")
        assert(not state().window and #world.queue==0)
    end
    cfg.enabled=false;rejected();cfg.enabled=true
    cfg.allow_stashes=false;rejected();cfg.allow_stashes=true
    gui.npc_is_companion=true;rejected();gui.npc_is_companion=false
    t.hidden(803);rejected();t.hidden(nil)
    local old=world.server[803].parent_id
    world.server[803].parent_id=body:id();rejected();world.server[803].parent_id=old
    local root=opened(bag)
    local summary,contents=browser.peek(803,bag:section(),nil,true)
    assert(summary and summary.used>0 and #contents>0 and summary.weight==store.record(803).weight)
    t.hidden(803)
    assert(not browser.peek(803,bag:section(),nil,true))
    t.hidden(nil)
    cfg.show_owner=false
    assert(not E.inventory_tetris_external.title(root.path))
    cfg.show_owner=true
    cfg.allow_nested=false
    assert(not browser.enter(root,item(root,801),true))
    cfg.allow_nested=true
    gui.npc_id=body:id()
    frame(300)
    assert(not state().window and not browser.locked(803))
    hide()
    local v=nested(stash)
    do
        -- Synchronize the three refresh deadlines to measure a complete
        -- parent/child poll independently of the simulated frame rate.
        local enumerate,reconcile=store.children,store.reconcile
        local lists,checks=0,0
        store.children=function(...) lists=lists+1; return enumerate(...) end
        store.reconcile=function(...) checks=checks+1; return reconcile(...) end
        local runs=arg[4]=="bench" and 1000 or 1
        local writes=0
        local controls={}
        if runs>1 then
            for _,w in ipairs(state().windows) do
                for _,label in ipairs({w.kg,w.hint}) do
                    local set=label.SetText
                    controls[label]=set
                    label.SetText=function(self,text)
                        writes=writes+1
                        return set(self,text)
                    end
                end
            end
        end
        local start=os.clock()
        for i=1,runs do
            for _,w in ipairs(state().windows) do w.view.next_check=0 end
            E.inventory_tetris_window.update(a,state())
        end
        local elapsed=os.clock()-start
        store.children,store.reconcile=enumerate,reconcile
        if runs>1 then
            for label,set in pairs(controls) do label.SetText=set end
            print("BENCH three-window status writes",writes)
            assert(writes==0,"unchanged container text was rewritten")
            print(("BENCH %d three-window polls, %d enumerations, %d reconciliations, %.1f ms"):format(
                runs,lists,checks,elapsed*1000))
        end
        assert(lists==runs*3 and checks==runs*3,"duplicate scans of shared storage path")
        assert(#state().windows==3 and #world.queue==0)
        -- Reverse the normal window order. A mass change discovered at
        -- the leaf must update both already-read ancestors on this poll.
        local outer,middle=state().windows[1].view,state().windows[2].view
        local root_kg,mid_kg,tool_kg=outer.weight,middle.weight,tool:weight()
        for _,delta in ipairs({.125,0}) do
            tool:set_weight(tool_kg+delta)
            local snapshot={}
            for _,view in ipairs({outer,middle,v}) do
                view.next_check=0
                assert(browser.read(view,snapshot))
            end
            assert(math.abs(outer.weight-root_kg-delta)<.0001)
            assert(math.abs(middle.weight-mid_kg-delta)<.0001)
            E.inventory_tetris_window.update(a,state())
            for _,w in ipairs(state().windows) do
                local shown=tonumber(w.kg.text:match("^([%d.]+)"))
                assert(shown==tonumber(string.format("%.2f",w.view.weight)),"stale container weight")
            end
        end
        check_parent(stash)
    end
    local armor_view=state().windows[2].view
    local rig_preview=assert(browser.peek(802,t.objs[802]:section(),armor_view))
    assert(rig_preview.capacity==19 and rig_preview.used>0)
    cfg.allow_nested=false
    assert(not browser.peek(802,t.objs[802]:section(),armor_view))
    cfg.allow_nested=true
    local sort=E.inventory_tetris_profiles.sort_config()
    cfg.allow_rearrangement=false
    assert(not browser.sort_view(v,v.board,sort))
    assert(not browser.move(v,item(v,807),2,2,false,false))
    cfg.allow_rearrangement=true
    sort.external_containers=false
    assert(not browser.sort_view(v,v.board,sort))
    sort.external_containers=true
    assert(browser.move(v,item(v,807),2,2,false,false))
    t.point(2,2)
    t.key(56,true);t.key(14,true);t.key(14,false);t.key(56,false)
    frame(300)
    assert(placed(807,802).x==2 and placed(807,802).y==1 and #world.queue==0)
    check_parent(stash)
    assert(browser.move(v,item(v,807),2,2,false,false))
    frame(300)
    assert(placed(807,802).x==2)
    cfg.allow_withdrawal=false;assert(not withdraw(v));cfg.allow_withdrawal=true
    t.veto(807);assert(not withdraw(v));t.veto(nil)
    assert(#world.queue==0)
    t.hidden(803)
    assert(not withdraw(v))
    frame(300)
    assert(not state().window and not browser.locked(803))
    t.hidden(nil)
    hide();t.reload();check_parent(stash)
    print("PASS external eligibility, stale partner and search, native veto, locked paths and saved rearrangement")

    -- A closed menu cannot authorize an unsent job. A sent request,
    -- however, must settle from physical receipts without a live GUI.
    v=nested(stash)
    assert(withdraw(v) and tx.status():find("external=stash"))
    hide()
    frame()
    assert(not tx.busy() and #world.queue==0 and placed(807,802).x==2)
    v=nested(stash)
    assert(withdraw(v))
    gui.npc_id=body:id()
    frame()
    assert(not tx.busy() and #world.queue==0 and placed(807,802).x==2)
    hide()
    for _,arrived in ipairs({false,true}) do
        v=nested(stash)
        assert(withdraw(v))
        frame()
        assert(world.queue[1].item==tool and world.queue[1].to==actor)
        if arrived then world:deliver() else world.queue={} end
        hide()
        local save=t.reload()
        local path=save.inventory_tetris_storage.job.context.path
        assert(path[1].source.id==stash:id() and path[3].id==802)
        frame()
        t.reload()
        settle()
        t.reload();check_parent(stash)
        assert(placed(807,802).x==2 and #world.queue==0 and not tx.hold_drops())
    end
    print("PASS nested stash withdrawal, menu loss, missed delivery and repeated loads during compensation")
    for _,npc in ipairs({stash,body}) do
        if npc==body then
            send(bag,stash,actor)
            send(bag,actor,body)
            t.loot(body)
            cfg.allow_corpses=false;rejected();cfg.allow_corpses=true
            body.alive=function() return true end;rejected();body.alive=function() return false end
        end
        v=nested(npc)
        local before=bag:weight()
        local events=t.notifications[807]
        local it=item(v,807)
        t.point(it.x,it.y)
        t.key(1,true)
        assert(state().window.drag)
        t.hover(14,3,false)
        t.key(1,false)
        assert(tx.busy())
        frame()
        hide()
        settle()
        t.reload();check_parent(npc)
        assert(tool:parent()==actor and math.abs(before-bag:weight()-.25)<.0001)
        assert(t.notifications[807]==events)
        v=nested(npc)
        if npc==body then
            assert(not deposit(v) and not tx.busy())
            cfg.allow_corpse_deposits=true
        else
            cfg.allow_stash_deposits=false;assert(not deposit(v));cfg.allow_stash_deposits=true
            local param=E.SYS_GetParam
            local max=bag:weight()+.2
            E.SYS_GetParam=function(k,sec,name,def)
                if sec=="stash" and name=="capacity" then return max end
                return param(k,sec,name,def)
            end
            local ok,why=deposit(v)
            assert(not ok and why=="Stash weight limit exceeded.",why)
            max=bag:weight()+.3
            assert(deposit(v))
            max=bag:weight()+.1
            settle()
            assert(tool:parent()==actor and not store.record(802).items[807])
            E.SYS_GetParam=param
            v=nested(npc)
        end
        assert(deposit(v))
        settle()
        assert(placed(807,802).x==3 and math.abs(bag:weight()-before)<.0001)
        cfg.allow_corpse_deposits=false
        hide();t.reload();check_parent(npc)
    end
    print("PASS exact stash and corpse withdrawals, live outer capacity recheck, opt-in returns and nested weights")
    send(bag,body,actor)
    t.reload();t.intact()
    assert(math.abs(t.mass()-t.initial)<.0001)

    -- Split the two loaded rigs across different owners. The only legal
    -- transfer here is a handover between the exact two private lockers.
    t.open()
    v=t.popup(bag)
    assert(browser.transfer(a,state(),v,item(v,812),false,12,2,false,false,false))
    settle();hide();t.reload()
    assert(rig:parent()==actor and placed(813,812))
    send(bag,actor,stash)
    t.loot(stash)
    t.popup(rig)
    local target=state().window
    opened(bag)
    enter(1,1,801)
    v=enter(1,1,802)
    local function drag(view,id)
        local d={item=item(view,id),rotated=false,dx=0,dy=0}
        state().window.drag=d
        return d
    end
    local d=drag(v,807)
    cfg.allow_direct_transfers=false
    assert(not browser.between(a,state(),d,target,3,2,true))
    cfg.allow_direct_transfers=true
    assert(browser.between(a,state(),d,target,3,2,true))
    state().window.drag=nil
    frame()
    assert(#world.queue==1 and world.queue[1].from==world.boxes[store.record(802).box]
        and world.queue[1].to==world.boxes[store.record(812).box])
    assert(world:deliver()==tool)
    hide()
    local save=t.reload()
    assert(save.inventory_tetris_storage.version==4 and save.inventory_tetris_storage.job.context.from_path[1].source.id==stash:id())
    frame();t.reload();settle();t.reload()
    assert(placed(807,802).x==3 and not store.record(812).items[807])
    check_parent(stash)

    v=nested(stash)
    d=drag(v,807)
    local handled,ok=browser.direct(a,state(),d,t.lookup(812),false,true)
    assert(handled and ok)
    state().window.drag=nil
    settle()
    placed(807,812)
    hide();t.reload();check_parent(stash)
    t.loot(stash)
    opened(bag)
    local armor=enter(1,1,801)
    target=state().window
    v=t.popup(rig)
    d=drag(v,807)
    local function return_tool()
        local handled,ok=browser.direct(a,state(),d,item(armor,802),true,true,target)
        assert(handled)
        return ok
    end
    local param,rules=E.SYS_GetParam,E.haru_specialized_storage_boxes
    E.SYS_GetParam=function(k,sec,name,def)
        if sec=="stash" and name=="specialized_storage" then return "meds" end
        return param(k,sec,name,def)
    end
    E.haru_specialized_storage_boxes={storage_types={meds=function(o) return o~=tool end}}
    assert(not return_tool() and #world.queue==0)
    E.SYS_GetParam,E.haru_specialized_storage_boxes=param,rules
    assert(return_tool())
    state().window.drag=nil
    settle()
    placed(807,802)
    hide();t.reload();check_parent(stash)

    -- A veto on a single member cancels the entire stack. Deliver only
    -- one receipt out of order before reloading the pending withdrawal.
    t.loot(stash)
    opened(bag)
    local case=enter(8,1,800)
    local stack=item(case,804)
    assert(#stack.ids==3)
    assert(case.board.policy.withdraw=="stack")
    local function take_stack()
        return browser.transfer(a,state(),case,stack,false,14,3,false,false,false)
    end
    t.veto(stack.ids[3])
    assert(not take_stack() and not tx.busy() and not next(world.queue))
    t.veto(nil)
    assert(take_stack())
    frame()
    assert(#world.queue==3)
    local received=world:deliver(2)
    assert(received:parent()==actor)
    world.queue={}
    hide();t.reload();frame(500);t.reload();settle()
    t.reload();check_parent(stash)
    for n=804,806 do
        placed(n,800)
        assert(t.notifications[n]==1)
    end
    print("PASS external case stack veto, out-of-order partial receipt, repeated load and exact original membership")
    send(bag,stash,actor)
    t.reload();t.intact()
    assert(math.abs(t.mass()-t.initial)<.0001)
    print("PASS external locker handover, interrupted rollback, closed nested targets both ways and specialized storage veto")

    -- A private withdrawal cannot count as collecting the public shell.
    -- Save after the magazine physically arrived, before the commit.
    local function release_rig()
        t.open();hide()
        t.fire("actor_on_item_use",t.qr)
        settle()
        local id=assert(t.marker())
        local public=world.boxes[id]
        assert(public.children[812]==rig and not public.children[813] and bag:parent()==actor)
        for n,o in pairs(public.children) do
            if n~=812 then public:transfer_item(o,actor) end
        end
        world:flush();frame(500);t.reload()
        return id,public
    end
    local id,public=release_rig()
    local function last_rig()
        assert(t.marker()==id and not t.slots[13] and public.children[812]==rig)
        assert(not public.children[813] and not t.mb.is_carried_mag(813))
        assert(table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
    end
    local_release(public,last_rig)
    id,public=release_rig()
    for _,interrupt in ipairs({true,false}) do
        last_rig()
        t.loot(public)
        t.popup(bag)
        target=state().window
        cfg.allow_quick_release=false
        assert(not gui:IT_CanOpen(rig,"npc_bag"))
        assert(not browser.peek(812,rig:section(),nil,true))
        cfg.allow_quick_release=true
        local preview,entries=browser.peek(812,rig:section(),nil,true)
        assert(preview and preview.used>0 and preview.capacity==19 and #entries>0)
        last_rig()
        v=opened(rig)
        assert(E.inventory_tetris_external.title(v.path)=="QUICK RELEASE")
        assert(not E.inventory_tetris_external.allowed(nil,v.path))
        cfg.allow_quick_release_deposits=true
        assert(E.inventory_tetris_external.allowed(nil,v.path))
        cfg.allow_quick_release_deposits=false
        gui:test_take_all()
        assert(#world.queue==0)
        t.refresh()
        d=drag(v,813)
        assert(browser.between(a,state(),d,target,14,3,true))
        state().window.drag=nil
        if interrupt then
            frame()
            assert(world:deliver()==clip)
            hide()
            local journal=t.reload().inventory_tetris_storage.job
            assert(journal.context.from_path[1].source.key==E.inventory_tetris_release.managed(id).key)
            frame(500);t.reload();settle()
            placed(813,812)
            assert(not store.record(803).items[813])
        else
            settle();frame(600)
            assert(not store.record(812) and browser.locked(812))
            placed(813,803)
            hide()
        end
        t.reload();frame(500)
        last_rig()
    end
    t.loot(public)
    v=opened(rig)
    assert(#v.board.items==0 and not store.record(812))
    gui:test_take_all()
    assert(#world.queue==0)
    E.inventory_tetris_window.close(state())
    gui:test_take_all()
    assert(#world.queue==1 and world:deliver()==rig)
    t.refresh();frame(500);settle()
    assert(not t.marker() and t.slots[13]==t.pack and rig:parent()==actor)
    t.reload();t.intact()
    placed(813,803)
    assert(not t.mb.is_carried_mag(813) and table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
    assert(math.abs(t.mass()-t.initial)<.0001)
    print("PASS open Quick Release rig, Take All, interrupted mixed magazine, empty shell saves, exact original backpack return")

    -- Both endpoints in one stash. Inspecting an ordinary empty shell
    -- allocates nothing. A cancelled first deposit must leave it empty.
    send(rig,actor,stash)
    send(bag,actor,stash)
    local function same_stash()
        t.loot(stash)
        local empty=opened(rig)
        assert(not store.record(812) and #empty.board.items==0)
        local dest=state().window
        opened(bag)
        enter(1,1,801)
        local src=enter(1,1,802)
        local transfer=drag(src,807)
        cfg.allow_stash_deposits=false
        assert(not browser.between(a,state(),transfer,dest,3,2,true))
        assert(not store.record(812))
        cfg.allow_stash_deposits=true
        assert(browser.between(a,state(),transfer,dest,3,2,true))
        state().window.drag=nil
    end
    same_stash()
    hide();frame();t.reload()
    assert(not store.record(812) and not tx.busy() and placed(807,802))
    same_stash()
    frame()
    local late=assert(table.remove(world.queue))
    assert(late.item==tool and not next(world.queue))
    frame(6100);frame()
    assert(not tx.busy() and placed(807,802) and store.count(812)==0)
    hide();t.reload()
    local old_bag,old_rig=bag:weight(),rig:weight()
    local dest=store.record(812)
    local stamp=world.tags[dest.box]
    world.queue={late}
    world:flush()
    world.tags[dest.box]=stamp+100
    frame(1200)
    assert(store.record(802).items[807] and not dest.items[807])
    assert(bag:weight()==old_bag and rig:weight()==old_rig)
    world.tags[dest.box]=stamp
    frame(1200)
    assert(not store.record(802).items[807] and store.record(812).items[807])
    assert(math.abs(bag:weight()-old_bag+.25)<.0001 and math.abs(rig:weight()-old_rig-.25)<.0001)
    t.reload();t.intact()
    assert(placed(807,812).x==3 and not store.record(802).items[807])
    assert(math.abs(t.mass()+bag:weight()+rig:weight()-t.initial)<.0001)
    t.loot(stash)
    opened(rig)
    gui:test_take_all()
    assert(#world.queue==1 and world:deliver()==bag)
    t.refresh();frame(500)
    assert(rig:parent()==stash and browser.locked(812))
    E.inventory_tetris_window.close(state())
    gui:test_take_all()
    assert(#world.queue==1 and world:deliver()==rig)
    t.refresh();frame(500);settle();hide();t.reload();t.intact()
    placed(807,812)
    placed(813,803)
    assert(math.abs(t.mass()-t.initial)<.0001)
    print("PASS two external roots, cancelled first allocation, late nested delivery after reload and selective Take All")
end
