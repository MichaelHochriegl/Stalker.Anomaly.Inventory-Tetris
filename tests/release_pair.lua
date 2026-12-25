-- Use the live storage records and inventory in the workshop preflight.
-- The separate crafting suite runs the installed GAMMA consumption chain.
local function preview(t,sec)
    local function noop() end
    local actor=t.actor
    local proxy={id=function() return actor:id() end}
    function proxy:iterate_inventory(fn)
        actor:iterate_ruck(fn)
        fn(actor,t.slots[13])
    end
    local install
    local W={UpdateItem=noop,Craft=function() error("consumed a protected pack") end}
    local env=setmetatable({db={actor=proxy},ui_workshop={UIWorkshopCraft=W},
        utils_xml={set_icon=noop},GetARGB=noop,IterateStashesInRange=false,
        RegisterScriptCallback=function(name,f) if name=="actor_on_first_update" then install=f end end},
        {__index=t.E})
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_crafting.script")),env)()
    env.start()
    install()
    local ui=setmetatable({craft_item={{}},craft_item_remain={},craft_allow={},craft_allow_r=true,
        craft_item_r={"upgrade",1},btn_craft={Enable=noop},itm_num={{SetText=noop,SetTextColor=noop}},
        itm_ico_temp={},itm_ico={}},{__index=W})
    ui:UpdateItem(1,sec,1,false)
    ui:UpdateItem(nil,"upgrade",1,true)
    assert(ui.craft_item[1][1]==828 and ui.craft_allow[1])
    return ui
end

-- Two physical packs of the same model, each with its own public and
-- private inventory. One leaves the simulated level during the other drop.
return function(t,equip,reverse)
    local E,w,store=t.E,t.world,t.store
    local level=E.level
    local add,remove,spot=level.map_add_object_spot_ser,level.map_remove_object_spot,level.map_has_object_spot
    local marks={}
    function level.map_add_object_spot_ser(id,tag)
        assert(tag=="treasure_player" and not marks[id])
        marks[id]=true
    end
    function level.map_remove_object_spot(id,tag)
        assert(tag=="treasure_player" and marks[id])
        marks[id]=nil
    end
    function level.map_has_object_spot(id,tag)
        assert(tag=="treasure_player")
        return marks[id] and 1 or 0
    end
    local original=t.slots[13]
    local first=t.objs[803]
    local sec=first:section()
    local second=w:spawn(t.obj(828,sec,first:weight()-store.record(803).weight))
    first.condition=function()return .17 end
    second.condition=function()return .92 end
    first.upgrade,second.upgrade="carry","speed"
    local eligible=E.inventory_tetris_crafting.eligible
    assert(not eligible(803,sec,t.actor:id()) and eligible(828,sec,t.actor:id()))
    local ui=preview(t,sec)
    assert(store.toggle_lock({ids={828},sec=sec}))
    ui:Craft()
    assert(not ui.craft_allow_r and not next(w.queue))
    t.reload()
    assert(E.inventory_tetris_release.protected(828),"locked spare can be destroyed by named stash action")
    assert(not eligible(803,sec,t.actor:id()) and not eligible(828,sec,t.actor:id()))
    store.toggle_lock({ids={828},sec=sec})
    assert(eligible(828,sec,t.actor:id()))
    local registry=E.alife_storage_manager.get_state().player_created_stashes
    local function deploy(pack,cargo)
        t.fire("actor_on_item_use",t.qr)
        t.fire("actor_on_item_use",t.qr)
        t.settle()
        assert(not t.slots[13])
        for id in pairs(marks) do
            local r=assert(store.record(id))
            if r.pack==pack:id() then
                assert(r.marked and registry[id]==sec and store.original_pack(r))
                assert(r.count==1 and w.boxes[r.box].children[r.pack]==pack)
                assert(not eligible(r.pack,sec,r.box))
                assert(w.boxes[id].children[cargo]==t.objs[cargo])
                return id,r.box
            end
        end
        error("missing deployment")
    end
    equip(first)
    local a,private=deploy(first,801)
    t.objs[a],t.objs[private]=nil,nil
    t.reload();t.frame(600)
    assert(not t.tx.busy() and marks[a] and not t.objs[private])
    equip(second)
    local extra=w:spawn(t.obj(829,"medkit",.1))
    t.frame(600)
    local b,other=deploy(second,829)
    assert(a~=b and private~=other and marks[a] and marks[b])
    t.reload();t.frame(600)
    assert(not t.objs[a] and not t.objs[private])
    t.objs[a],t.objs[private]=w.boxes[a],w.boxes[private]
    local function snapshot()
        local save={}
        t.fire("save_state",save)
        return save.inventory_tetris_storage
    end
    local records=snapshot().records
    records[b].pack=803
    local conflicts=E.inventory_tetris_persistence.conflicts(records)
    assert(conflicts[a] and conflicts[b] and not conflicts[801])
    records=snapshot().records
    records[a].pack_key=records[b].key
    conflicts=E.inventory_tetris_persistence.conflicts(records)
    assert(conflicts[a] and not conflicts[b])
    if not reverse then
        -- With an unknown save schema the native path must not delete
        -- either deployed marker or create a replacement backpack.
        local good,bad={},{}
        t.fire("save_state",good)
        t.fire("save_state",bad)
        bad.inventory_tetris_storage.revision=999
        t.fire("load_state",bad)
        t.fire("actor_on_first_update")
        for _,id in ipairs({a,b,t.stash:id()}) do
            local request={stash_id=id,cancel=false}
            t.fire("actor_on_stash_remove",request)
            assert(request.cancel==(id~=t.stash:id()))
        end
        assert(snapshot().revision==999 and not next(w.queue))
        t.fire("load_state",good)
        t.fire("actor_on_first_update")
        assert(store.original_pack(store.record(a)) and store.original_pack(store.record(b)))
    end
    local function take(id,locker,pack)
        local box=w.boxes[id]
        for _,obj in pairs(box.children) do box:transfer_item(obj,t.actor) end
        w:flush()
        E.inventory_tetris_release.request(id)
        E.inventory_tetris_release.request(id)
        t.frame(600);t.frame()
        assert(#w.queue==1 and w.queue[1].item==pack)
        local function reject(edit)
            local bad=snapshot()
            edit(bad.job)
            assert(not pcall(E.inventory_tetris_persistence.decode,bad,{release=true}))
        end
        reject(function(j) j.new.box=locker+1 end)
        reject(function(j) j.incoming[829]={sec=sec} end)
        reject(function(j) j.returns[pack:id()]=id end)
        w:flush()
        t.reload();t.settle();t.frame(600)
        assert(not marks[id] and not registry[id] and not w.boxes[id] and not w.boxes[locker])
        assert(pack:parent()==t.actor and w.server[pack:id()].parent_id==t.actor:id())
    end
    if reverse then
        local suit=t.slots[7]
        local cast=suit.cast_CustomOutfit
        suit.cast_CustomOutfit=function() return {bIsBackpackAvaliable=false} end
        take(b,other,second)
        assert(not t.slots[13] and marks[a] and registry[a]==sec and store.record(a).pack==803)
        suit.cast_CustomOutfit=cast
        take(a,private,first)
    else
        take(a,private,first)
        assert(t.slots[13]==first and marks[b] and registry[b]==sec and store.record(b).pack==828)
        take(b,other,second)
    end
    assert(not next(marks) and t.slots[13]==first and extra:parent()==t.actor)
    assert(first:condition()==.17 and first.upgrade=="carry" and second:condition()==.92 and second.upgrade=="speed")
    assert(store.intact(store.record(801),nil,true) and t.objs[801]:parent()==t.actor)
    assert(eligible(828,sec,t.actor:id()) and not eligible(803,sec,t.actor:id()))
    level.map_add_object_spot_ser,level.map_remove_object_spot,level.map_has_object_spot=add,remove,spot
    -- Remove only the two extra fixture objects, then recheck the complete
    -- original inventory, nested weights, marks, locks and ammunition.
    for _,obj in ipairs({extra,second}) do
        assert(not store.record(obj:id()))
        w:drop(obj)
        t.fire("server_entity_on_unregister",w.server[obj:id()])
        w.server[obj:id()],t.objs[obj:id()]=nil,nil
    end
    equip(original)
    t.reload();t.frame()
    print("PASS two marked stashes, identical backpacks, offline locker and unique return",sec,reverse and "B first" or "A first")
end
