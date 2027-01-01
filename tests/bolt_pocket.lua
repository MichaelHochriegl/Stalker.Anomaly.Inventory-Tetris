-- Installed player cells and context menu. Simulate delayed destruction
-- and delayed births, with a native save at each conversion boundary.
return function(t)
    local E,w,a,o,g,cc=t.E,t.world,t.actor,t.objs,t.gui,t.a
    local lookup,isbolt,create,load,save=E.alife_object,E.IsBolt,E.alife_create_item,E.se_load_var,E.se_save_var
    local all,each=a.iterate_inventory,a.inventory_for_each
    local api=E.itms_manager
    local pending,tags,arrivals={},{},{}
    local function remove(id)
        w:drop(o[id])
        o[id],w.server[id]=nil,nil
    end
    local function spawn(id,sec)
        local item=t.obj(id,sec,.01)
        item.throwable=true
        item.destroy_object=function(self)
            assert(self==item)
            pending[#pending+1]=id
        end
        w:spawn(item)
    end
    E.IsBolt=function(obj) return obj.throwable end
    E.alife_object=function(id) if not (o[id] and o[id].throwable) then return lookup(id) end end
    a.iterate_inventory=a.iterate_ruck
    function a:inventory_for_each(fn)
        self:iterate_ruck(function(_,obj) if obj~=t.slots[6] then fn(obj) end end)
    end
    E.se_load_var=function(id,owner,key)
        if key=="inventory_tetris_throwables" then return tags[id] end
        return load(id,owner,key)
    end
    E.se_save_var=function(id,owner,key,value)
        if key=="inventory_tetris_throwables" then tags[id]=value return end
        return save(id,owner,key,value)
    end
    local pack=15300
    E.alife_create_item=function(sec,owner)
        assert(owner==a)
        if sec=="bolts_pack" then
            w:spawn(t.obj(pack,sec,.35))
            return w.server[pack]
        end
        local id=15400+#arrivals
        arrivals[#arrivals+1]={id,sec}
        return {id=id}
    end
    local function check(x,y)
        local data={}
        api.save_state(data)
        assert((data.bolts.bolt or 0)==x and (data.bolts.bolt_bullet or 0)==y,
            tostring(data.bolts.bolt).."/"..tostring(data.bolts.bolt_bullet))
    end
    t.open()
    local s=cc.inventory_tetris_state
    local used,capacity,mass=s.board.used,s.board.capacity,t.mass()
    t.hide()
    local size=E.inventory_tetris_profiles.throwables_per_pack()
    local cartridges=size-15+1
    for i=1,size-1 do spawn(15200+i,i<=15 and "bolt" or "bolt_bullet") end
    t.open()
    assert(not g:IT_CanPackThrowables(o[15201],"actor_bag"))
    t.hide()
    spawn(15200+size,"bolt_bullet")
    spawn(15201+size,"bolt_bullet")
    t.open()
    local row=s.board.bolts.cells[1]
    assert(#row[1].ids==15 and #row[2].ids==cartridges)
    assert(s.board.used==used and s.board.capacity==capacity and math.abs(t.mass()-mass-.01*(size+1))<.00001)
    assert(s.panes.bolts.bottom<=s.panes[false].y and s.panes.bolts.width>=2*s.panes.bolts.dx)
    for i=1,2 do
        local p=s.panes.bolts
        t.trade.point(cc,cc.st.ox+p.left+(i-.5)*p.dx,cc.st.oy+p.top+p.dy/2)
        cc:Update()
        assert(E.inventory_tetris_view.hit(cc,s)==row[i].ci and not E.inventory_tetris_view.cursor(cc,s))
    end
    local cargo=assert(E.inventory_tetris_packs.contents(s,t.pack:id()))
    assert(not cargo[15201] and not cargo[15200+size])
    local data={}
    t.fire("save_state",data)
    assert(not data.inventory_tetris.items[15201] and not data.inventory_tetris.items[15200+size])
    local view=t.popup(o[803])
    assert(not t.storage.transfer(cc,s,view,row[1],true,1,1,false,false))
    E.inventory_tetris_window.close(s)
    t.hide()
    t.loot(t.stash)
    assert(g:Action_Move(o[15201],"actor_bag")==false and not next(w.queue))
    assert(g:Action_Move_All(o[15201],"actor_bag")==false and not next(w.queue))
    t.hide()
    t.open()
    print("PASS #39 two Bolt Pocket cells, hover, normal weight, no backpack cells, stash, locker or Quick Release cargo")
    local head=s.board.bolts.cells[1][1].ids[1]
    local function menu()
        g:InitProperties(o[head],"actor_bag")
        t.menu.clicked=assert(t.menu.entries.st_it_throwables)
    end
    menu()
    local member=o[15205]
    o[15205]=setmetatable({},{__index=member})
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    assert(not o[pack] and not next(pending))
    o[15205]=member
    local make=E.alife_create_item
    E.alife_create_item=function() return nil end
    menu()
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    assert(not t.tx.busy() and not o[pack] and not next(pending))
    check(15,cartridges)
    E.alife_create_item=make
    local stamp,release=E.se_save_var,E.alife_release
    E.se_save_var=function() end
    E.alife_release=function(se) assert(se==w.server[pack]) remove(pack) end
    menu()
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    assert(not o[pack] and not next(pending))
    check(15,cartridges)
    E.se_save_var,E.alife_release=stamp,release
    t.frame()
    assert(not t.tx.busy())
    t.hide()
    t.open()
    menu()
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    assert(t.tx.busy() and #pending==size and tags[pack]=="v1:15:"..(size-15),tostring(tags[pack]))
    g:IT_PackThrowables(head,"actor_bag")
    assert(#pending==size)
    check(0,1)
    for i=1,12 do remove(pending[i]) end
    check(0,1)
    t.frame(10000)
    assert(#pending==size and t.tx.busy())
    for i=13,size do remove(pending[i]) end
    t.frame()
    assert(not t.tx.busy())
    check(0,1)
    t.hide()
    t.reload()
    t.open()
    local v=t.popup(o[803])
    assert(t.storage.transfer(cc,s,v,assert(t.lookup(pack)),true,1,1,false,false))
    t.settle()
    assert(t.store.count(803)==1)
    t.hide()
    t.reload()
    t.open()
    v=t.popup(o[803])
    local it=assert(v.board.cells[1][1])
    local x,y=E.inventory_tetris_layout.vacancy(s.board,it,false,false)
    assert(t.storage.transfer(cc,s,v,it,false,x,y,false,false))
    t.settle()
    t.hide()
    assert(o[pack]:parent()==a and not t.tx.busy())
    print("PASS #39 original GAMMA pack verified before spending inputs, stale menu, repeated click, delayed removal and locker reload")
    local normal=t.obj(15301,"bolts_pack")
    assert(api.actor_on_item_use(normal)=="native")
    o[15301]=nil
    local flags={ret_value=true}
    api.ini_manager={r_float_ex=function() return size end}
    api.actor_on_item_before_use(o[pack],flags)
    assert(flags.ret_value==false)
    api.ini_manager=nil
    flags.ret_value=true
    api.actor_on_item_before_use(o[pack],flags)
    assert(flags.ret_value==true)
    api.actor_on_item_use(o[pack])
    api.actor_on_item_use(o[pack])
    t.frame()
    assert(not next(arrivals))
    check(0,1)
    remove(pack)
    tags[pack]=nil
    check(15,cartridges)
    t.frame()
    assert(#arrivals==size)
    for i=1,13 do spawn(unpack(arrivals[i])) end
    check(15,cartridges)
    t.frame(10000)
    assert(#arrivals==size)
    for i=14,size do spawn(unpack(arrivals[i])) end
    t.frame()
    check(15,cartridges)
    assert(not t.tx.busy() and math.abs(t.mass()-mass-.01*(size+1))<.00001)
    for _,birth in ipairs(arrivals) do remove(birth[1]) end
    remove(15201+size)
    assert(math.abs(t.mass()-mass)<.00001)
    E.alife_object,E.IsBolt,E.alife_create_item,E.se_load_var,E.se_save_var=lookup,isbolt,create,load,save
    a.iterate_inventory,a.inventory_for_each=all,each
    print("PASS #39 normal packs delegated, repack honors cap, delayed exact mix on opening and interrupted saves")
end
