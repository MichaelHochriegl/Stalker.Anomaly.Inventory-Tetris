-- Real pickup, storage and transfer scripts with simulated ALife streaming.
return function(t)
    local E,w,objects,store=t.E,t.world,t.objs,t.store
    local browser,sec=E.inventory_tetris_containers,"it_case_food_small"
    local function collect(id)
        local can=objects[id]
        w:drop(can)
        t.fire("actor_on_item_before_pickup",can,{ret_value=true})
        w:pickup(can)
        t.frame(150)
        for i=1,35 do
            if not t.tx.busy() and not E.inventory_tetris_pickups.status() and #w.queue==0 then return end
            if #w.queue>0 then
                assert(#w.queue==1 and w.queue[1].item==can and w.queue[1].to.pinned)
                w:flush()
            end
            t.frame()
        end
        error("loose food filing did not finish")
    end
    for i,mode in ipairs({"preferred","automatic","manual"}) do assert(store.mark_route(813+i,sec,mode)) end
    local beans=objects[817]
    collect(817)
    local r=assert(store.record(814))
    local id,key=r.box,r.key
    local box,se=w.boxes[id],w.server[id]
    local function verify(n)
        r=assert(store.record(814))
        assert(r.box==id and r.key==key and r.count==n and store.intact(r))
        assert(not store.record(815) and not store.record(816))
        assert(beans==box.children[817] and beans:parent()==box and w.server[817].parent_id==id)
        assert(math.abs(objects[814]:weight()-(.2+n*.32))<.0001)
        for other,container in pairs(w.boxes) do
            if other~=id then assert(not container.children[817]) end
        end
    end
    verify(1)
    assert(se.position.x==-900 and se.position.z==-630 and se.position.y==10 and w.bounds.min.y==-40)
    assert(box.closed and box.restricted and not box.pinned and not t.stash.closed)
    box.closed,box.restricted=false,false
    t.fire("game_object_on_net_spawn",box)
    t.fire("game_object_on_net_spawn",t.stash)
    assert(not box.closed)
    t.frame()
    assert(box.closed and box.restricted and not t.stash.closed and not t.stash.restricted)
    local dots=E.ui_hud_dotmarks
    assert(not dots.get_args_for_valid_objects(id) and dots.get_args_for_valid_objects(t.stash:id())==t.stash:id())
    assert(not E.ui_inventory.start("loot",box))
    local mode,partner=E.ui_inventory.start("loot",t.stash)
    assert(mode=="loot" and partner==t.stash)
    local gui=t.gui
    local old,source=gui.mode,gui.npc_id
    gui.mode,gui.npc_id="loot",id
    assert(not E.inventory_tetris_external.classify(gui,id))
    assert(gui:LMode_TakeAll() and not gui:LMode_PutAll())
    gui:Action_Move(beans,"npc_bag")
    local flags={ret_value=true}
    t.fire("ActorMenu_on_item_before_move",flags,id,beans,"loot","npc_bag")
    assert(not flags.ret_value and dots.take_all_from_box(id) and dots.pick_up_backpack(id))
    local data={stash_id=id}
    t.fire("actor_on_stash_remove",data)
    assert(data.cancel and not next(w.queue))
    gui.mode,gui.npc_id=old,source
    verify(1)
    print("PASS loose Baked Beans, preferred/automatic/manual food tins, private use, menu, Dot Marks and Take All guards")

    -- A locker 824 m away starts online at 1250 m. The 450 m switch
    -- distance takes effect while the player is still looking inside.
    local function stream(radius)
        if box.pinned or 824<=radius*(objects[id] and 1.1 or .9) then objects[id]=box else objects[id]=nil end
    end
    t.reload()
    stream(1250)
    local view=assert(browser.open(814,sec))
    assert(browser.read(view) and view.board and box.pinned)
    local calls=w.switches
    stream(450)
    t.frame(10500)
    assert(objects[id]==box and browser.read(view) and view.board and w.switches==calls)
    local a,b={},{}
    assert(store.inventory(store.record(814),a)==box and store.inventory(store.record(814),b)==box)
    browser.close(view)
    store.release_user(a)
    assert(box.pinned)
    store.release_user(b)
    assert(not box.pinned)
    stream(450)
    assert(not objects[id])
    collect(818)
    verify(2)
    assert(not box.pinned and w.teleports==0)
    print("PASS active locker survives radius reduction, overlapping users, release and repeated offline food filing")

    -- Reposition only verified legacy boxes. The client can expose an
    -- empty list one frame earlier than ALife delivers its real children.
    se.position=t.actor:position()
    local calls_before=w.switches
    t.reload()
    assert(w.teleports==0 and w.switches==calls_before)
    local held=box.children
    box.children={}
    t.frame(1200)
    assert(w.teleports==0 and store.count(814)==2)
    box.children=held
    local window=assert(browser.open(814,sec))
    assert(browser.read(window) and window.board)
    t.frame(1200)
    assert(w.teleports==0)
    browser.close(window)
    w.tags[id]=key+1
    t.frame(1200)
    assert(w.teleports==0)
    w.tags[id]=key
    t.frame(1200)
    assert(w.teleports==1 and not objects[id] and se.position.x==-900)
    t.frame(1200)
    verify(2)
    assert(w.teleports==1 and not box.pinned)
    se.position=t.actor:position()
    t.reload()
    t.frame(1200)
    assert(w.teleports==2 and not objects[id] and not box.pinned)
    print("PASS legacy online and offline migration, incomplete children, shared window, stale token and no load-time movement")

    local outside=w.bounds
    local underground={min={x=-50,y=-20,z=-30},max={x=50,y=5,z=30}}
    local function travel(map,gv,bounds,access)
        local before=w.teleports
        objects[id]=nil
        w.map,w.lv,w.gv,w.bounds=map,map*11,gv,bounds
        t.reload()
        t.frame(1200)
        verify(2)
        assert(w.teleports==before and not objects[id])
        if not access then return end
        w.online=false
        local v=assert(browser.open(814,sec))
        assert(browser.read(v) and not v.board and box.pinned)
        assert(w.teleports==before+1 and se.m_game_vertex_id==gv and se.m_level_vertex_id==w.lv)
        assert(se.position.y==(map==2 and 4 or 10))
        local count=w.switches
        for i=1,4 do t.frame(100);assert(browser.read(v) and not v.board) end
        assert(w.switches==count and w.teleports==before+1)
        objects[id]=box
        box.children={}
        assert(browser.read(v) and not v.board and store.count(814)==2)
        box.children=held
        assert(browser.read(v) and v.board)
        browser.close(v)
        w.online=true
        verify(2)
        assert(not box.pinned)
    end
    travel(3,44,outside,false)
    travel(2,33,underground,true)
    travel(3,44,outside,true)
    travel(1,22,outside,true)
    assert(underground.min.y==-20)
    local initial=w.serial
    local function unavailable()
        assert(not pcall(store.reference,"case",objects[815],true))
        assert(not store.record(815) and w.serial==initial)
    end
    w.bounds=nil
    unavailable()
    objects[id]=nil
    local check={}
    local prior=w.teleports
    assert(not store.inventory(r,check) and not box.pinned and w.teleports==prior)
    store.release_user(check)
    w.bounds,w.gv=outside,33
    unavailable()
    w.gv,w.lv=22,4294967295
    unavailable()
    w.lv=11
    se.online=true
    se.position=t.actor:position()
    assert(not store.inventory(r,check) and w.teleports==prior)
    store.release_user(check)
    se.online=nil
    local teleport=E.TeleportObject
    E.TeleportObject=function() error("transition pending") end
    assert(not store.inventory(r,check) and not box.pinned)
    store.release_user(check)
    E.TeleportObject=teleport
    assert(not store.inventory(r,check) and w.teleports==prior+1)
    assert(store.inventory(r,check)==box)
    store.release_user(check)
    verify(2)
    print("PASS on-demand outdoor, underground and return transitions, Y cap, invalid placement and same locker IDs")

    -- Simulate a non-persistent engine class even though its LTX filter
    -- would normally admit it. No allocation or request should be sent.
    local old_bolt=E.IsBolt
    E.IsBolt=function(obj) return obj:id()==819 end
    collect(819)
    assert(objects[819]:parent()==t.actor and not next(w.queue))
    E.IsBolt=old_bolt
    verify(2)

    -- Both levels start asleep. The second wake must not wait a full
    -- second for the first one's throttle. A late shell remains pinned
    -- across a pending transfer, even when the filing probe has finished.
    local outer=store.reference("pack",objects[803],true)
    local pack=w.boxes[outer.box]
    t.actor:transfer_item(objects[814],pack)
    w:flush()
    assert(store.reconcile(outer,store.children(pack)))
    objects[id],objects[outer.box]=nil,nil
    local can=objects[819]
    w:drop(can)
    t.fire("actor_on_item_before_pickup",can,{ret_value=true})
    w:pickup(can)
    t.frame(150)
    assert(pack.pinned and not box.pinned and E.inventory_tetris_pickups.received())
    t.frame(100)
    assert(pack.pinned and box.pinned)
    t.frame(100)
    assert(t.tx.busy() and not E.inventory_tetris_pickups.received())
    t.frame(100)
    assert(#w.queue==1 and w.queue[1].item==can and pack.pinned and box.pinned)
    t.frame(1100)
    assert(#w.queue==1 and box.pinned and pack.pinned)
    t.settle()
    verify(3)
    assert(not box.pinned and not pack.pinned and store.intact(outer))
    print("PASS non-persistent class excluded, nested preferred case awake within filing window, delayed receipt and release")
end
