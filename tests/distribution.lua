-- Uses the native GAMMA permission, exchange, refresh and menu handlers.
-- Control delivery explicitly so the source, actor and locker cannot
-- appear to acknowledge the same event on the same frame.
return function(t)
    local E,gui,a,world=t.E,t.gui,t.a,t.world
    local actor,stash,body=t.actor,t.stash,t.body
    local store,tx,boxes=t.store,t.tx,t.storage
    local auto=E.inventory_tetris_distribution
    local cfg=E.inventory_tetris_profiles.distribution_config()
    local frame,settle,hide=t.frame,t.settle,t.hide
    local src=gui.CC.npc_bag
    local function state() return a.inventory_tetris_state end
    local function obj(id) return assert(t.objs[id]) end
    local function mark(id,mode)
        gui:InitProperties(obj(id),"actor_bag")
        t.menu.clicked=assert(t.menu.entries["st_it_"..mode],id.." "..mode)
        t.U.UICellProperties.OnListItemDbClicked(t.menu)
        frame()
        assert((store.route(id,obj(id):section()) or "manual")==mode)
    end
    local function double(id,ctrl,shift)
        gui.holding_ctrl,gui.holding_shift=ctrl,shift
        gui:On_CC_Mouse1_DB("npc_bag",assert(src.indx_id[id]))
        gui.holding_ctrl,gui.holding_shift=false,false
    end
    local function contents(id,child)
        local r=assert(store.record(id),"no storage record "..id)
        assert(obj(child):parent()==world.boxes[r.box] and r.items[child],"missing "..child.." in "..id)
        return r.items[child]
    end
    local function clean()
        local log,n=E.inventory_tetris_diagnostics.report()
        assert(n==0,table.concat(log,"\n"))
        for id,r in store.records() do assert(store.intact(r),id) end
    end
    local function run()
        for i=1,100 do
            world:flush()
            t.refresh()
            if not tx.busy() and not auto.pending() and #world.queue==0 then frame() return end
        end
        error("distribution not settled "..tx.status())
    end
    local function send(id,dest)
        local o=obj(id)
        o:parent():transfer_item(o,dest)
        world:flush()
    end
    local function put(parent,id,x,y,turned)
        local v=t.popup(obj(parent))
        assert(boxes.transfer(a,state(),v,assert(t.lookup(id)),true,x,y,turned or false,false))
        settle()
        E.inventory_tetris_window.close(state())
    end
    t.open()
    assert(not gui:IT_CanMark(obj(801),"actor_bag",nil,"automatic"))
    assert(not gui:IT_CanMark(obj(800),"npc_bag",nil,"automatic"))
    mark(800,"automatic")
    mark(814,"preferred")
    assert(auto.marker(800,"it_case_medical")=="A" and auto.marker(814,"it_case_medical")=="P")
    assert(not store.record(814))
    hide()
    local saved=t.reload()
    assert(saved.inventory_tetris_storage.routes[814] and not saved.inventory_tetris_storage.records[814])
    t.loot(stash)
    local first=src.cell[src.indx_id[804]].ID
    local first_view=t.popup(obj(814))
    assert(not first_view.path[1].key)
    double(first)
    assert(auto.pending())
    assert(not gui:LMode_PutAll() and not next(world.queue))
    assert(auto.status():find("remaining=1"))
    run()
    contents(814,first)
    assert(first_view.path[1].key==store.record(814).key and first_view.board.used==1)
    assert(t.notifications[first]==1 and not store.record(800))
    t.loot(stash)
    local remain={}
    for id=804,806 do if id~=first then remain[#remain+1]=id end end
    t.veto(remain[2])
    double(remain[1],true)
    run()
    assert(store.count(814)==1 and stash.children[remain[1]] and stash.children[remain[2]])
    t.veto(nil)
    double(remain[1],true)
    frame()
    assert(tx.busy() and #world.queue==2,tx.status())
    world:deliver(2)
    t.refresh()
    assert(tx.busy() and #world.queue==1)
    run()
    assert(store.count(814)==3)
    for i=804,806 do assert(t.notifications[i]==1); contents(814,i) end
    clean()
    print("PASS automatic marks on identical empty cases, preference, child veto and out-of-order Ctrl pickup")
    hide()
    send(807,actor)
    t.open()
    put(802,807,1,1)
    contents(802,807)
    mark(814,"automatic")
    mark(815,"preferred")
    mark(816,"automatic")
    mark(818,"automatic")
    -- The small case has higher configured priority. The larger one
    -- already contains matching ammo and wins unless the small is preferred.
    hide()
    send(819,stash);send(820,stash)
    t.open()
    put(818,817,1,1)
    hide()
    t.loot(stash)
    local round=src.cell[src.indx_id[819]].ID
    local second=round==819 and 820 or 819
    double(round);run()
    local pos=contents(818,round)
    assert(pos.x==1 and pos.y==1 and not store.record(816))
    mark(816,"preferred")
    double(second);run()
    contents(816,second)
    hide()
    t.open()
    local v=t.popup(obj(816))
    local free
    for y=1,state().board.rows do
        for x=1,state().board.cols do
            if not state().board.cells[y] or not state().board.cells[y][x] then free={x,y};break end
        end
        if free then break end
    end
    assert(boxes.transfer(a,state(),v,v.board.items[1],false,free[1],free[2],false,false,false))
    settle()
    assert(not store.record(816) and store.route(816,"it_case_ammo")=="preferred")
    E.inventory_tetris_window.close(state())
    hide()
    send(second,stash)
    t.reload()
    t.loot(stash)
    local tin=E.inventory_tetris_profiles.case("it_case_ammo")
    local limit=tin.max_weight
    tin.max_weight=.15
    double(second);run()
    tin.max_weight=limit
    contents(818,second)
    assert(not store.record(816))
    clean()
    print("PASS automatic stack preference, exact weight fallback, withdrawal and empty locker retirement across reload")
    hide()
    t.open()
    put(801,802,1,1)
    put(803,801,1,1)
    put(803,815,6,1,true)
    put(803,814,9,1)
    local before=obj(803):weight()
    hide()
    t.reload()
    t.loot(body)
    local offline=store.record(803).box
    t.objs[offline]=nil
    world.online=false
    double(808)
    frame()
    assert(auto.pending() and world.woke==offline and world.boxes[offline].pinned and #world.queue==0)
    hide()
    assert(not world.boxes[offline].pinned and not auto.pending())
    world.online=true
    t.objs[offline]=world.boxes[offline]
    t.loot(body)
    local data=t.mb.get_data
    t.mb.get_data=function()end
    double(813)
    frame()
    assert(auto.pending() and not tx.busy() and not next(world.queue))
    t.mb.get_data=data
    hide()
    t.loot(body)
    t.hidden(808)
    t.veto(811)
    gui:LMode_TakeAll()
    assert(auto.pending())
    t.fire("actor_on_item_use",t.qr)
    assert(t.slots[13]==t.pack and not t.marker())
    run()
    assert(body.children[808] and body.children[811] and obj(809):parent()==actor)
    contents(814,810)
    contents(815,813)
    contents(801,802)
    assert(contents(803,815).rotated and contents(803,814).x==9)
    assert(math.abs(obj(803):weight()-before-.35)<.0001)
    assert(table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo" and not t.carried[813])
    t.hidden(nil);t.veto(nil)
    hide()
    t.reload()
    clean()
    print("PASS automatic Take All, hidden body, veto, loose item, nested medicine and rotated mixed magazine case, blocked release")
    t.loot(body)
    cfg.allow_nested=false
    double(811);run()
    contents(800,811)
    cfg.allow_nested=true
    hide()
    t.open()
    v=t.popup(obj(803))
    assert(boxes.enter(v,v.board.cells[1][9]))
    frame()
    local w=state().window
    assert(w.can_mark)
    t.cursor(false,w.x+w.width-103,w.y+14)
    t.key(1,true);t.key(1,false)
    frame()
    assert(store.route(814,obj(814):section())=="preferred")
    hide()
    send(822,stash);send(823,stash);send(824,stash)
    t.loot(stash)
    gui:LMode_TakeAll()
    frame()
    assert(#world.queue==1 and tx.busy() and auto.pending())
    local first_job=world.queue[1].item:id()
    assert(first_job==822 and not t.notifications[first_job])
    -- Simulate a save with multiple unissued assignments. Only the
    -- first pickup is recoverable. A second load never requests it again.
    saved=t.reload().inventory_tetris_storage
    assert(saved.job.phase=="pickup" and saved.job.context.loot.route==saved.routes[814].key)
    assert(#saved.job.context.path==2 and #saved.job.context.request.ids==1)
    assert(not auto.pending() and #world.queue==1)
    hide()
    t.reload()
    assert(#world.queue==1 and tx.busy())
    settle()
    contents(814,822)
    assert(stash.children[823] and stash.children[824])
    contents(802,807)
    clean()
    t.loot(stash)
    local taken=src.cell[src.indx_id[823]].ID
    double(taken)
    frame()
    assert(world:deliver()==obj(taken))
    t.refresh()
    assert(#world.queue==1 and world:deliver()==obj(taken))
    hide()
    saved=t.reload().inventory_tetris_storage
    assert(saved.job.phase=="store")
    frame()
    assert(#world.queue==1 and world.queue[1].to==actor)
    settle()
    assert(obj(taken):parent()==actor and not store.record(814).items[taken])
    assert(t.notifications[taken]==1)
    t.reload()
    clean()
    print("PASS automatic nested header, interrupted Take All, repeated pickup saves, private delivery rollback and unsent cancellation")
    local other=taken==823 and 824 or 823
    t.loot(stash)
    double(other)
    assert(auto.pending())
    gui.npc_id=body:id()
    frame()
    assert(not auto.pending() and not tx.busy() and #world.queue==0)
    t.loot(stash)
    double(other)
    hide()
    frame()
    assert(not next(world.queue) and not auto.pending())
    t.loot(stash)
    double(other,false,true)
    assert(not auto.pending() and #world.queue==1)
    run()
    assert(obj(other):parent()==actor and t.notifications[other]==1)
    hide()
    t.loot(body)
    double(808)
    frame()
    assert(world:deliver()==obj(808))
    -- Change a parent stamp after the public receipt. There must be
    -- no redirection into an identical case or retry of the pickup.
    local tag=world.tags[803]
    world.tags[803]=-99
    t.refresh()
    assert(#world.queue==0)
    frame(7100)
    world.tags[803]=tag
    settle()
    assert(obj(808):parent()==actor and not store.record(814).items[808])
    hide()
    t.reload()
    clean()
    print("PASS automatic shift bypass, source replacement, close, stale nested parent after receipt and no redirected item")
    t.open()
    mark(821,"preferred")
    t.fire("server_entity_on_unregister",world.server[821])
    assert(not store.route(821,obj(821):section()))
    mark(821,"automatic")
    mark(821,"manual")
    assert(not store.route(821,obj(821):section()))
    hide()
    t.open()
    local total=t.mass()
    assert(math.abs(total-t.initial)<.0001)
    hide()
    t.fire("actor_on_item_use",t.qr)
    settle()
    local id=assert(t.marker())
    local public=world.boxes[id]
    assert(not t.slots[13] and obj(803):parent()==actor and public.children[taken] and public.children[808])
    t.reload()
    frame(500)
    t.loot(public)
    assert(not E.inventory_tetris_access.native_stash(gui))
    local retained=boxes.destinations(state(),cfg,true)
    assert(#retained==2)
    for _,target in ipairs(retained) do assert(target.path[1].id==803) end
    assert(not gui:IT_CanMark(obj(800),"npc_bag",nil,"preferred"))
    hide()
    -- Reclaim the top-level cases first. The second backpack already
    -- belongs to the actor. Leave two items for default and opt-in pickup.
    for n,o in pairs(public.children) do
        if n~=taken and n~=808 then public:transfer_item(o,actor) end
    end
    world:flush()
    frame(500)
    t.loot(public)
    assert(#boxes.destinations(state(),cfg,true)>#retained and not cfg.from_quick_release)
    double(808)
    assert(#world.queue==1 and not auto.pending())
    run()
    assert(obj(808):parent()==actor and public.children[taken] and t.marker()==id)
    hide()
    t.reload()
    frame(500)
    t.loot(public)
    cfg.from_quick_release=true
    gui:LMode_TakeAll()
    frame()
    assert(auto.pending() and #world.queue==1 and world:deliver()==obj(taken))
    frame(550)
    assert(tx.busy() and t.marker()==id and not t.slots[13])
    t.refresh()
    assert(#world.queue==1 and world.queue[1].item==obj(taken) and world.queue[1].to==world.boxes[store.record(814).box])
    assert(t.marker()==id and not t.slots[13])
    world:flush()
    frame(550)
    contents(814,taken)
    hide()
    cfg.from_quick_release=false
    t.reload()
    frame(500);settle();frame(500);settle()
    assert(not t.marker() and not world.boxes[id] and t.slots[13]==t.pack)
    t.reload()
    assert(math.abs(t.mass()-total)<.0001)
    assert(store.route(814,obj(814):section())=="preferred")
    assert(store.route(815,obj(815):section())=="preferred")
    assert(contents(803,815).rotated and contents(803,814).x==9)
    contents(814,taken);contents(814,822);contents(815,813);contents(801,802)
    contents(802,807)
    assert(table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo" and not t.carried[813])
    clean()
    print("PASS automatic Quick Release disabled and opt-in, last nested receipt, marker, original backpack, magazine order and mass")
    hide()
    -- Save after the final public receipt, before a private send.
    -- The reconstructed job must finish before the original pack returns.
    t.open()
    hide()
    t.fire("actor_on_item_use",t.qr)
    settle()
    id=assert(t.marker())
    public=world.boxes[id]
    assert(public.children[other])
    for n,o in pairs(public.children) do
        if n~=other then public:transfer_item(o,actor) end
    end
    world:flush()
    frame(500)
    t.loot(public)
    cfg.from_quick_release=true
    double(other)
    frame()
    assert(#world.queue==1 and world:deliver()==obj(other))
    assert(tx.busy() and auto.pending())
    hide()
    saved=t.reload().inventory_tetris_storage
    assert(saved.job.phase=="pickup" and saved.job.context.loot.kind=="release" and not auto.pending())
    t.reload()
    frame(550)
    assert(not t.slots[13] and t.marker()==id and #world.queue==1)
    assert(world.queue[1].item==obj(other) and world.queue[1].to==world.boxes[store.record(814).box])
    settle()
    frame(550);settle();frame(550);settle()
    cfg.from_quick_release=false
    t.reload()
    assert(not t.marker() and not world.boxes[id] and t.slots[13]==t.pack)
    contents(814,other);contents(814,taken);contents(815,813);contents(802,807)
    assert(math.abs(t.mass()-total)<.0001)
    clean()
    print("PASS automatic saved final Quick Release pickup, two reloads, single private dispatch and loaded Smersh retained")
    hide()
    send(808,stash)
    t.loot(stash)
    state().options.distribution=false
    double(808)
    assert(not auto.pending() and #world.queue==1)
    run()
    assert(obj(808):parent()==actor)
    hide()
    send(808,stash)
    t.loot(stash)
    assert(state().options.distribution)
    gui.holding_ctrl=true
    gui:LMode_TakeAll()
    gui.holding_ctrl=false
    assert(not auto.pending() and #world.queue==1)
    run()
    assert(obj(808):parent()==actor and store.route(814,obj(814):section())=="preferred")
    clean()
    print("PASS automatic MCM pause and Ctrl Take All bypass keep assignment and native pickup")
    hide()
end
