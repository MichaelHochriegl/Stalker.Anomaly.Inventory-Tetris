-- Real Priler loadout, selection, ejection and delayed reload functions.
-- Only the engine, weapon state, timers and ownership are simulated.
return function(method,execute,binderSource,magSource)
local E=setmetatable({ini_file=dofile("tests/ini.lua")},{__index=_G})
E._G=E
local function noop() end
local function no() return false end
local function yes() return true end
local function module(name)
    local t=setmetatable({},{__index=E})
    E[name]=t
    return t
end
local function addon(name)
    local t=module("inventory_tetris_"..name)
    setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_"..name..".script")),t)()
    return t
end
local handlers={}
function E.RegisterScriptCallback(name,fn)
    handlers[name]=handlers[name] or {}
    table.insert(handlers[name],fn)
end
local function send(name,...)
    for _,fn in ipairs(handlers[name] or {}) do fn(...) end
end
local function copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=copy(v) end
    return out
end
function E.copy_table(out,src)
    for k,v in pairs(src) do out[k]=copy(v) end
end
local shapes={short={1,1,"small"},mag={1,2,"medium"},long={1,3,"large"},drum={2,2,"large"}}
function E.SYS_GetParam(_,sec,key,default)
    local dims=shapes[sec]
    if key=="is_mag" then return dims~=nil end
    if key=="inv_grid_width" then return dims and dims[1] or 1 end
    if key=="inv_grid_height" then return dims and dims[2] or 1 end
    if key=="mag_size" then return dims[3] end
    if key=="kind" and sec=="aid" then return "i_medical" end
    return default
end
local actor={id=function() return 0 end,iterate_belt=noop}
local objects,places,timers,drops,clock,gun,held,delayed,removed
E.db={actor=actor}
E.level={object_by_id=function(id) return objects[id] end}
E.time_global=function() return clock end
E.utils_item={in_actor_inv=function(obj) return obj:parent()==actor end}
function actor:inventory_for_each(fn)
    for _,o in pairs(objects) do fn(o) end
end
local function object(id,sec)
    local obj={id=function() return id end,section=function() return sec end,parent=function() return actor end}
    objects[id]=obj
    return obj
end
function actor:item_in_slot(i) if i==2 then return gun end end
function actor:active_item() return held end
function actor:drop_item(obj)
    assert(obj:parent()==self and obj:id()==88,"wrong magazine dropped")
    drops[#drops+1]=obj
    obj.parent=noop
    send("actor_on_item_drop",obj)
end
E.inventory_tetris_wrist={worn=no,mark=noop}
E.inventory_tetris_transfer={busy=no,hold_drops=no}
E.inventory_tetris_storage={guarded=no,mount_matches=yes}
E.GetActorMenu=noop
E.CGameObject_NetSpawn=noop
E.IsWeapon=yes
E.get_object_by_id=E.level.object_by_id
E.alife_create_item=function(sec,parent)
    assert(parent==actor and not objects[88])
    object(88,sec)
    return {id=88}
end
local function remove(id)
    objects[id]=nil
    send("server_entity_on_unregister",{id=id})
end
E.alife_release_id=function(id)
    if delayed then removed=id else remove(id) end
end

E.mags_patches={has_loadout_slots=yes}
local mb=module("magazine_binder")
local m=module("magazines")
local function native(t,src,names)
    for name in names:gmatch("%S+") do execute(method(src,name),t,name) end
end
mb.loadout_slots,mb.loadout_bonus_providers={},{}
mb.validate_wep=noop
mb.get_loadout_slots=function() return 4,3,2 end
native(mb,binderSource,[[register_loadout_bonus update_loadout_slots get_loadout_size validate_loadout
    get_carried_mags get_total_carried get_size room_in_pouch toggle_carried_mag is_carried_mag
    get_data set_data valid_mag_data get_mag_loaded]])
m.is_carried_mag,m.toggle_carried_mag,m.get_carried_mags=mb.is_carried_mag,mb.toggle_carried_mag,mb.get_carried_mags
m.get_mag_loaded,m.set_mag_data,m.get_mag_data=mb.get_mag_loaded,mb.set_data,mb.get_data
m.room_in_pouch=mb.room_in_pouch
m.is_supported_weapon,m.is_magazine,m.is_compatible=yes,yes,yes
-- Priler distinguishes a live weapon (engine userdata) from a totals table.
m.type=function(obj) if gun and obj==gun then return "userdata" end return type(obj) end
m.print_dbg,m.dump_data,m.prep_weapon,m.inventory_refresh=noop,noop,noop,noop
m.stack={peek=function(t) return t[#t] end,pop=table.remove,push=table.insert}
m.weapon_in_slot=yes
m.retain_round=no
m.get_config=function(k) return ({ejection=2,mag_unequip_trs=95,three_hands=true})[k] end
m.create_time_event=function(_,name,_,fn,...)
    local args={...}
    timers[name]=function() return fn(unpack(args)) end
end
E.mags_patches.create_time_event=m.create_time_event
m.ACTION_RELOAD,m.ACTION_NONE=1,0
m.do_interrupt=function() m.action_state=0 end
m.ACTION_LOAD_MAG=2
m.action_start_magload=function() m.action_state=2 end
m.get_magazine_caliber=function()return {"fmj"} end
m.get_mag_time=function()return 0 end
m.invert_table=function()return {fmj=1} end
m.IsMoveState=no
m.begin_round_loop,m.diag_reason,m.timed_refresh=noop,noop,noop
m.round_silent=true
m.xr_sound={set_sound_play=noop}
m.last_time=0
native(m,magSource,[[begin_mag_load load_magazine fast_load_magazine is_loading_mag find_next_box]])
m.load_timeout,m.ammo_maps={},{}
native(m,magSource,[[find_magazine count_magazines get_dominant_round action_in_progress do_interrupt_reload retain_magazine
    on_key_press actor_on_weapon_reload action_start_reload count_ammo refund_ammo
    eject_magazine timer_eject_magazine load_weapon]])
execute("local last_ejected,save_round=nil,0\n"..method(magSource,"delay_load_weapon"),m,"Priler delayed load")
-- Observe the exact boundary before Priler clears the incoming magazine.
local native_load,before_load=m.load_weapon
m.load_weapon=function(weapon,mag,...)
    if before_load then
        local check=before_load
        before_load=nil
        assert(mag==objects[1] and places[1].rig and mb.get_data(1).loaded[1]=="fmj")
        check()
    end
    return native_load(weapon,mag,...)
end

addon("layout")
addon("inventory")
addon("ground")
local profiles=addon("profiles")
profiles.init()
addon("controls")
local menu=addon("mcm")
local default
for _,page in ipairs(menu.on_mcm_load().gr) do
    for _,option in ipairs(page.gr) do
        if option.id=="require_mag_space" and option.type=="check" then default=option.def end
    end
end
assert(default==true and menu.settings().require_mag_space==true)
local gear=addon("equipment")
addon("bolts")
local access=addon("access")
local ejection=addon("ejection")
addon("refunds")
addon("reload")
gear.start()
access.start({},0)
ejection.start(noop)
local require_space,logging=true,false
E.ui_mcm={get=function(path)
    if path=="inventory_tetris/access/require_mag_space" then return require_space end
    if path=="inventory_tetris/support/logging" then return logging end
end}
local function mode(value)
    require_space=value
    send("on_option_change")
    assert(access.enabled("require_mag_space")==value)
end
local function reset(sec,rounds,mount,rig,side)
    assert(not ejection.pending() and not before_load)
    objects,places,timers,drops,clock,delayed,removed={},{},{},{},0,false,nil
    mb.mags_storage,mb.carried_mags={},{}
    rig=rig or "it_rig_smersh"
    object(90,rig)
    if mount then object(91,mount) end
    gear.load({id=90,sec=rig,mounts=mount and {[side or "left"]={id=91,sec=mount,key=1}}})
    gun=object(50,"weapon")
    held=gun
    gun.state=7
    gun.get_state=function() return gun.state end
    gun.weapon_in_grenade_mode=no
    gun.switch_state,gun.force_unload_magazine,gun.unload_magazine=noop,noop,noop
    gun.get_ammo_in_magazine=function() return 0 end
    mb.set_data(50,{section=sec or "mag",loaded=rounds or {"fmj","ap","fmj"},is_weapon=true})
    m.action_state=0
    send("load_state",{})
    access.bind(places,18,(gear.current()))
    send("actor_on_first_update")
end
local function place(id,sec,x,y,turn,ammo)
    local obj=object(id,sec)
    local w,h=E.inventory_tetris_inventory.footprint(sec)
    places[id]={sec=sec,w=w,h=h,x=x,y=y,rig=true,rotated=turn or false}
    if shapes[sec] then
        mb.set_data(id,{section=sec,loaded=ammo or {"fmj"},is_weapon=false})
        assert(mb.toggle_carried_mag(id))
    end
    return obj
end
local function fill(available)
    for y,row in ipairs({"11111111","11111111",".1.1.1.."}) do
        for x=1,#row do
            local n=(y-1)*8+x
            if row:sub(x,x)=="1" and not available[n] then place(100+n,"aid",x,y) end
        end
    end
end
local function begin()
    m.action_state=1
    assert(not m.delay_load_weapon(50,objects[1],{}))
    assert(ejection.pending() and access.magazine_busy() and timers.timer_eject_50)
    assert(table.concat(mb.get_mag_loaded(1).loaded,",")=="fmj")
end
local function tick()
    clock=clock+10
    send("actor_on_update")
end
local function finish(interrupt)
    if interrupt then held=nil end
    gun.state=0
    assert(m.delay_load_weapon(50,objects[1],{}))
    tick()
end
local function returned(x,y,turn)
    assert(not ejection.pending() and #drops==0 and places[88] and places[88].rig)
    assert(places[88].x==x and places[88].y==y and places[88].rotated==(turn or false))
    assert(mb.is_carried_mag(88) and access.ready_mag(objects[88]))
end

reset()
assert(not E.mags_patches.has_loadout_slots())
gear.options({enabled=false})
assert(E.mags_patches.has_loadout_slots())
gear.options({enabled=true})
for i=1,16 do place(i,"short",(i-1)%8+1,math.ceil(i/8),false,{"fmj",tostring(i)}) end
for i,x in ipairs({2,4,6}) do place(16+i,"short",x,3,false,{"fmj",tostring(i+16)}) end
mb.validate_loadout()
assert(mb.get_total_carried(true).small==19 and not mb.room_in_pouch(1))
for id=1,19 do
    assert(m.find_magazine(gun,tostring(id))==objects[id])
end
mb.toggle_carried_mag(19)
assert(m.find_magazine(gun,"19")==objects[19] and mb.is_carried_mag(19))
print("PASS real Priler capacity and selection of all 19 one-cell small mags, missing flag recovery")

-- A carried flag can outlive the authoritative Priler record while a
-- weapon is rebinding. It cannot confer access on a different magazine.
reset()
place(1,"mag",1,1,false,{})
local saved=mb.mags_storage[1]
assert(m.find_magazine(gun,"fmj")==objects[1])
mb.mags_storage[1]=nil
assert(not access.ready_mag(objects[1]) and not m.find_magazine(gun,"fmj"),"stale carried flag")
for _,bad in ipairs({{section="mag",loaded={},is_weapon=true},{section="long",loaded={}},
    {section="mag",loaded={[2]="fmj"}},{section="mag",loaded={false}}}) do
    mb.mags_storage[1]=bad
    assert(not access.ready_mag(objects[1]) and not m.find_magazine(gun,"fmj"),"invalid binder record")
end
mb.mags_storage[1]=saved
mb.carried_mags[1]={section="long",loaded={"ap"}}
assert(not m.find_magazine(gun,"ap") and mb.carried_mags[1].section=="long")
mb.carried_mags[1]={section="mag",loaded={"ap","fmj"}}
mb.mags_storage[1]={section="mag",loaded={"fmj","ap"}}
assert(not m.find_magazine(gun,"ap") and mb.get_data(1).loaded[1]=="fmj")
mb.mags_storage[1]=saved
mb.carried_mags[1]=saved
assert(m.find_magazine(gun,"fmj")==objects[1] and #mb.get_data(1).loaded==0)
print("PASS stale carried flags, missing binder data, malformed loads and recovery of a real empty magazine")

reset()
place(1,"mag",6,1)
begin()
assert(timers.timer_eject_50())
before_load=function() returned(1,1) end
finish()
returned(1,1)
assert(not objects[1] and table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")

-- Priler would normally try to carry this loaded mag after the swap.
local config=m.get_config
m.get_config=function(k) if k=="mag_unequip_trs" then return 0 end return config(k) end
reset()
fill({[6]=true,[14]=true})
place(1,"mag",6,1)
begin()
assert(timers.timer_eject_50() and m.retain_magazine(88)==false)
before_load=function()
    assert(#drops==1 and drops[1]==objects[88] and not places[88] and not mb.is_carried_mag(88))
end
finish()
tick()
assert(not objects[1] and #drops==1 and not mb.is_carried_mag(88) and not places[88])
assert(table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
m.get_config=config
print("PASS default MCM stows or drops before Priler takes the replacement, including three-hands retention")

-- The client object is late. After removal the rotated incoming footprint
-- would open a vertical fit at x=3 using one cell that was occupied.
reset()
fill({[2]=true,[3]=true,[11]=true})
place(1,"mag",2,1,true)
begin()
local late=objects[88]
objects[88]=nil
finish()
assert(ejection.pending() and not objects[1] and #drops==0)
local saved={}
send("save_state",saved)
local r=saved.inventory_tetris_ejection
assert(r.consumed and r.reserved[1][2] and r.reserved[1][3] and not r.reserved[2][3])
mode(false)
send("load_state",copy(saved))
objects[88]=late
tick()
assert(not ejection.pending() and #drops==1 and drops[1]==late)
timers.timer_eject_50()
tick()
assert(#drops==1 and not places[88] and not mb.is_carried_mag(88) and mb.get_data(88).loaded[2]=="ap")
print("PASS delayed rotated replacement keeps all occupied cells reserved across save, load and option change")

mode(true)
reset("mag",{},"it_pouch_small")
fill({})
place(1,"mag",9,1)
begin()
before_load=function() assert(#drops==1 and not places[88] and #mb.get_data(88).loaded==0) end
finish()
assert(not objects[1] and not mb.is_carried_mag(88) and #drops==1)
reset("mag",nil,"it_pouch_small")
fill({[6]=true,[14]=true})
place(1,"mag",6,1)
begin()
before_load=function() returned(9,1) end
finish()
returned(9,1)
print("PASS mounted pouch can receive a mag only if it was free before the swap")

-- Occupy the entire base so a misplaced lane or a filter bypass changes
-- the outcome. Skip the holes and never fill the attachment lanes.
local function block_base(rig,except_x,except_y)
    local g=profiles.rig("it_rig_"..rig)
    for y,row in ipairs(g.map) do
        for x=1,g.cols do
            if row[x] and (x~=except_x or y~=except_y) then place(100+y*g.cols+x,"aid",x,y) end
        end
    end
end
for _,case in ipairs({
    {"assault_mk2","left","medium","mag",11},
    {"assault_mk2","right","medium","mag",13},
    {"gunner","left","advanced","long",9},
}) do
    local rig,side,pouch,kind,x=unpack(case)
    reset(kind,nil,"it_pouch_"..pouch,"it_rig_"..rig,side)
    block_base(rig)
    place(1,kind,x,1)
    mb.validate_loadout()
    assert(access.ready_mag(objects[1]) and m.find_magazine(gun,"fmj")==objects[1])
    begin()
    before_load=function() returned(x+1,1) end
    finish()
    returned(x+1,1)
    assert(table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
end
for _,pouch in ipairs({"medical","utility"}) do
    reset("mag",nil,"it_pouch_"..pouch,"it_rig_field_mk2")
    block_base("field_mk2",6,3)
    place(1,"short",6,3)
    assert(m.find_magazine(gun,"fmj")==objects[1])
    begin()
    finish()
    assert(#drops==1 and not places[88] and not mb.is_carried_mag(88))
    assert(table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
end
print("PASS Priler returns on both Assault Mk II sides, Gunner tall pouch and filtered Field Mk II drops")

-- Select a real replacement through Priler and check its cells are still
-- occupied at ejection. The hunter needs rotation, the sling needs a drum
-- return in its second staggered compartment. Field mixes a long and drum.
for _,sample in ipairs({
    {"cutaway","mag",1,1}, {"marsh","long",1,1}, {"issue","mag",3,1},
    {"hunter","mag",3,1,true}, {"drum","drum",3,2}, {"patrol","mag",5,1},
    {"type56","long",3,1}, {"scout","long",6,1},
    {"field_mk2","long",5,1,true,"drum"}, {"gunner","long",6,1},
    {"smersh","drum",6,1}, {"assault_mk2","mag",10,1},
}) do
    local name,kind,x,y,turn,ejected=unpack(sample)
    local sec="it_rig_"..name
    reset(ejected or kind,nil,nil,sec)
    place(1,kind,x,y,turn)
    mb.validate_loadout()
    assert(access.ready_mag(objects[1]) and m.find_magazine(gun,"fmj")==objects[1],name)
    begin()
    before_load=function()
        local p=assert(places[88],name)
        assert(p.sec==(ejected or kind) and access.ready_mag(objects[88]))
        assert(E.inventory_tetris_layout.inside(profiles.rig(sec),p,p.x,p.y,p.rotated))
        assert(not (x==p.x and y==p.y))
        if name=="hunter" then returned(1,1,true) end
        if name=="drum" then returned(1,1) end
        if name=="smersh" then returned(2,1) end
    end
    finish()
    assert(not objects[1] and #drops==0 and table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
end
print("PASS Priler selected, ejected and returned mixed rounds before loading on all twelve rigs")

-- A spare drum fills the Patrol's only square. The eight remaining cells
-- must never be treated as a second drum bay, even across a divider.
reset("drum",nil,nil,"it_rig_patrol")
place(1,"drum",3,1)
mb.validate_loadout()
assert(access.ready_mag(objects[1]) and m.find_magazine(gun,"fmj")==objects[1])
begin()
before_load=function() assert(#drops==1 and not places[88] and not mb.is_carried_mag(88)) end
finish()
assert(not objects[1] and #drops==1 and table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
print("PASS Patrol drum ejection preserves the mixed load and respects the single drum bay")

-- A cell that was vacant initially can become occupied before delivery.
reset()
place(1,"mag",1,1)
begin()
place(2,"aid",2,1)
finish()
returned(3,1)
assert(places[2].x==2 and places[2].y==1)
print("PASS a new occupant also blocks a return to a formerly free cell")

mode(false)
reset()
place(1,"mag",6,1)
begin()
assert(timers.timer_eject_50())
tick()
assert(ejection.pending() and not places[88] and #drops==0)
finish()
returned(6,1)
assert(table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
assert(m.find_magazine(gun,"fmj")==objects[88] and not objects[1])
reset("mag",{})
fill({[6]=true,[14]=true})
place(1,"mag",6,1)
delayed=true
begin()
finish()
assert(ejection.pending() and removed==1 and #drops==0)
remove(1)
tick()
returned(6,1)
timers.timer_eject_50()
tick()
assert(#drops==0 and mb.is_carried_mag(88) and m.find_magazine(gun,"fmj")==objects[88])
assert(#mb.get_mag_loaded(88).loaded==0)
print("PASS full rig, vacated cells, mixed rounds, empty mag, delayed removal and late timer")

mode(true)
reset()
fill({[1]=true,[2]=true,[3]=true})
place(1,"short",1,1)
begin()
timers.timer_eject_50()
finish()
returned(2,1,true)
reset("long",nil,"it_pouch_advanced")
fill({[1]=true})
place(1,"short",1,1)
begin()
finish()
returned(9,1)
reset("long",nil,"it_pouch_advanced")
fill({[1]=true})
place(1,"short",1,1)
begin()
timers.timer_eject_50()
local mount=objects[91]
objects[91]=nil
finish()
assert(ejection.pending() and #drops==0)
objects[91]=mount
tick()
returned(9,1)
reset("drum",nil,"it_pouch_medical")
fill({[1]=true})
place(1,"short",1,1)
begin()
timers.timer_eject_50()
finish()
assert(#drops==1 and not mb.is_carried_mag(88) and not places[88])
assert(table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
tick()
assert(#drops==1)
print("PASS rotate to spare cells, advanced tall fit, medical filter, one exact loaded ground drop")

reset()
fill({[1]=true,[9]=true})
place(1,"mag",1,1)
begin()
timers.timer_eject_50()
finish(true)
assert(#drops==1 and objects[1] and places[1].rig and mb.is_carried_mag(1))
reset()
place(1,"mag",6,1)
begin()
local data={}
send("save_state",data)
assert(data.inventory_tetris_ejection.data.loaded[2]=="ap")
send("load_state",copy(data))
m.action_state=0
tick()
returned(1,1)
assert(objects[1] and places[1].x==6 and mb.get_data(88).loaded[2]=="ap")
timers.timer_eject_50()
assert(#drops==0)
reset()
place(1,"mag",1,1)
begin()
remove(88)
object(88,"mag")
timers.timer_eject_50()
finish()
assert(#drops==0 and not places[88] and not mb.get_data(88))
print("PASS interruption keeps incoming mag, save before binder timer, unregister and same-ID replacement")

reset()
place(1,"mag",2,1,true)
m.eject_magazine(gun)
m.load_weapon(gun,objects[1])
timers.timer_eject_50()
tick()
returned(1,1)
reset("mag",{})
m.eject_magazine(gun)
assert(not ejection.pending())
timers.timer_eject_50()
assert(#drops==1 and not mb.is_carried_mag(88))
print("PASS inactive weapon swap, standalone manual ejection delegated to Priler")

for _,strict in ipairs({true,false}) do
    mode(strict)
    reset("mag",{})
    fill({[6]=true,[14]=true})
    place(1,"mag",6,1)
    m.eject_magazine(gun)
    assert(not ejection.pending())
    m.action_state=1
    E.mags_patches.create_time_event("mag_redux","delay_weapon50",.1,m.delay_load_weapon,50,objects[1],{})
    assert(ejection.pending() and timers.timer_eject_50())
    tick()
    assert(#drops==0 and not places[88])
    gun.state=0
    assert(timers.delay_weapon50())
    tick()
    if strict then assert(#drops==1 and not places[88]) else returned(6,1) end
end
mode(true)
print("PASS ammo-type wheel pre-ejection respects both MCM modes")

reset()
place(1,"mag",6,1)
begin()
timers.timer_eject_50()
local toggle=mb.toggle_carried_mag
mb.toggle_carried_mag=noop
finish()
assert(ejection.pending() and #drops==0 and mb.get_data(88).loaded[2]=="ap")
local after={}
send("save_state",after)
assert(after.inventory_tetris_ejection.consumed and after.inventory_tetris_ejection.data==nil)
send("load_state",copy(after))
mb.toggle_carried_mag=toggle
tick()
returned(1,1)
send("save_state",after)
assert(not after.inventory_tetris_ejection)
reset()
fill({[6]=true,[14]=true})
place(1,"mag",6,1)
begin()
timers.timer_eject_50()
local hidden=objects[101]
objects[101]=nil
finish(true)
assert(ejection.pending() and #drops==0)
objects[101]=hidden
tick()
assert(not ejection.pending() and #drops==1)
reset()
place(1,"mag",1,1)
begin()
timers.timer_eject_50()
local obj=objects[88]
objects[88]=nil
finish()
assert(ejection.pending() and #drops==0)
objects[88]=obj
tick()
returned(2,1)
print("PASS binder refusal, post-swap save, transiently missing grid member and late ejection delivery")

local cfg=profiles.return_config()
do
    reset()
    fill({[6]=true,[14]=true})
    place(1,"mag",6,1)
    begin()
    local mag=objects[88]
    local touched=false
    local function forbidden() touched=true end
    mag.get_physics_shell,mag.force_set_position=forbidden,forbidden
    actor.drop_item_and_teleport,E.ray_pick=forbidden,forbidden
    finish()
    tick()
    clock=clock+1000
    tick()
    assert(#drops==1 and drops[1]==mag and not touched and not ejection.pending())
    assert(not mb.is_carried_mag(88) and not places[88])
    assert(table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
    actor.drop_item_and_teleport,E.ray_pick=nil,nil
    print("PASS one native full-rig magazine drop with original rounds and no physics or placement calls")
end
mode(false)
reset()
cfg.prefer_vacated_cells=false
place(1,"mag",6,1)
begin()
finish()
returned(1,1)
cfg.prefer_vacated_cells=true
mode(true)
reset()
cfg.allow_rotation=false
fill({[1]=true,[2]=true,[3]=true})
place(1,"short",1,1)
begin()
finish()
assert(#drops==1)
cfg.allow_rotation=true
reset("drum")
cfg.drop_if_full=false
fill({[1]=true})
place(1,"short",1,1)
begin()
finish()
assert(not ejection.pending() and #drops==0 and not places[88] and not mb.is_carried_mag(88))
cfg.drop_if_full=true
reset("mag",{})
access.options({enabled=true,reloads=false})
place(1,"mag",6,1)
m.action_state=1
assert(not m.delay_load_weapon(50,objects[1],{}))
assert(not ejection.pending())
timers.timer_eject_50()
assert(#drops==1)
print("PASS return position, rotation and drop settings, disabled field restriction delegates to Priler")

-- Enter through the real reload key and let Priler run selection, animation
-- timers and prep_weapon. A magazine with no rounds is still a magazine.
E.key_bindings={kWPN_RELOAD=12}
E.SendScriptCallback=noop
E.utils_item.get_ammo=function() return {"fmj","ap"} end
function actor:active_slot() return 2 end
mb.is_supported_weapon=yes
m.is_jammed_weapon=no
m.get_ammo_map=function() return {fmj=1,ap=2} end
native(m,magSource,"prep_weapon")
m.is_compatible=function(_,item)
    return (type(item)=="string" and item or item:section())=="mag"
end
-- #29. Run the reload key, native timers and real count/refund logic. Only
-- the engine's choice of loose packets and its server creation are simulated.
do
    local create,param=E.alife_create_item,E.SYS_GetParam
    local spawned,servers,refunds,locks
    local function packet(id,n,sec)
        local o=object(id,sec or "fmj")
        o.n=n
        function o:ammo_get_count() return self.n end
        servers[id]={id=id,parent_id=0,section_name=o.section}
        return o
    end
    E.SYS_GetParam=function(t,sec,k,...)
        if (sec=="fmj" or sec=="ap") and k=="class" then return "AMMO_S" end
        return param(t,sec,k,...)
    end
    E.inventory_tetris_storage.pinned=function(id) return locks[id]==true end
    E.inventory_tetris_storage.toggle_lock=function(it) locks[it.ids[1]]=true end
    E.inventory_tetris_transfer.collecting=no
    E.inventory_tetris_rigs={container=no}
    E.inventory_tetris_loot={requested=no}
    E.inventory_tetris_wrist.slot=no
    addon("cases")
    E.inventory_tetris_release={pending=no}
    E.alife_object=function(id)
        if servers[id] then return servers[id] end
        if objects[id] then return {id=id,parent_id=0,section_name=objects[id].section} end
    end
    E.alife_create_item=function(sec,owner,t)
        if not t then return create(sec,owner) end
        assert(owner==actor and t.ammo>0)
        refunds=refunds+t.ammo
        local list={}
        local n=t.ammo
        repeat
            spawned=spawned+1
            packet(spawned,math.min(15,n),sec)
            list[#list+1]=servers[spawned]
            n=n-15
        until n<=0
        return list
    end
    local function start_swap(mixed,setup)
        servers,spawned,refunds,locks={},100,0,{}
        reset()
        gun.switch_state=function(self,state) self.state=state end
        gun.get_ammo_type=function() return 0 end
        gun.set_ammo_type,gun.set_ammo_elapsed=noop,noop
        gun.state=0
        place(1,"mag",6,1,false,{"fmj","fmj"})
        local function loose(id,n,x,rig,sec)
            local o=packet(id,n,sec)
            places[id]={sec=o:section(),x=x,y=1,w=1,h=1,rig=rig,manual=true}
        end
        loose(41,15,4,true)
        if mixed then loose(42,15,3,false) end
        loose(43,7,5,true,"ap")
        if setup then setup(loose) end
        m.on_key_press(19,12,false,{ret_value=true})
        assert(timers.delay_weapon50 and not timers.delay_weapon50() and timers.timer_eject_50())
    end
    local function spend(id,n)
        objects[id].n=objects[id].n-n
        if objects[id].n==0 then servers[id]=nil;remove(id) end
    end
    local function complete(before_refund)
        gun.state=0
        assert(timers.delay_weapon50())
        tick()
        if before_refund then before_refund() end
        assert(timers.refund and timers.refund())
        assert(not rawget(m,"alife_create_item"),"Priler creator hook leaked")
    end
    for _,c in ipairs({{15,0,false},{5,0,true},{0,8,true},{7,6,true},{15,15,true},{0,0,true}}) do
        start_swap(c[3])
        spend(41,c[1])
        if c[3] then spend(42,c[2]) end
        complete()
        assert(refunds==c[1]+c[2] and places[88].rig and places[43].x==5)
        local rig,pack=0,0
        local groups={rig={},pack={}}
        for id,o in pairs(objects) do
            if o:section()=="fmj" then
                local p=places[id]
                assert(p and p.manual and p.x==(p.rig and 4 or 3),"#29 lost loose ammo placement")
                local ids=p.rig and groups.rig or groups.pack
                if ids[1] then assert(access.stackable(id,ids[1],"fmj")) end
                ids[#ids+1]=id
                if p.rig then rig=rig+o.n else pack=pack+o.n end
            end
        end
        assert(rig==15 and pack==(c[3] and 15 or 0),"#29 reserve rounds changed grids")
        if c[3] then assert(not access.stackable(groups.rig[1],groups.pack[1],"fmj")) end
        local entries={}
        for _,ids in pairs(groups) do
            if ids[1] then entries[#entries+1]={index=ids[1],ids=ids,sec="fmj",w=1,h=1} end
        end
        local layout=E.inventory_tetris_layout
        local board=layout.plan(entries,18,6,layout.snapshot(places),3,false,0,(select(4,gear.current())))
        assert(board.rig.cells[1][4].index==groups.rig[1])
        if c[3] then assert(board.cells[1][3].index==groups.pack[1]) end
    end
    print("PASS #29 Priler reload, whole and partial returns, same ammo in rig and backpack, mixed shortfall")
    start_swap(true,function(loose)
        loose(44,5,4,true)
        locks[41],locks[44]=true,true
    end)
    spend(41,15);spend(44,5);spend(43,3)
    complete()
    assert(refunds==23 and objects[42].n==15 and objects[43].n==4)
    for id=101,103 do
        if objects[id]:section()=="fmj" then assert(places[id].x==4 and locks[id])
        else assert(places[id].x==5 and not locks[id]) end
    end
    -- GAMMA returns server receipts before the clients need to be online.
    -- Keep two separate rig cells and the 30-round reserve distinct.
    start_swap(true,function(loose)
        loose(44,15,3,false)
        loose(45,5,7,true)
    end)
    spend(41,15);spend(42,4);spend(45,5)
    local spawn,late=E.alife_create_item,{}
    complete(function()
        E.alife_create_item=function(...)
            local list=spawn(...)
            for _,se in ipairs(list) do late[se.id],objects[se.id]=objects[se.id],nil end
            return list
        end
    end)
    E.alife_create_item=spawn
    local totals={[3]=objects[42].n+objects[44].n,[4]=0,[7]=0}
    assert(refunds==24 and spawned==103)
    for id,o in pairs(late) do
        objects[id]=o
        local p=places[id]
        totals[p.x]=totals[p.x]+o.n
        assert(access.in_rig(o)==(p.x~=3))
    end
    assert(totals[3]==30 and totals[4]==15 and totals[7]==5)
    -- A native unload may replace some or all of a packet before Priler counts.
    for _,n in ipairs({10,15}) do
        start_swap(true)
        spend(41,15)
        complete(function() send("game_object_on_net_spawn",packet(96,n)) end)
        assert(refunds==15-n and places[96].rig and places[96].x==4 and objects[42].n==15)
        if n<15 then assert(places[101].rig and places[101].x==4) end
    end
    -- Unknown pickups, reassignment, occupied cells and ID reuse cannot
    -- give a new packet a field location. Leave Priler's total alone.
    for _,why in ipairs({"pickup","occupied","recycled","moved","load","interrupt","changed rig","owner"}) do
        start_swap(true)
        spend(41,15)
        complete(function()
            if why=="pickup" then packet(98,3)
            elseif why=="occupied" then place(98,"aid",4,1)
            elseif why=="recycled" then packet(41,3)
            elseif why=="moved" then places[42].x=7
            elseif why=="load" then send("load_state",{})
            elseif why=="interrupt" then m.do_interrupt()
            elseif why=="changed rig" then gear.load(nil)
            elseif why=="owner" then servers[42].parent_id=500 end
        end)
        assert(refunds==((why=="pickup" or why=="recycled") and 12 or 15),why)
        assert(not places[101] and not (places[98] and places[98].sec=="fmj"),why)
    end
    start_swap(true)
    spend(41,7)
    local native_create=E.alife_create_item
    local ok,err=pcall(complete,function()
        E.alife_create_item=function() error("simulated creation failure") end
    end)
    assert(not ok and tostring(err):find("simulated creation failure") and not rawget(m,"alife_create_item"))
    E.alife_create_item=native_create
    print("PASS #29 native returns, multiple boxes and types, locks, stale sources, unrelated pickups and error cleanup")
    E.alife_create_item,E.SYS_GetParam,E.alife_object=create,param,nil
end
local function load_empty()
    gun.switch_state=function(self,state) self.state=state end
    local flags={ret_value=true}
    m.on_key_press(19,12,false,flags)
    assert(not flags.ret_value and gun.state==7 and timers.delay_weapon50)
    assert(not timers.delay_weapon50() and timers.timer_eject_50())
    gun.state=0
    assert(timers.delay_weapon50())
    tick()
    local data=mb.get_mag_loaded(50)
    assert(data and data.section=="mag" and data.is_weapon and #data.loaded==0)
end
for _,by_fill in ipairs({false,true}) do
    m.get_config=function(k)
        if k=="active_ammo_by_mag" then return by_fill end
        if k=="mag_fill_mode" then return 0 end
        return config(k)
    end
    reset("mag",nil,"it_pouch_small")
    gun.get_ammo_type=function() return 0 end
    gun.state=0
    place(1,"mag",9,1,false,{})
    place(2,"short",2,1,false,{"fmj"})
    assert(m.find_magazine(gun)==objects[1] and not next(m.count_magazines(gun)))
    place(3,"mag",6,1,false,{"ap"})
    assert(m.find_magazine(gun)==objects[3] and m.count_magazines(gun).ap==1)
    remove(3)
    load_empty()
    assert(not objects[1] and not mb.get_data(1) and objects[2] and places[2].rig)
    returned(1,1)
    assert(table.concat(mb.get_mag_loaded(88).loaded,",")=="fmj,ap,fmj")
end
print("PASS Priler reload key inserts an empty mounted mag, prefers loaded compatible mags and preserves outgoing rounds")

E.actor_menu={set_msg=function(_,text) error("Unexpected gameplay message: "..text) end}
for _,debugging in ipairs({false,true}) do
    local log={}
    E.printf=function(fmt,...) log[#log+1]=fmt:format(...) end
    reset()
    logging=debugging
    send("on_option_change")
    gun.get_ammo_type=function() return 0 end
    gun.state=0
    m.on_key_press(19,12,false,{})
    assert(not timers.delay_weapon50 and not ejection.pending())
    fill({[6]=true,[14]=true})
    place(1,"mag",6,1,false,{})
    load_empty()
    assert(#drops==1 and not places[88])
    assert(#log==(debugging and 2 or 0))
    if debugging then
        assert(log[1]:find("No compatible magazine",1,true))
        assert(log[2]:find("Rig full. Ejected magazine dropped.",1,true))
    end
end
print("PASS blocked reload and full rig stay silent, only MCM debugging logs gameplay details")

-- Real timed and fast Priler loading. Keep spent packs visible until
-- well after the last round, as with delayed ALife removals.
do
    E.inventory_tetris_containers={kind=no}
    E.inventory_tetris_retrieval,E.inventory_tetris_release={pending=no},{pending=no}
    local original=E.SYS_GetParam
    E.SYS_GetParam=function(t,sec,k,...)
        if k=="max_mag_size" then return 30 end
        if sec=="fmj" and k=="class" then return "AMMO_S" end
        return original(t,sec,k,...)
    end
    local spent,mode
    m.get_config=function(k) if k=="load_behavior" then return mode end end
    m.alife_object=function(id) return {id=id} end
    m.alife_release=function(se)
        assert(not spent[se.id] and se.id~=10,"released an already spent pack or reserve")
        spent[se.id]=true
    end
    local function prepare(behavior)
        reset()
        spent,mode={},behavior
        object(92,"it_case_hip")
        gear.wear_hip({id=92,sec="it_case_hip",key=111})
        local mag=place(1,"mag",1,1,false,{"ap"})
        for i=10,13 do
            local o=object(i,"fmj")
            o.n=i==10 and 17 or i==11 and 2 or 1
            function o:ammo_get_count()return self.n end
            function o:ammo_set_count(v)assert(v>=0);self.n=v end
            places[i]={sec="fmj",x=i==13 and 2 or 1,y=1,w=2,h=1,
                hip=(i==11 or i==12) and 111 or nil,rig=i==13}
        end
        assert(m.begin_mag_load(mag,objects[10]))
        return mag
    end
    for _,behavior in ipairs({1,2}) do
        prepare(behavior)
        assert(table.concat(mb.get_data(1).loaded,",")=="ap,fmj,fmj")
        assert(spent[11] and not spent[12] and not spent[13] and objects[10].n==17)
    end
    local mag=prepare(0)
    for i=1,4 do assert(not m.load_magazine(mag,30,0)) end
    assert(m.load_magazine(mag,30,0) and not m.is_loading_mag())
    assert(table.concat(mb.get_data(1).loaded,",")=="ap,fmj,fmj,fmj,fmj")
    assert(spent[11] and spent[12] and spent[13] and objects[10].n==17)
    for _,reason in ipairs({"empty","unregistered","moved","stale_hip","suspend"}) do
        mag=prepare(0)
        assert(not m.load_magazine(mag,30,0) and objects[11].n==1)
        if reason=="empty" then objects[11].n=0
        elseif reason=="unregistered" then send("server_entity_on_unregister",{id=11})
        elseif reason=="moved" then objects[11].parent=noop
        elseif reason=="stale_hip" then gear.wear_hip({id=92,sec="it_case_hip",key=112})
        else access.suspend() end
        assert(m.load_magazine(mag,30,0) and not m.is_loading_mag(),reason)
        assert(not next(spent) and objects[10].n==17 and #mb.get_data(1).loaded==2)
    end
    print("PASS real Priler fast and timed loads, delayed removal of hip stacks, zero-round and stale source interruption, reserve untouched")
end
end
