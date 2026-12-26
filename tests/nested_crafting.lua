-- Installed workshop selectors and spending, real private storage and
-- stamped server parentage. Only ALife delivery and widgets are simulated.
return function(t,ui,add,click)
    local E,objects=t.E,t.objects
    local store=E.inventory_tetris_storage
    local clock=0
    E.time_global=function() return clock end
    local unregister=t.callbacks.server_entity_on_unregister
    store.start()
    local function fire(name,se)
        if name=="server_entity_on_unregister" then
            unregister(se)
            t.callbacks[name](se)
        end
    end
    local w=dofile("tests/storage_world.lua")(E,t.actor,objects,{},fire)
    w.online=true
    for _,box in ipairs({t.bench,t.near}) do
        box.children={}
        w.boxes[box:id()]=box
    end
    local function item(id,owner,sec,units)
        local o=add(id,owner,sec,units)
        if owner==t.actor then w:spawn(o) else w:spawn_loot(o,owner) end
        o:set_weight(units or 1)
        return o
    end
    local function container(id,owner,sec)
        local obj=item(id,owner,sec)
        local r=store.reference(assert(E.inventory_tetris_containers.kind(sec)),obj,true)
        return r,w.boxes[r.box],obj
    end
    local carried,bag=container(200,t.actor,"itm_backpack")
    local supply,parts=container(201,bag,"it_case_parts")
    local bench,pack,host=container(202,t.bench,"itm_backpack")
    local inner,tin=container(203,pack,"it_case_parts")
    local other,near=container(204,t.near,"itm_backpack")
    local spare,unused=container(205,t.actor,"it_case_ammo")
    local thread=item(210,bag,"sewing_thread",2)
    local spool=item(211,pack,"sewing_thread",4)
    item(212,parts,"prt_i_scrap")
    item(213,tin,"prt_i_scrap")
    item(214,near,"prt_i_scrap")
    item(215,tin,"prt_i_scrap")
    item(216,unused,"test_ammo")
    local function sync(r)
        assert(store.reconcile(r,store.children(w.boxes[r.box])))
    end
    for _,r in ipairs({supply,carried,inner,bench,other,spare}) do sync(r) end
    inner.items[215].x=3
    assert(store.toggle_lock({ids={215},sec=objects[215]:section()}))
    local native_discharge=E.utils_item.discharge
    E.utils_item.discharge=function(o)
        native_discharge(o)
        o:set_weight(o.uses)
    end
    local pending={}
    E.alife_release_id=function(id)
        assert(not pending[id] and not t.deleted[id])
        pending[id]=true
    end
    local function deliver()
        for id in pairs(pending) do
            local obj=objects[id]
            obj:parent().children[id]=nil
            fire("server_entity_on_unregister",w.server[id])
            t.deleted[id],objects[id],w.server[id]=true,nil,nil
        end
        pending={}
        store.refresh(true)
    end
    ui.toolkits_state[1]=true
    ui.recipes_items.recipe_basic_0=true
    ui.recipes[2][43]={sec="ordinary_tool",tool=1,rsp="recipe_basic_0",{"sewing_thread",3},{"prt_i_scrap",2}}
    local function preview()
        click(43)
        assert(ui.craft_allow_r and ui.itm_num[1].text=="6/3" and ui.itm_num[2].text=="2/2")
    end
    local function cancel()
        ui:Craft()
        assert(not ui.craft_allow_r and not next(pending) and not next(t.created))
        assert(thread.uses==2 and spool.uses==4 and not pack.pinned and (t.opened[200] or not bag.pinned))
    end
    t.cfg.allow_workshop_stash=false
    click(43)
    assert(not ui.craft_allow_r and ui.itm_num[2].text=="1/2")
    t.cfg.allow_workshop_stash=true
    t.cfg.allow_nearby_stashes=false
    preview()
    t.cfg.allow_nearby_stashes=true
    -- Moving the entire pack changes the root, but neither leaf parent.
    host.owner,w.server[202].parent_id=t.actor,0
    cancel()
    host.owner,w.server[202].parent_id=t.bench,1
    preview()
    ui.stashId=2
    cancel()
    ui.stashId=1
    for _,id in ipairs({200,201,202,203,210,213}) do
        preview()
        store.toggle_lock({ids={id},sec=objects[id]:section()})
        cancel()
        store.toggle_lock({ids={id},sec=objects[id]:section()})
    end
    preview()
    unregister({id=201})
    cancel()
    preview()
    t.opened[200]=true
    cancel()
    t.opened[200]=nil
    store.unpin(carried)
    preview()
    w.server[213].parent_id=1
    cancel()
    w.server[213].parent_id=inner.box
    preview()
    inner.awaiting={[213]="prt_i_scrap"}
    cancel()
    inner.awaiting=nil
    preview()
    w.tags[inner.box]=99
    cancel()
    w.tags[inner.box]=inner.key
    preview()
    spool.uses=3
    ui:Craft()
    assert(not next(pending) and not next(t.created))
    spool.uses=4
    preview()
    t.callbacks.load_state()
    cancel()
    print("PASS",t.profile,"nested workshop sources, ancestor locks, owner, token, stamp, receipts, uses and load invalidation")
    objects[inner.box],objects[other.box],objects[spare.box]=nil,nil,nil
    w.online=false
    click(43)
    assert(not ui.craft_allow_r and w.woke==inner.box and ui.it_recipe.pending)
    assert(not unused.pinned and not near.pinned and not next(w.queue))
    E.ui_workshop.UIWorkshop.Close({dlg_craft=ui})
    assert(not tin.pinned and not pack.pinned and not bag.pinned)
    ui.IsShown=function()return false end
    click(43)
    assert(not tin.pinned and not pack.pinned)
    ui.IsShown=nil
    click(43)
    clock=clock+7000
    ui:Update()
    assert(not ui.craft_allow_r and not tin.pinned and not pack.pinned and not ui.it_recipe.pending)
    click(43)
    objects[inner.box]=tin
    clock=clock+500
    ui:Update()
    assert(ui.craft_allow_r and not ui.it_recipe.pending)
    local before=host:weight()
    ui:Craft()
    ui:Craft()
    assert(pending[210] and pending[212] and pending[213] and not pending[215])
    assert(spool.uses==3 and spool:parent()==pack and t.created[1]=="ordinary_tool" and #t.created==1)
    click(43)
    assert(not ui.craft_allow_r,"pending releases were counted twice")
    deliver()
    assert(host:weight()==before-2 and inner.count==1 and inner.items[215].x==3)
    assert(store.intact(bench) and store.intact(carried) and supply.count==0 and objects[214])
    assert(not next(w.queue) and not tin.pinned and not pack.pinned)
    local data={}
    store.save(data)
    store.load(data,{})
    assert(store.intact(store.record(202)) and store.record(203).items[215].x==3)
    print("PASS",t.profile,"selective locker wake, close, delayed unregister, partial thread, workbench weight and reload")
    objects[spare.box]=unused
    local ammo=objects[216]
    local neighbour=item(217,unused,"test_ammo")
    for _,o in ipairs({ammo,neighbour}) do
        function o:ammo_box_size()return 10 end
        function o:ammo_get_count()return self.uses end
        function o:ammo_set_count(n)self.uses=n end
    end
    ammo.uses,neighbour.uses=8,3
    store.toggle_lock({ids={217},sec=objects[217]:section()})
    local extra=item(218,pack,"test_ammo",5)
    extra.ammo_get_count,extra.ammo_box_size,extra.ammo_set_count=ammo.ammo_get_count,ammo.ammo_box_size,ammo.ammo_set_count
    sync(store.record(205))
    sync(store.record(202))
    ui.recipes[2][43]={sec="test_ammo",tool=1,rsp="recipe_basic_0",{"test_ammo",1},{"sewing_thread",1}}
    click(43)
    assert(ui.craft_allow_r and ui.itm_num[1].text=="13/10")
    ui:Craft()
    assert(ammo.uses==3 and neighbour.uses==3 and pending[218] and spool.uses==2 and #t.created==2)
    deliver()
    print("PASS",t.profile,"nested round cost, native ammo output count and locked partial neighbour")

    -- A stowed rig stores the mount and its lane in the same private box.
    -- A side change keeps both the ALife owner and the ingredient ID.
    w.online=true
    E.inventory_tetris_layout=t.module("inventory_tetris_layout")
    E.inventory_tetris_ground={protected=function()return false end}
    E.inventory_tetris_inventory.footprint=function()return 1,1 end
    E.inventory_tetris_access.magazine=function()return false end
    E.inventory_tetris_pouches=t.module("inventory_tetris_pouches")
    local rig,vest=container(220,pack,"it_rig_smersh")
    item(221,vest,"it_pouch_utility")
    item(222,vest,"prt_o_fabrics_1")
    item(223,vest,"prt_o_fabrics_1")
    sync(rig)
    sync(store.record(202))
    local key=store.mark_mount(221)
    local function mount(side)
        rig.items[221]={sec="it_pouch_utility",mount=side,mount_key=key}
        local grid=E.inventory_tetris_profiles.expanded(rig.sec,E.inventory_tetris_pouches.mounts(rig.items))
        for id=222,223 do
            rig.items[id]={sec="prt_o_fabrics_1",x=grid.mounts[side].offset+id-221,y=1,w=1,h=1}
        end
        assert(E.inventory_tetris_pouches.audit(rig.sec,rig.items))
    end
    local index
    for i,r in ipairs(ui.recipes[2]) do if r.sec=="it_rig_cutaway" then index=i end end
    mount("left")
    click(assert(index))
    assert(ui.craft_allow_r)
    mount("right")
    ui:Craft()
    assert(not next(pending) and #t.created==2)
    click(index)
    store.toggle_lock({ids={221},sec="it_pouch_utility"})
    ui:Craft()
    assert(not next(pending) and #t.created==2)
    store.toggle_lock({ids={221},sec="it_pouch_utility"})
    click(index)
    ui:Craft()
    assert(pending[211] and pending[222] and pending[223] and not pending[221])
    deliver()
    assert(t.created[3]=="it_rig_cutaway" and store.intact(store.record(202),nil,true))
    print("PASS",t.profile,"shipped rig recipe, moved and locked mounted pouch, intact workbench pack")
    dofile("tests/workshop_sources.lua")(t,ui,click,w,item,container,sync,deliver,
        function() clock=clock+500 end,function()return pending end)

end
