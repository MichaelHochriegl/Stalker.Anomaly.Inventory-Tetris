-- Release once with the loaded Combat as a spare, then wear and release it.
return function(t)
    local E,w,a,store=t.E,t.world,t.a,t.store
    local sys,reader=E.SYS_GetParam,t.mb.get_data
    local empty={section="mag",loaded={},mark="empty",is_weapon=false}
    E.SYS_GetParam=function(k,sec,param,default)
        if sec=="mag" and param=="inv_grid_height" then return 2 end
        if sec=="sidearm" then
            if param=="class" then return "WP_PM" end
            if param=="inv_grid_width" then return 3 end
        end
        return sys(k,sec,param,default)
    end
    t.mb.get_data=function(id) if id==817 then return empty end return reader(id) end
    for i,sec in ipairs({"it_case_magazine","it_case_pistol","sidearm","mag"}) do
        w:spawn(t.obj(813+i,sec,sys(2,sec,"inv_weight",.3)))
    end
    t.body:transfer_item(t.objs[813],t.actor)
    w:flush()
    for _,id in ipairs({813,817}) do t.mb.mags_storage[id]=t.mb.get_data(id) end
    t.open()
    local mass=t.mass()
    local s=a.inventory_tetris_state
    local function put(v,id,x,y,invalid)
        local ok=t.storage.transfer(a,s,v,assert(t.lookup(id)),true,x,y,false,false)
        if invalid then
            assert(not ok and not t.tx.busy() and #w.queue==0 and t.objs[id]:parent()==t.actor)
            return
        end
        assert(ok)
        t.settle()
        assert(not t.lookup(id) and v.board.cells[y][x].ids[1]==id)
    end
    local v=t.popup(t.objs[814])
    assert(v.board.capacity==18)
    put(v,813,6,2)
    put(v,817,4,1)
    assert(#v.board.items==2 and v.board.used==4)
    assert(store.toggle_lock({ids={813},sec="mag"}))
    E.inventory_tetris_window.close(s)
    v=t.popup(t.objs[815])
    assert(v.board.capacity==14)
    put(v,816,2,2,true)
    put(v,816,3,2)
    E.inventory_tetris_window.close(s)
    v=t.popup(t.objs[803])
    assert(v.board.capacity==162)
    put(v,814,15,8,true)
    put(v,814,16,8)
    put(v,815,14,8)
    local keys={}
    local function verify(worn)
        for _,check in ipairs({{803,814,16,8},{803,815,14,8},{814,813,6,2},
                               {814,817,4,1},{815,816,3,2}}) do
            local host,id,x,y=unpack(check)
            if host~=803 or not worn then
                local r=assert(store.record(host))
                keys[host]=keys[host] or r.key
                local pos=assert(r.items[id])
                assert(r.key==keys[host] and pos.x==x and pos.y==y and not pos.rotated)
                assert(w.boxes[r.box].children[id]==t.objs[id] and t.objs[id]:parent()==w.boxes[r.box])
                assert(w.server[id].parent_id==r.box)
            end
        end
        assert((worn or store.count(803)==2) and store.count(814)==2 and store.count(815)==1)
        assert(store.pinned(813) and not t.carried[813] and not t.carried[817])
        assert(table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
        assert(t.mb.get_data(813).mark=="ap" and #t.mb.get_data(817).loaded==0)
    end
    t.hide()
    t.reload();t.frame();t.settle();verify()
    t.fire("actor_on_item_use",t.qr);t.settle()
    local marker=assert(t.marker())
    local public=w.boxes[marker]
    assert(not public.children[803] and t.objs[803]:parent()==t.actor and not t.slots[13])
    for id=813,817 do assert(not public.children[id]) end
    for _,o in pairs(public.children) do public:transfer_item(o,t.actor) end
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and not w.boxes[marker] and t.slots[13]==t.pack)
    t.reload();t.frame();t.settle();t.open();verify()
    assert(t.lookup(803) and math.abs(t.mass()-mass)<.0001)
    t.gui:Action_Equip(t.objs[803],"actor_bag")
    t.settle();t.hide()
    assert(t.slots[13]==t.objs[803])
    t.fire("actor_on_item_use",t.qr);t.settle()
    marker=assert(t.marker())
    public=w.boxes[marker]
    assert(public.children[814]==t.objs[814] and public.children[815]==t.objs[815])
    assert(not public.children[813] and not public.children[816] and not public.children[817])
    public:transfer_item(t.objs[815],t.actor)
    w:flush();t.frame(550);t.reload();t.frame()
    assert(t.marker()==marker and not t.slots[13])
    verify(true)
    public:transfer_item(t.objs[814],t.actor)
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and not w.boxes[marker] and t.slots[13]==t.objs[803])
    t.reload();t.frame();t.settle();t.open();verify(true)
    assert(math.abs(t.mass()-mass)<.0001 and not store.has_quarantine())
    assert(t.lookup(814).x==16 and t.lookup(814).y==8 and t.lookup(815).x==14 and t.lookup(815).y==8)
    t.gui:Action_Equip(t.pack,"actor_bag")
    t.settle()
    keys[803]=nil -- re-stowing allocates a new locker
    verify()
    assert(t.slots[13]==t.pack and math.abs(t.mass()-mass)<.0001)
    t.hide()
    E.SYS_GetParam,t.mb.get_data=sys,reader
    t.mb.mags_storage[813],t.mb.mags_storage[817]=nil,nil
    print("PASS Combat lower bays with pistol and magazine cases, mixed and empty magazines, lock and original Quick Release shell")
end
