-- Load only our scripts and the minimum stock inventory interfaces. No
-- installed game, MCM, Inventory Sections, medical or magazine add-ons.
local callbacks,items,slots={}, {}, {}
local env=setmetatable({},{__index=_G})
env._G=env
env.utils_ui={UICellContainer={}}
env.ui_inventory={UIInventory={}}
env.level={object_by_id=function(id) return items[id] end}
env.printf=function() end
env.RegisterScriptCallback=function(name,fn)
    callbacks[name]=callbacks[name] or {}
    table.insert(callbacks[name],fn)
end
local function fire(name,...)
    for _,fn in ipairs(callbacks[name] or {}) do fn(...) end
end
local actor={id=function() return 0 end}
env.db={actor=actor}
function actor:item_in_slot(index) return slots[index] end
function actor:iterate_ruck(fn)
    for _,obj in pairs(items) do fn(self,obj) end
end
local function obj(id,sec)
    items[id]={id=function()return id end,section=function()return sec end,parent=function()return actor end}
    return items[id]
end
env.SYS_GetParam=function(t,sec,key,default)
    if key=="kind" and sec=="coat" then return "o_heavy" end
    if key=="kind" and sec=="medical" then return "i_medical" end
    return default
end
env.ini_file=dofile("tests/ini.lua")
local names={"inventory_tetris_inventory","inventory_tetris_profiles","inventory_tetris_skin","inventory_tetris_wrist","inventory_tetris_geometry","inventory_tetris_adaptive","inventory_tetris_layout","inventory_tetris_sort","inventory_tetris_mcm","inventory_tetris_equipment","inventory_tetris_slots","inventory_tetris_overlays","inventory_tetris_view",
    "inventory_tetris_access","inventory_tetris_kit","inventory_tetris_ground","inventory_tetris_ejection","inventory_tetris_refunds","inventory_tetris_wheel","inventory_tetris_reload","inventory_tetris_external","inventory_tetris_loot","inventory_tetris_rig_loot","inventory_tetris_sections","inventory_tetris_loot_view",
    "inventory_tetris_persistence","inventory_tetris_storage","inventory_tetris_transfer","inventory_tetris_diagnostics","inventory_tetris_cases","inventory_tetris_cartons","inventory_tetris_containers","inventory_tetris_traders","inventory_tetris_bolt_pack","inventory_tetris_bolts","inventory_tetris_trade","inventory_tetris_distribution","inventory_tetris_pickups","inventory_tetris_window","inventory_tetris_tooltip","inventory_tetris_shortcuts","inventory_tetris_pouches","inventory_tetris_hip","inventory_tetris_mounts","inventory_tetris_rigs","inventory_tetris_packs","inventory_tetris_release","inventory_tetris_recovery","inventory_tetris_bulk","inventory_tetris_selection","inventory_tetris","zzzz_inventory_tetris_release","zzzz_inventory_tetris_input","zzzz_inventory_tetris_medical"}
table.insert(names,"inventory_tetris_sources")
table.insert(names,"inventory_tetris_crafting")
table.insert(names,"inventory_tetris_service")
table.insert(names,"inventory_tetris_retrieval")
for _,name in ipairs(names) do
    local mod=setmetatable({},{__index=env})
    env[name]=mod
    setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),mod)()
end
for _,name in ipairs(names) do
    local f=env[name].on_game_start
    if f then f() end
end
local gear=env.inventory_tetris_equipment
assert(env.inventory_tetris_recovery.queue("scan")=="Load a game first.")
local rig,medical=obj(7,"it_rig_assault_mk2"),obj(8,"medical")
slots[7],slots[13]=obj(9,"coat"),obj(10,"backpack")
fire("load_state",{})
fire("actor_on_first_update")
assert(env.inventory_tetris_mcm.settings().loadout and env.inventory_tetris_mcm.settings().enabled)
assert(env.inventory_tetris_mcm.settings().require_mag_space==true)
assert(env.inventory_tetris_mcm.settings().backpack_retrieval==true)
assert(env.inventory_tetris_mcm.settings().quick_slots and env.inventory_tetris_mcm.settings().wheel_indicators)
assert(not gear.wear(medical) and gear.wear(rig))
local r,b,p,profile=gear.current()
assert(r==3 and b==6 and p==4 and profile.cols==10 and profile.capacity==24)
local data={}
fire("save_state",data)
assert(data.inventory_tetris.worn.id==7)
data.inventory_tetris.cols=18
data.inventory_tetris.rig_rows=r
data.inventory_tetris.items[8]={sec="medical",x=4,y=1,w=1,h=1,pocket=true}
fire("load_state",data)
local flags={ret_value=true}
fire("actor_on_item_before_use",medical,flags)
assert(flags.ret_value)
slots[7]=nil
fire("actor_on_item_before_use",medical,flags)
assert(not flags.ret_value and gear.rig_id()==7)
env.inventory_tetris_sections.show({mode="loot"})
fire("actor_on_item_drop",rig)
assert(not gear.rig_id())
print("PASS startup, gear and medical checks without optional add-ons")

do
    local controls=setmetatable({ini_file=function(path)
        return env.ini_file(path,{controls={key_actions="87",key_open="199",key_previous="0",
            key_send="199",key_label="156",key_lock="88",shortcut_hints="false"}})
    end},{__index=env})
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_controls.script")),controls)()
    local f=controls.snapshot()
    assert(f.shortcut_button and controls.hint(f,"actions")=="")
    assert(controls.binding(f,"actions")=="F11" and controls.binding(f,"open")=="Home")
    assert(controls.binding(f,"label")=="Num Enter" and controls.binding(f,"lock")=="F12")
    assert(controls.binding(f,"previous")=="" and controls.binding(f,"send")=="")
    print("PASS custom LTX shortcut names, disabled hints and duplicate bindings without MCM")
end

-- A save made with a wider rig keeps the rig preference but has no
-- field privileges for a missing cell before the first full refit.
local sm=obj(11,"it_rig_smersh")
local old={inventory_tetris={version=4,cols=6,rig_rows=3,worn={id=11,sec="it_rig_smersh"},items={}}}
local a=env.inventory_tetris_access
for _,pos in ipairs({{9,1},{5,3},{8,2}}) do
    old.inventory_tetris.items[8]={sec="medical",x=pos[1],y=pos[2],w=1,h=1,rig=true}
    fire("load_state",old)
    assert(a.in_rig(medical)==(pos[1]==8))
    fire("save_state",data)
    assert(data.inventory_tetris.items[8].rig and gear.rig_id()==sm:id())
    local _,_,_,layout=gear.current()
    local it={sec="medical",ids={8},index=1,w=1,h=1}
    env.inventory_tetris_layout.arrange({it},6,2,data.inventory_tetris.items,3,false,0,layout)
    assert(it.rig and env.inventory_tetris_layout.inside(layout,it,it.x,it.y,false))
end
print("PASS rig preference and field access after a narrower LTX map or a new hole")

-- Exercise the engine-facing service without any optional integrations.
local case,bandage=obj(12,"test_medical_case"),obj(13,"medical")
local loose=obj(14,"loose")
local ruck={sm,medical,case,bandage,loose,slots[13]}
function actor:iterate_ruck(fn)
    for _,v in ipairs(ruck) do fn(self,v) end
end
function actor:alive() return true end
local tick=0
env.time_global=function() return tick end
local world=dofile("tests/storage_world.lua")(env,actor,items,ruck,fire)
table.remove(ruck) -- The real pack lives in slot 13, outside the ruck.
local store,tx=env.inventory_tetris_storage,env.inventory_tetris_transfer
world.online=true
local function frame()
    tick=tick+50
    fire("actor_on_update")
end
local function settle()
    for i=1,10 do
        world:flush()
        frame()
        if not tx.busy() then return end
    end
    error("transfer did not finish")
end
local function primitives(t)
    for k,v in pairs(t) do
        assert(type(k)=="number" or type(k)=="string")
        if type(v)=="table" then primitives(v)
        else assert(type(v)=="string" or type(v)=="boolean" or type(v)=="number") end
    end
end
assert(tx.exchange("rig",sm,nil,{[8]=old.inventory_tetris.items[8]}))
settle()
local box=assert(store.record(11)).box
assert(store.count(11)==1 and medical:parent()==world.boxes[box] and not a.accessible(medical))
do
    local original=env.alife
    env.alife=function() return {} end
    assert(store.server_children(box)==nil and store.intact(store.record(11)))
    env.alife=function() return {get_children=function() error("server list pending") end} end
    assert(store.server_children(box)==false and not store.intact(store.record(11)))
    assert(not store.reconcile(store.record(11),{}))
    env.alife=original
    assert(store.count(11)==1 and store.intact(store.record(11)))
    print("PASS optional server enumeration fallback and unreadable server list fail closed")
end
local stash={id=function() return 99 end}
sm.owner=stash
world.server[11].parent_id=99
table.remove(ruck,1)
fire("actor_on_item_drop",sm)
local stored={}
fire("save_state",stored)
primitives(stored.inventory_tetris_storage)
assert(stored.inventory_tetris_storage.version==2)
stored.inventory_tetris_storage.version=1 -- 0.7 rig-only schema
stored.inventory_tetris_storage.revision=nil
fire("load_state",stored)
fire("actor_on_first_update")
local upgraded={}
fire("save_state",upgraded)
assert(upgraded.inventory_tetris_storage.version==2 and upgraded.inventory_tetris_storage.records[11].box==box)
assert(upgraded.inventory_tetris_storage.revision==2 and not stored.inventory_tetris_storage.revision)
do
    local function rejected(field,value)
        local snapshot={}
        fire("save_state",snapshot)
        snapshot.inventory_tetris_storage[field]=value
        fire("load_state",snapshot);fire("actor_on_first_update")
        assert(store.blocked() and tx.busy() and tx.hold_drops())
        assert(env.inventory_tetris_recovery.queue("refresh"):find("Queued"))
        fire("actor_on_update")
        assert(env.inventory_tetris_recovery.queue("status")=="Storage suspended.")
        assert(not tx.exchange("rig",nil,sm,{}) and #world.queue==0)
        local copy={}
        fire("save_state",copy)
        assert(copy.inventory_tetris_storage[field]==value and copy.inventory_tetris_storage.records[11].box==box)
        assert(world.boxes[box].children[8]==medical)
        fire("load_state",upgraded);fire("actor_on_first_update")
        assert(not store.blocked() and not tx.busy() and store.intact(store.record(11)))
    end
    local beta={}
    fire("save_state",beta)
    beta.inventory_tetris_storage.revision=1
    fire("load_state",beta);fire("actor_on_first_update")
    assert(store.intact(store.record(11)) and not store.blocked() and not tx.busy())
    local malformed={}
    fire("save_state",malformed)
    local manifest=malformed.inventory_tetris_storage.records[11].items
    for _,child in ipairs({71,72}) do
        manifest[child]={sec="it_pouch_small",mount="left",mount_key=5}
    end
    rejected("records",malformed.inventory_tetris_storage.records)
    rejected("version",99)
    rejected("revision",999)
    rejected("locks",{[11]={key="invalid",sec="it_rig_smersh"}})
    rejected("job",{phase="rollback",kind="rig",old=true,incoming={},outgoing={}})
    rejected("job",{phase="rollback",kind="cargo",old={id=11},incoming={},outgoing={},context={}})
    print("PASS legacy migration, incompatible versions and malformed journals preserved without replay")
end
assert(not tx.exchange("rig",nil,sm,{}) and #world.queue==0)
assert(store.count(11)==1 and not gear.rig_id())
sm.owner=actor
world.server[11].parent_id=0
table.insert(ruck,sm)
fire("actor_on_item_take",sm)
-- The box is online, but its child has yet to spawn on the client.
world.boxes[box].children[8]=nil
assert(tx.exchange("rig",nil,sm,{}))
for i=1,3 do frame() end
assert(tx.busy() and store.count(11)==1 and #world.queue==0 and world.released==0)
-- A transient server parent change alone is not a withdrawal receipt.
world.server[8].parent_id=65535
frame()
local delayed={}
fire("save_state",delayed)
assert(tx.busy() and store.count(11)==1 and #world.queue==0)
assert(delayed.inventory_tetris_storage.records[11].items[8].x==8 and world.released==0)
world.server[8].parent_id=box
world.boxes[box].children[8]=medical
medical.owner=actor
frame()
assert(tx.busy() and store.count(11)==1 and #world.queue==0)
medical.owner=world.boxes[box]
settle()
assert(gear.rig_id()==11 and a.in_rig(medical) and world.released==1)
assert(not store.record(11) and medical:parent()==actor)
print("PASS loaded Smersh stash round trip, primitive save data and delayed child spawn without add-ons")

-- A separate policy can use the same service without touching rig logic.
local commits=0
tx.register("case",{
    validate=function(j,bag,packed)
        for id,p in pairs(j.outgoing) do assert(p.sec=="medical" and bag[id] and not packed[id]) end
    end,
    before_store=function() end,
    finish=function(j,outcome)
        assert(outcome=="commit" and j.kind=="case")
        if j.new then assert(j.incoming[13].x==3 and j.incoming[13].y==2) end
        commits=commits+1
    end,
})
local function pack_case()
    assert(tx.exchange("case",case,nil,{[13]={sec="medical",x=3,y=2}}))
    assert(not tx.exchange("rig",sm,nil,{}))
    settle()
    assert(store.count(12)==1 and gear.rig_id()==11 and a.in_rig(medical))
end
pack_case()
assert(not tx.exchange("rig",nil,case,{}))
assert(not tx.exchange("rig",sm,nil,{[12]={sec=case:section()}}))
assert(tx.exchange("case",nil,case,{}))
settle()
assert(commits==2 and bandage:parent()==actor and not store.record(12))
pack_case()
local link=store.record(12)
fire("server_entity_on_unregister",world.server[12])
world.tags[12]=nil
obj(12,"test_medical_case")
local preserved={}
fire("save_state",preserved)
assert(not store.record(12) and preserved.inventory_tetris_storage.lost[link.key].box==link.box)
local report,flags=env.inventory_tetris_diagnostics.report()
assert(flags==1 and table.concat(report," "):find("quarantined test_medical_case #12",1,true))
do
    local shown={}
    env.actor_menu={set_msg=function(_,text) shown[#shown+1]=text end}
    env.inventory_tetris_access.notice("Stack locked.")
    assert(#shown==0)
    assert(env.inventory_tetris_diagnostics.log()==1)
    assert(#shown==1 and shown[1]:find("Storage report",1,true))
    env.actor_menu=nil
end
assert(bandage:parent()==world.boxes[link.box] and world.released==2)
print("PASS independent case adapter, no nested or simultaneous transfers, destroyed host and recycled ID")

-- Another adapter can opt into slot 13 without patching the pack code.
local swaps=0
tx.register("test_slot",{slot=13,validate=function() end,before_store=function() end,
    finish=function(j,outcome)
        assert(outcome=="commit" and j.kind=="test_slot")
        swaps=swaps+1
    end})
assert(not tx.exchange("case",slots[13],nil,{[14]={sec="loose"}}))
assert(tx.exchange("test_slot",slots[13],nil,{[14]={sec="loose"}}))
settle()
assert(store.count(10)==1 and loose:parent()==world.boxes[store.record(10).box])
assert(tx.exchange("test_slot",nil,slots[13],{}))
settle()
assert(swaps==2 and loose:parent()==actor and not store.record(10) and a.in_rig(medical))
print("PASS native-slot host adapter round trip without disturbing the equipped Smersh")


-- Invalidate just one child after its sibling arrived. Reusing the
-- numeric ID must not redirect either the transfer or compensation.
local second=obj(16,"medical")
local third=obj(17,"medical")
local live={sm,medical,second,third}
ruck=live
world=dofile("tests/storage_world.lua")(env,actor,items,live,fire)
world.online=true
fire("load_state",old)
fire("actor_on_first_update")
local stack={}
for _,o in ipairs({medical,second,third}) do
    stack[o:id()]={sec="medical",x=2,y=3,w=1,h=1,rig=true}
end
assert(tx.exchange("rig",sm,nil,stack))
frame()
assert(#world.queue==3)
local arrived=world:deliver()
local gone=world:deliver()
local missing=gone:id()
local locker=gone:parent()
locker.children[missing]=nil
fire("server_entity_on_unregister",world.server[missing])
world.server[missing]=nil
local replacement=obj(missing,"medical")
live[#live+1]=replacement
world.queue={}
frame()
assert(tx.busy() and #world.queue==1 and world.queue[1].item==arrived)
settle()
assert(arrived:parent()==actor and a.in_rig(arrived) and gear.rig_id()==11)
assert(replacement:parent()==actor and not a.in_rig(replacement) and store.count(11)==0)
assert(not next(locker.children) and not tx.hold_drops())
print("PASS removed child, recycled ID and compensation of surviving cargo only")

-- A returned firearm can be equipped directly by the engine before
-- the transfer poll observes it in the actor ruck. It must not be sent
-- back, counted twice, or given a loose placement.
local gun,pack=obj(31,"rifle"),obj(32,"backpack")
slots[13]=pack
ruck={gun}
world=dofile("tests/storage_world.lua")(env,actor,items,ruck,fire,slots)
world.online=true
fire("load_state",{})
fire("actor_on_first_update")
assert(tx.exchange("pack",pack,nil,{[31]={sec="rifle",x=1,y=1,w=4,h=2}}))
settle()
assert(not slots[13] and store.count(32)==1 and gun:parent()==world.boxes[store.record(32).box])
assert(tx.exchange("pack",nil,pack,{}))
frame();frame();frame()
assert(#world.queue==1 and world:deliver()==gun and slots[13]==pack)
assert(table.remove(ruck)==gun)
slots[3]=gun
fire("actor_item_to_slot",gun)
settle()
local final={}
fire("save_state",final)
assert(slots[3]==gun and not store.record(32) and not final.inventory_tetris.items[31])
assert(not next(env.inventory_tetris_packs.contents()) and not tx.hold_drops())
print("PASS firearm auto-equipped on backpack retrieval, verified receipt and no loose placement")
