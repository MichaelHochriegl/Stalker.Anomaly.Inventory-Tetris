-- Keep physical supplies alive across the same sequence of actions a
-- player performs. The separate wheel suite drives the real FDDA queue.
return function(t,fit,move,reload)
    local E,w,actor,o=t.E,t.world,t.actor,t.objs
    local gear,access,store=E.inventory_tetris_equipment,E.inventory_tetris_access,t.store
    local wheel,hip=E.inventory_tetris_wheel,E.inventory_tetris_hip
    local old_sys,old_item,old_eat=E.SYS_GetParam,E.IsItem,actor.eat
    local qaw,fd,console=E.haru_quick_action_wheel_mcm,E.liz_fdda_redone_consumables,E.get_console_cmd
    E.SYS_GetParam=function(k,sec,name,...)
        if sec=="water" then
            if name=="kind" then return "i_drink" end
            if name=="inv_grid_height" then return 2 end
        end
        return old_sys(k,sec,name,...)
    end
    E.IsItem=function(k,sec,...)
        if sec=="water" and (k=="multiuse" or k=="consumable") then return true end
        return old_item(k,sec,...)
    end
    local function bottle(id,uses,condition)
        local obj=w:spawn(t.obj(id,"water",.1+.1*uses))
        obj.uses=uses
        function obj:get_remaining_uses()return self.uses end
        function obj:get_max_uses()return 4 end
        function obj:condition()return condition end
        return obj
    end
    local ready,pack,spare=bottle(825,4,.81),bottle(826,3,.52),bottle(827,2,.73)
    local expected=t.mass()
    local visible,used=false,{}
    local btn={OnClick=function()error("unexpected native section use")end}
    local m={dynamic_tab_handlers={},classes={QConsumableWheelOption=btn}}
    E.haru_quick_action_wheel_mcm={GUI={Close=function()visible=false end,IsShown=function()return visible end},TAB_MANAGER=m}
    wheel.install(m)
    E.get_console_cmd=function(_,slot)if slot=="slot_0" then return "water" end end
    function actor:eat(obj)
        assert(obj:parent()==self and obj.uses>1 and not visible)
        obj.uses=obj.uses-1
        used[#used+1]=obj:id()
        expected=expected-.1
        obj:set_weight(obj:weight()-.1)
        t.fire("actor_on_item_use",obj)
    end
    local function audit()
        assert(not t.tx.busy() and not next(w.queue))
        local lines,n=E.inventory_tetris_diagnostics.report()
        assert(n==0,table.concat(lines,"\n"))
        for _,r in store.records() do assert(store.intact(r)) end
        assert(math.abs(t.mass()-expected)<.0001,t.mass().." vs "..expected)
        assert(ready:condition()==.81 and pack:condition()==.52 and spare:condition()==.73)
        assert(pack.uses==3 and pack:parent()==actor)
        for _,obj in ipairs({ready,pack,spare}) do
            local id=obj:id()
            assert(E.level.object_by_id(id)==obj and w.server[id].parent_id==obj:parent():id())
            local copies=0
            actor:iterate_ruck(function(_,child) if child:id()==id then copies=copies+1 end end)
            for _,box in pairs(w.boxes) do if box.children[id] then copies=copies+1 end end
            assert(copies==1,"lost or duplicated object "..id)
        end
    end
    t.open()
    fit(818)
    move(827,2,1,true)
    fit(814)
    move(825,1,1,true)
    local key=gear.hip_key()
    local function check_ready()
        local it=t.lookup(825)
        assert(it and it.hip==key and it.x==1 and it.y==1 and it.h==2 and store.pinned(825))
        assert(access.source(ready)=="hip" and access.source(pack,true)=="backpack")
        assert(not access.source(spare,true) and store.record(818).items[827].x==2)
        assert(math.abs(hip.weight(key)-ready:weight())<.0001)
        audit()
    end
    -- A live FDDA reservation must block even manual ownership changes.
    assert(not store.pinned(825))
    E.liz_fdda_redone_consumables={check_ready=function(cell) return cell.ID==825 end}
    local flags={ret_value=true}
    t.fire("ActorMenu_on_item_before_move",flags,nil,ready,"loot")
    assert(not flags.ret_value and not access.can_transfer(t.lookup(825),false))
    assert(not t.gui:Action_Move(825,"actor_bag") and not t.gui:Action_Drop(825,"actor_bag"))
    assert(not hip.change(t.a,t.a.inventory_tetris_state,o[818]) and not t.tx.busy())
    E.liz_fdda_redone_consumables=fd
    assert(store.toggle_lock(t.lookup(825)))
    check_ready()
    t.hide()
    visible=true
    btn.OnClick({section="water",is_multiuse=true})
    assert(#used==1 and used[1]==825 and ready.uses==3)
    t.open()
    reload()
    check_ready()
    assert(hip.change(t.a,t.a.inventory_tetris_state,o[818]))
    assert(not E.CInventory__eat(ready) and E.CInventory__eat(pack))
    t.frame()
    assert(#w.queue==1 and w.queue[1].item==ready and not E.CInventory__eat(ready))
    t.settle()
    reload()
    audit()
    assert(access.source(spare)=="hip" and not access.source(ready,true))
    t.hide()
    flags={ret_value=true}
    t.fire("on_before_key_press",77,61,false,flags)
    assert(not flags.ret_value and #used==2 and used[2]==827 and spare.uses==1)
    t.open()
    reload()
    audit()
    fit(814)
    assert(gear.hip_key()~=key and gear.hip():id()==814)
    key=gear.hip_key() -- each attachment issues a new mount stamp
    check_ready()
    -- Reserve by section as FDDA's vanilla fallback does, then release.
    t.hide()
    E.liz_fdda_redone_consumables={check_ready=function(cell)return cell.ID=="water" end}
    t.fire("actor_on_item_use",t.qr)
    assert(not E.inventory_tetris_release.pending() and not t.marker() and not next(w.queue))
    E.liz_fdda_redone_consumables=fd
    t.fire("actor_on_item_use",t.qr)
    assert(E.inventory_tetris_release.pending() and not E.CInventory__eat(pack) and E.CInventory__eat(ready))
    t.frame()
    assert(t.tx.busy() and not E.CInventory__eat(pack))
    t.settle()
    local box=w.boxes[assert(t.marker())]
    assert(box.children[818]==o[818] and box.children[826]==pack and not box.children[827])
    assert(gear.hip_key()==key and ready:parent()==actor and access.source(ready)=="hip")
    t.reload();t.frame()
    assert(not t.slots[13] and not access.source(pack,true) and not access.source(spare,true))
    assert(store.record(818).items[827].x==2 and store.pinned(825))
    for _,obj in pairs(box.children) do box:transfer_item(obj,actor) end
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and t.slots[13]==t.pack)
    t.open()
    reload()
    check_ready()
    assert(ready.uses==3 and spare.uses==1 and #used==2)
    t.hide()
    E.haru_quick_action_wheel_mcm,E.get_console_cmd,actor.eat=qaw,console,old_eat
    E.SYS_GetParam,E.IsItem=old_sys,old_item
    print("PASS three bottles, wheel, hotkey, loaded hip swaps, FDDA reservations, Quick Release, reclaim and reload with exact IDs, uses, locks and weight")
end
