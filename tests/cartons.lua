-- Real AMGT ownership, eligibility and transactional write paths, driven by
-- player mouse gestures. Only native objects, ALife and the config are fake.
return function(t,cfg,sec,mod)
    local E,a=t.E,t.a
    local gui=a.owner
    local shell="amgt_b_9x19_ap"
    local def={loose=60,native=15,capacity=150,mass=.01}
    cfg.ammo=function(s) if s==sec then return def end end
    cfg.cartons[shell]={source=sec,tare=.045}
    cfg.accepts=function(k,s) return k==shell and s==sec end
    t.params[shell]={class="II_ATTCH",kind="w_ammo",dont_stack=true,inv_grid_width=2,inv_grid_height=1}
    local old_boxes,old_grid,old_store=E.amgt_boxes,E.amgt_grid,E.amgt_store
    local old_server,old_release=E.alife_object,E.alife_release_id
    local old_reset,old_update=gui.IMode_ResetInventories,gui.On_Item_Update
    local function addon(name)
        local m=setmetatable({},{__index=E})
        E[name]=m
        t.execute(t.upstream(mod or "Ammunition-Management-v0.1.0-alpha.4","scripts/"..name..".script"),m,name)
        return m
    end
    local store=addon("amgt_store")
    addon("amgt_grid")
    addon("amgt_boxes")
    local box,third=16500,16503
    local objects,counts,weight,released,updates,fail
    E.alife_object=function(id)
        local obj=objects[id]
        if obj then return {parent_id=E.db.actor:id(),section_name=function()return obj:section()end} end
    end
    E.alife_release_id=function(id)
        assert(counts[id]==0 and objects[id] and id~=third)
        objects[id]=nil
        t.objs[id]=nil
        released=released+1
    end
    function gui:IMode_ResetInventories()
        local list={}
        for _,o in pairs(objects) do list[#list+1]=o end
        t.populate(list)
    end
    function gui:On_Item_Update() updates=updates+1 end
    local function begin(n,rotated)
        objects,counts,weight,released,updates,fail={},{},0,0,0,false
        local items={}
        local function add(id,key,x)
            local obj=t.obj(id,key)
            objects[id]=obj
            items[id]={sec=key,w=key==shell and 2 or 1,h=1,x=x,y=3,manual=true,rotated=key==shell and rotated}
            if key==sec then
                counts[id]=15
                obj.ammo_box_size=function() return 15 end
                obj.ammo_get_count=function() return counts[id] end
                obj.ammo_set_count=function(_,v) if not fail then counts[id]=v end end
            else
                obj.set_weight=function(_,v) weight=v end
            end
        end
        add(box,shell,4)
        add(16501,sec,8)
        add(16502,sec,8)
        add(third,sec,12)
        t.load({inventory_tetris={version=4,cols=18,items=items}})
        store.write(box,shell,sec,n)
        gui:IMode_ResetInventories()
        t.show()
        a:Update()
        local s=t.check()
        assert(s.board.cells[3][4].ids[1]==box and #s.board.cells[3][8].ids==2)
        return s
    end
    for _,test in ipairs({"all","partial","shift","full","locked","stale","count","rollback","wrong","reused","busy","loot"}) do
        gui.mode=test=="loot" and "loot" or "inventory"
        local n=test=="partial" and 140 or test=="full" and 150 or 40
        local turned=test=="partial"
        local s=begin(n,turned)
        local x,y=turned and 4 or 5,turned and 4 or 3
        local storage=E.inventory_tetris_storage
        local pinned=storage.pinned
        if test=="locked" then storage.pinned=function(id) return id==box end end
        if test=="wrong" then store.write(box,shell,"ammo_9x19_fmj",n) end
        local total=30
        if test=="shift" then
            counts[s.board.cells[3][8].ids[1]]=5
            total=20
            t.key(9,true)
        end
        t.start(8,3,false)
        t.hover(x,y,false)
        local valid=test~="full" and test~="locked" and test~="wrong"
        assert(s.last_preview and s.last_preview.ok==valid and s.last_preview.x==4 and s.last_preview.y==3,test)
        if valid then assert(s.last_preview.merge==box and s.merge_badge[3].shown) end
        assert(released==0 and counts[16501]+counts[16502]==total)
        if test=="stale" then store.write(box,shell,sec,n) end
        if test=="count" then counts[16501]=14 end
        if test=="rollback" then fail=true end
        if test=="reused" then
            local new=t.obj(16502,sec)
            new.ammo_box_size=objects[16502].ammo_box_size
            new.ammo_get_count=objects[16502].ammo_get_count
            new.ammo_set_count=objects[16502].ammo_set_count
            objects[16502]=new
            a:Update()
            assert(not s.last_preview.ok)
        end
        if test=="busy" then gui.tg_info=1 end
        t.key(1,false)
        gui.tg_info=nil
        if test=="shift" then t.key(9,false) end
        storage.pinned=pinned
        for i=1,3 do a:Update() end
        t.check()
        local amount=(test=="all" or test=="loot") and 30 or test=="partial" and 10 or test=="shift" and 15 or 0
        local r=store.read(box,shell)
        if test=="wrong" then assert(not r) else assert(r.n==n+amount,test) end
        assert(counts[third]==15 and counts[16501]+counts[16502]==(test=="count" and 29 or total)-amount,test)
        assert(released==math.floor(amount/15) and updates==(amount>0 and 1 or 0),test)
        if amount>0 then assert(math.abs(weight-(.045+(n+amount)*.01))<.00001) end
        assert(s.board.cells[3][4].ids[1]==box and s.board.cells[3][12].ids[1]==third)
        t.hide()
    end
    gui.mode="inventory"
    for id=box,third do t.objs[id]=nil end
    E.amgt_boxes,E.amgt_grid,E.amgt_store=old_boxes,old_grid,old_store
    E.alife_object,E.alife_release_id=old_server,old_release
    gui.IMode_ResetInventories,gui.On_Item_Update=old_reset,old_update
    t.params[shell]=nil
    print("PASS carton fill from selected stack only, rotated partial, Shift, locks, variant, stale IDs, busy and rollback")
end
