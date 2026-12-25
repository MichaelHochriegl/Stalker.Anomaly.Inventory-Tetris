-- Continue through item consumption AND the next inventory open. The
-- actor has two partial bottles immediately after FDDA uses the ready one.
return function(t,press,drain)
    local E,actor,stash=t.E,t.actor,t.stash
    local hip,pack=t.drink,t.objects[1]
    local events={}
    local register=E.RegisterScriptCallback
    E.RegisterScriptCallback=function(name,fn) events[name]=fn end
    local stacker=t.load("zatura_autostack","Jack Harris's Anti Lag")
    stacker.on_game_start()
    -- Load the real FCH wrapper around Zatura. Some builds expose
    -- GUI_on_show locally, so do not replace the registered callbacks.
    E.item_cooking,E.bind_item={UICook={}},{}
    E.utils_ui.UICellItem={}
    E.demonized_geometry_ray={}
    E.xcoiotex_risk={handle_actor_slip=function()return false end,check_crack_chance=function()return false end}
    local fill=t.load("haruka_fill","HaruFillableCanteens-EFTHS-Compat-0.1.0")
    fill.waters.water=true -- simulated section for a refillable flask
    local fch=t.load("zzz_fch","Fillable_Canteens_HARDCORE")
    assert(fch.onServerEntityUnegister)
    E.RegisterScriptCallback=register
    local function sorted(items,order)
        local keys,i={},0
        for key in pairs(items) do keys[#keys+1]=key end
        table.sort(keys,function(a,b) return order(items,a,b) end)
        return function()
            i=i+1
            if keys[i] then return keys[i],items[keys[i]] end
        end
    end
    local old_sorted,old_event=E.spairs,E.CreateTimeEvent
    local old_release,old_box=E.alife_release,E.IsInvbox
    local old_eat,old_inventory=actor.eat,actor.iterate_inventory
    local gui=E.ui_inventory.GUI
    local old_partner=gui.GetPartner
    local partner,reverse,writes,releases=nil,false,0,0
    gui.GetPartner=function()return partner end
    E.spairs=sorted
    E.IsInvbox=function(obj)return obj==stash end
    E.CreateTimeEvent=function(_,_,_,f)assert(f())end
    local create,empties,released=E.alife_create_item,0,nil
    E.alife_create_item=function(sec,owner)
        if sec=="items_anm_dummy" then return create(sec,owner) end
        assert(sec=="empty_canteen" and owner==actor)
        empties=empties+1
    end
    E.alife_release=function(obj)
        releases,released=releases+1,obj
        fch.onServerEntityUnegister({section_name=function()return "flask" end})
    end
    function actor:iterate_inventory(fn)
        if partner then return end
        if fn(self,reverse and hip or pack) then return end
        fn(self,reverse and pack or hip)
    end
    for _,obj in ipairs({hip,pack}) do
        obj.get_max_uses=function()return 4 end
        obj.set_remaining_uses=function(self,n)writes=writes+1;self.uses=n end
    end
    function actor:eat(obj)
        old_eat(self,obj)
        if obj:section()=="water" then
            obj.uses=obj.uses-1
            events.actor_on_item_use(obj)
            fill.actor_on_item_use(obj)
        end
    end
    local function reopen()
        events.GUI_on_show("UIInventory")
        events.GUI_on_hide("UIInventory")
        -- Fillable Canteens also registers the stacker's show callback on hide.
        events.GUI_on_show("UIInventory")
    end
    -- Positive control with the installed unguarded script. The order of
    -- equal entries decides which physical bottle gets topped back up.
    hip.uses,pack.uses=3,3
    reopen()
    assert(hip.uses==4 and pack.uses==2 and writes>0)
    local access=E.inventory_tetris_access
    access.install_serving_guard()
    local protected=stacker.spairs
    access.install_serving_guard()
    assert(stacker.spairs==protected and E.spairs==sorted)
    writes=0
    for _,flip in ipairs({false,true}) do
        reverse=flip
        for _,how in ipairs({"dynamic","saved","key"}) do
            t.reset()
            hip.uses,pack.uses=4,3
            if how=="key" then press(191,false)
            else
                -- Also cover an ordinary drink with no quick-slot binding.
                if how=="dynamic" then t.quick.slot_0,t.quick.slot_3=nil,nil end
                local entry=how=="dynamic" and t.tab(4).water or t.saved.water
                t.hover(t.button(entry,7),"READY","Hip pouch"):Click()
                t.quick.slot_0,t.quick.slot_3="water","water"
            end
            drain()
            assert(t.trace().last==hip:id() and t.trace().eaten==1 and hip.uses==3 and pack.uses==3)
            if E.western_goods_core then assert(t.trace().western==hip:id()) end
            reopen()
            reopen()
            assert(hip.uses==3 and pack.uses==3 and writes==0 and releases==0)
        end
    end
    local ui=E.ui_inventory.UIInventory
    local function manual(obj,expected,mouse)
        t.reset()
        t.manual(true)
        ui[mouse](gui,"actor_bag",1)
        ui.Action_Use(gui,obj,"actor_bag")
        t.manual(false)
        drain()
        assert(t.trace().eaten==1 and t.trace().last==expected and t.trace().check==expected,
            ("expected %d, check %s ate %s x%s"):format(expected,tostring(t.trace().check),tostring(t.trace().last),tostring(t.trace().eaten)))
        assert(not E.quick_use_prio.last_bag)
    end
    hip.uses,pack.uses=2,4
    manual(pack,hip:id(),"On_CC_Mouse2") -- unguarded Utjan
    access.install_manual_guard()
    local hook=ui.Action_Use
    access.install_manual_guard()
    assert(hook==ui.Action_Use)
    hip.uses=1
    manual(pack,pack:id(),"On_CC_Mouse2")
    assert(hip.uses==1 and pack.uses==3)
    hip.uses,pack.uses=4,1
    manual(hip:id(),hip:id(),"On_CC_Mouse1_DB")
    assert(hip.uses==3 and pack.uses==1)
    pack.uses=2
    t.opt.enabled=false
    manual(hip,pack:id(),"On_CC_Mouse2")
    t.opt.enabled=true
    print("PASS Utjan manual right-click and double-click respect exact ID, master opt-out and FCH wrapper")
    -- A pair that would normally cost a physical item must stay intact.
    hip.uses,pack.uses=1,1
    reopen()
    assert(writes==0 and releases==0 and empties==0)
    t.reset()
    press(191,false)
    drain()
    assert(hip.uses==0 and pack.uses==1 and released==hip and releases==1 and empties==1)
    print("PASS Haruka and Fillable Canteens last sip returns one empty canteen and preserves the other bottle")
    E.alife_create_item=create
    releases,hip.uses=0,1
    partner,hip.owner,pack.owner=stash,stash,stash
    stash.iterate_inventory_box=function(self,fn)fn(self,hip);fn(self,pack)end
    local record=E.inventory_tetris_storage.record
    E.inventory_tetris_storage.record=function(id)
        if id==stash:id() then return {kind="release",stationary=true} end
    end
    reopen()
    assert(writes==0 and releases==0)
    E.inventory_tetris_storage.record=record
    hip.uses,pack.uses=3,3
    reopen()
    assert(writes>0 and releases==0 and hip.uses+pack.uses==6)
    partner,hip.owner,pack.owner=nil,actor,actor
    t.opt.enabled=false
    hip.uses,pack.uses,writes=3,3,0
    reopen()
    assert(writes>0 and releases==0)
    t.opt.enabled=true
    hip.uses=2
    stash.iterate_inventory_box=nil
    gui.GetPartner=old_partner
    actor.eat,actor.iterate_inventory=old_eat,old_inventory
    E.spairs,E.CreateTimeEvent=old_sorted,old_event
    E.alife_release,E.IsInvbox=old_release,old_box
    print("PASS 4/3 hip and backpack bottles stay 3/3 after FDDA and reopening, both orders, Quick Release and ordinary stash")
end
