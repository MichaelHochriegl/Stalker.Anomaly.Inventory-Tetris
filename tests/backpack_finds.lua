-- Force an actual loot award, then follow that same ID through the regular
-- drag, storage, pouch, reload and Quick Release endurance tests.
return function(t,dead,loot_id,kind,x,y)
    loot_id,kind=loot_id or 803,kind or 'backpack'
    local E,w=t.E,t.world
    local item=t.objs[loot_id]
    local sec=item:section()
    local source=dead and t.body or t.stash
    local id=source:id()
    local flags={death_dropped=true}
    local callbacks={}
    local tm={caches={[id]=false}}
    function tm.set_random_stash(_,_,_,box)
        tm.caches[box]="bandage"
        return box
    end
    function tm.create_random_stash(_,_,_,_,box) return tm.set_random_stash(false,nil,nil,box) end
    local function noop() end
    local function yes() return true end
    local dm={create_item_list=noop}
    local ini=dofile("tests/ini.lua")
    local rate=({backpack="10000,100,0,0,0",hip="10000,0,100,0",pouch="10000,100,0,0",case="10000,0,0,0,100"})[kind]
    local cfg={rates={legend=rate,stash_rare=rate},
        [kind=="case" and "specialist" or "field"]={models=sec,stash="1",dolg="1"}}
    local spawns=0
    local function spawn(model,owner)
        assert(model==sec and owner==source and spawns==0 and not w.server[loot_id])
        spawns=spawns+1
        return w:spawn_loot(item,owner)
    end
    local env=setmetatable({
        ini_file=function(file)
            if file:find(kind.."_loot.ltx",1,true) then return ini(file,cfg) end
            return ini(file,{settings={corpses="false",marked_stashes="false"}})
        end,
        ini_sys={section_exist=yes},death_manager=dm,treasure_manager=tm,
        se_load_var=function(_,_,k) return flags[k] end,
        se_save_var=function(_,_,k,v) flags[k]=v end,
        get_object_squad=noop,get_object_story_id=noop,IsStalker=yes,IsInvbox=yes,
        alife_storage_manager={get_state=function()return {} end},
        level={object_by_id=E.level.object_by_id,map_has_object_spot=function(_,mark)
            return mark=="treasure_searched" and 1 or 0
        end},
        RegisterScriptCallback=function(k,v) callbacks[k]=v end,
        alife_create_item=spawn,printf=noop,
    },{__index=E})
    env._G=env
    function source:name() return "source_"..id end
    source.has_info=noop
    source.character_name=source.name
    local se=w.server[id]
    se.name=source.name
    se.clsid=noop
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_rig_loot.script")),env)()
    env.start()
    callbacks.load_state({})
    local function reload()
        local save=t.reload()
        callbacks.save_state(save)
        callbacks.load_state(save)
        return save.inventory_tetris_rig_loot.assignments
    end
    if dead then
        dm.create_item_list(source,"dolg","legend",true)
        assert(flags.it_rig_loot_rolled and reload()==0)
        dm.create_item_list(source,"dolg","legend",true)
    else
        assert(tm.create_random_stash(nil,nil,nil,nil,id)==id)
        local contents=tm.caches[id]
        assert(contents=="bandage,"..sec and reload()==1 and spawns==0)
        tm.caches[id]=true
        spawn(contents:match(",(.+)$"),source)
    end
    assert(spawns==1 and item:parent()==source and w.server[loot_id].parent_id==id)
    assert(not t.store.record(loot_id) and not t.store.pinned(loot_id))
    reload()
    t.frame()
    t.loot(source)
    t.drag(loot_id,false,.05,.05)
    t.hover(x or 6,y or 6,false)
    local preview=t.a.inventory_tetris_state.last_preview
    assert(preview and preview.ok,sec)
    t.key(1,false)
    assert(#w.queue==1 and w.queue[1].item==item and w.queue[1].to==t.actor)
    w:flush()
    t.refresh()
    t.hide()
    t.settle()
    reload()
    t.frame()
    assert(item:parent()==t.actor and w.server[loot_id].parent_id==t.actor:id() and not source.children[loot_id])
    assert(not t.store.record(loot_id) and not t.store.pinned(loot_id))
    print("PASS loot pickup before endurance",dead and "body" or "stash",sec)
    return function(marker)
        assert(E.inventory_tetris_release.managed(marker))
        -- Simulate another add-on offering an active release as a treasure.
        -- Even with a guaranteed reward this must not consume an assignment.
        tm.caches[marker]=false
        tm.create_random_stash(nil,nil,nil,nil,marker)
        local snapshot={}
        callbacks.save_state(snapshot)
        assert(tm.caches[marker]=="bandage" and spawns==1)
        assert(snapshot.inventory_tetris_rig_loot.assignments==(dead and 0 or 1))
        assert(t.objs[loot_id]==item)
    end
end
