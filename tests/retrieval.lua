-- Continue the real wheel tests with FDDA Redone and LAM2. Only engine
-- services, motion lengths, settings and the public stash allocation are fakes.
return function(t)
    local E,load,mod,fd=t.E,t.load,t.mod,t.fd
    local actor,slots,add,stash=t.actor,t.slots,t.add,t.stash
    local pack,rig,drink,badge=t.objects[1],t.objects[3],t.drink,t.badge
    local button,tab,saved=t.button,t.tab,t.saved
    local positions,opt=t.positions,t.opt
    local gear,a=E.inventory_tetris_equipment,E.inventory_tetris_access
    local function yes() return true end
    local function no() return false end
    local function noop() end
    local dir="447- FDDA Redone - lizzardman"
    E.ui_pda_npc_tab={use_view=noop}
    E.UnregisterScriptCallback=noop
    local fov,ladder=nil,true
    E.lam_fov_manager={set_fov=function(v)fov=v end,restore_fov=function()fov=nil end}
    E.character_community=function()return "actor_stalker" end
    E.alife_create_item=noop
    E.level.add_cam_effector=noop
    E.level.remove_cam_effector=noop
    local log,clock,stamp,speed={},0,{},{}
    E.game=E.game or {}
    E.game.play_hud_motion=function(h,sec,anm,blend,rate)
        local stage=anm=="anm_ea_idle" and "hold" or sec:find("close") and "close"
            or sec:find("open") and "open" or "drink"
        log[#log+1]=stage
        stamp[stage]=clock
        speed[stage]=rate
    end
    E.game.get_motion_length=function(sec,anm,speed)return 500/speed end
    E.game.set_actor_allow_ladder=function(v)ladder=v end
    E.game.stop_hud_motion=noop
    local function exists(_,sec)return not sec:find("custom_faction") end
    E.ini_sys={section_exist=exists,line_exist=yes,r_string_ex=noop,r_float_ex=function(_,sec,key)
        if sec=="itm_backpack" and key=="bonus_open_speed" then return 1.4 end
    end}
    E.clamp=function(x,lo,hi)return math.min(hi,math.max(x,lo)) end
    E.actor_status={get_overweight=function()return false,75,100 end}
    local original_ini=E.ini_file
    E.ini_file=function(k)
        if k:match("^inventory_tetris") then return original_ini(k) end
        return {section_exist=exists,line_exist=no,r_string_ex=function(_,sec,key)
            if key=="anm" then return "item_ea_"..sec end
        end,r_float_ex=function(_,sec,key) if key=="tm" then return 300 end end}
    end
    local settings={["consumables/enable"]=true,["backpack/enable"]=true,
        ["backpack/max_speed"]=1.5,["backpack/min_weight_multiplier"]=50,["backpack/type"]=0}
    E.liz_fdda_redone_mcm.get_config=function(k)return settings[k] or false end
    local wpn,det=2,true
    actor.active_slot=function()return wpn end
    actor.activate_slot=function(_,v)wpn=v end
    actor.active_detector=function()return det end
    actor.hide_detector=function()det=false end
    actor.show_detector=function()det=true end
    local lam=load("lam2",dir)
    local input=load("liz_fdda_input_manager",dir)
    local bp=load("liz_fdda_redone_backpack",dir)
    fd.initialize()
    bp.initialize()
    bp.actor_on_first_update()
    -- Exercise the real Inventory Tetris release entry and its pending window.
    -- Cargo, world allocation and the subsequent exchange are simulated.
    E.inventory_tetris_containers.opened=no
    E.inventory_tetris_distribution={pending=no}
    E.inventory_tetris_pickups={received=no}
    E.inventory_tetris_transfer.register=noop
    E.inventory_tetris_packs={contents=function()return {[1]=positions[1]} end}
    E.inventory_tetris_storage.releasing=no
    E.inventory_tetris_storage.record=noop
    local allocation
    E.inventory_tetris_storage.stationary=function() allocation={id=800};return allocation end
    actor.position,actor.level_vertex_id,actor.game_vertex_id=noop,noop,noop
    E.alife_create=function()return {id=800} end
    E.time_global=function()return clock end
    local qr=load("inventory_tetris_release")
    local callbacks={}
    E.RegisterScriptCallback=function(name,f) callbacks[name]=f end
    local request=E.inventory_tetris_retrieval
    request.start()
    local reset
    E.RegisterScriptCallback=function(name,f) if name=="load_state" then reset=f end end
    qr.start(noop)
    E.RegisterScriptCallback=noop
    E.item_backpack={actor_on_item_use=function()error("unexpected vanilla release")end}
    load("zzzz_inventory_tetris_release")
    local function quick_release()
        E.item_backpack.actor_on_item_use({section=function()return "itm_actor_backpack" end})
    end
    local cfg=E.inventory_tetris_profiles.access_config().retrieval
    assert(cfg.enabled and cfg.timing=="dynamic" and cfg.cancel_on_sprint and cfg.cancel_on_fire and cfg.unavailable=="immediate")
    -- Isolate a bottle, equipped items and one stale owner. Extra physical
    -- packs sharing a location count once, including after a layout reload.
    local rows={[1]=positions[1],[2]=positions[2],[7]=positions[7],[19]=positions[19]}
    rows[106]=positions[106]
    for i=20,23 do rows[i]=positions[i] end
    rows[102]={sec="itm_backpack",x=5,y=2,w=1,h=1}
    a.bind(rows,18,3)
    assert(a.search_ms(1,"water",cfg)==1728 and a.search_ms(5,"bread",cfg)==1572)
    rows[1].y=2
    assert(a.search_ms(1,"water",cfg)==2128)
    rows[1].y=3
    assert(a.search_ms(1,"water",cfg)==2528)
    rows[1].y,rows[1].rotated=4,true
    assert(a.search_ms(1,"water",cfg)==2528)
    rows[1].y,rows[1].rotated=1,false
    local pack_profile=select(5,gear.current())
    assert(pack_profile.capacity==72)
    slots[13]=add(109,"it_pack_runner")
    rows[1].x,t.objects[102].owner=4,stash
    assert(select(5,gear.current()).capacity==60 and a.search_ms(1,"water",cfg)==1733)
    rows[1].x,slots[13],t.objects[102].owner=1,t.objects[102],actor
    for i=1,15 do
        add(200+i,"ammo")
        rows[200+i]={sec="ammo",x=i,y=3,w=1,h=1}
    end
    add(300,"ammo")
    rows[300]={sec="ammo",x=1,y=3,w=1,h=1}
    assert(a.search_ms(1,"water",cfg)==2386)
    a.bind(E.inventory_tetris_layout.snapshot(rows),18,3)
    assert(a.search_ms(1,"water",cfg)==2386)
    cfg.full_pack_ms,cfg.other_stack_ms=0,0
    assert(a.search_ms(1,"water",cfg)==1700)
    cfg.full_pack_ms,cfg.other_stack_ms=1000,30
    cfg.timing="fixed"
    assert(a.search_ms(1,"water",cfg)==1500)
    cfg.timing="dynamic"
    cfg.max_search_ms=590
    assert(a.search_ms(1,"water",cfg)==590)
    cfg.max_search_ms=4500
    local function tick() clock=clock+50;lam.actor_on_update(nil,50) end
    local function drain()
        for i=1,200 do if not lam.is_running() then break end tick() end
        assert(not lam.is_running() and not request.pending() and wpn==2 and det and not input.is_input_disabled)
        assert(not fov and ladder)
    end
    local function start(stage,entry)
        log,stamp={},{}
        local btn=button(entry or saved.water,4)
        btn:Click()
        btn:Click()
        assert(t.trace().closed==1 and not t.trace().before and request.pending())
        for i=1,120 do if log[#log]==stage then return end tick() end
        error("missing phase "..stage.." after "..table.concat(log,","))
    end
    local prefs=E.inventory_tetris_profiles.access_config()
    local function preview(mark,text)
        t.hover(button(saved.water,4),mark,text)
        assert(not request.pending() and not lam.is_running() and not t.trace().before and not t.trace().closed)
    end
    preview("PACK","Backpack")
    cfg.timing="fixed"
    preview("PACK","Backpack")
    cfg.timing="dynamic"
    prefs.indicators=false
    preview(nil,nil)
    prefs.indicators=true
    opt.wheel_indicators=false
    preview(nil,nil)
    opt.wheel_indicators=true
    assert(#log==0)
    for _,entry in ipairs({saved.water,tab(4).water}) do
        start("close",entry)
        assert(not t.trace().before and not t.trace().eaten)
        assert(stamp.close-stamp.hold>=2386 and stamp.close-stamp.hold<=2436)
        drain()
        assert(table.concat(log,",")=="open,hold,close,drink",table.concat(log,","))
        assert(speed.open==1.5 and speed.close==1.5)
        assert(t.trace().before==1 and t.trace().eaten==1 and t.trace().last==1)
    end
    cfg.other_stack_ms=400
    start("close")
    assert(stamp.close-stamp.hold>=4500 and stamp.close-stamp.hold<=4550)
    drain()
    assert(t.trace().eaten==1 and t.trace().last==1)
    cfg.other_stack_ms=30
    for mode,expected in ipairs({1.25,1.4}) do
        settings["backpack/type"]=mode
        bp.initialize()
        start("hold")
        assert(not ladder and input.is_input_disabled and not det and wpn==0)
        drain()
        assert(speed.open==expected and speed.close==expected and t.trace().eaten==1)
    end
    settings["backpack/type"]=0
    bp.initialize()
    -- Single-use item, no FDDA serving counter.
    t.objects[6].owner,t.objects[7].owner=stash,stash
    log={}
    button(tab(4).bread,1):Click()
    assert(request.pending() and not t.trace().before)
    drain()
    assert(t.trace().last==5 and t.trace().eaten==1)
    t.objects[6].owner,t.objects[7].owner=actor,actor
    E.character_community=function()return "actor_custom_faction" end
    start("hold")
    rig.owner=actor -- another copy became ready while searching
    drain()
    assert(t.trace().eaten==1 and t.trace().last==1 and table.concat(log,",")=="open,hold,close,drink")
    rig.owner=stash
    E.character_community=function()return "actor_stalker" end
    local function unused()
        drain()
        assert(not t.trace().before and not t.trace().eaten and not a.consuming(1,"water"))
    end
    -- Route physical presses through the same callback that the input script
    -- registers. Include real QAW quick-tab and quick_use_prio handlers.
    local q=E.haru_quick_action_wheel_mcm
    local quick=t.quick
    local keys=q.override_quick_keys
    q.override_quick_keys={}
    E.key_bindings={kQUICK_USE_1=191,kQUICK_USE_2=192,kWPN_NEXT=33}
    quick.slot_0,quick.slot_1,quick.slot_2,quick.slot_3="water","bread","aid","water"
    local function press(bind,expected,dis,veto)
        local flags={ret_value=not veto}
        E.inventory_tetris_wheel.quick_use(101,bind,dis,flags)
        assert(flags.ret_value==expected,"incorrect key ownership "..bind)
    end
    local function hot(stage)
        t.reset()
        log,stamp={},{}
        press(191,false)
        assert(request.pending() and not t.trace().closed)
        press(64,false)
        press(192,false)
        for i=1,120 do if log[#log]==stage then return end tick() end
        error("missing quick-slot motion "..stage)
    end
    hot("close")
    assert(not t.trace().before and stamp.close-stamp.hold==2400)
    drain()
    assert(table.concat(log,",")=="open,hold,close,drink" and t.trace().before==1
        and t.trace().last==1 and t.trace().eaten==1)
    -- Presses use today's slot mapping, including unnamed actions and
    -- the empty/unsupported cases. An earlier input veto stays final.
    t.reset()
    press(61,true)
    press(191,true,true)
    press(191,false,false,true)
    t.manual(true);press(191,true);t.manual(false)
    opt.quick_slots=false;press(191,true);opt.quick_slots=true
    prefs.quick_slots=false;press(191,true);prefs.quick_slots=true
    prefs.drink="native";press(191,true);prefs.drink="prefer_ready"
    for _,sec in ipairs({"","tool","mag","itm_actor_backpack"}) do
        quick.slot_0=sec
        press(191,true)
    end
    quick.slot_0="water"
    t.busy(true);press(191,false);t.busy(false)
    a.suspend();press(191,false);a.bind(rows,18,3)
    E.magazines.action_in_progress=yes;press(191,false);E.magazines.action_in_progress=no
    prefs.drink="ready_only";press(191,false);prefs.drink="prefer_ready"
    q.override_quick_keys[64]=4
    local original_open,opens=q.open_radial_menu,0
    q.open_radial_menu=function(tab) assert(tab==4);opens=opens+1 end
    for _,first in ipairs({true,false}) do
        local flags={ret_value=true}
        if first then q.on_before_key_press(101,64,false,flags) end
        E.inventory_tetris_wheel.quick_use(101,64,false,flags)
        if not first then q.on_before_key_press(101,64,false,flags) end
        assert(not flags.ret_value)
    end
    assert(opens==2)
    q.open_radial_menu,q.override_quick_keys[64]=original_open,nil
    unused()
    button(saved.water,4);press(191,false);unused()
    t.reset()
    press(192,false);drain()
    assert(t.trace().eaten==1 and t.trace().last==7)
    t.reset()
    rows[9]=positions[9]
    a.bind(rows,18,3)
    press(63,false);drain()
    assert(t.trace().eaten==1 and t.trace().last==9)
    local efth=E.zzz_efth_items
    if efth then
        local sys,find,checked=E.SYS_GetParam,efth.CItem.FindLimb,0
        E.SYS_GetParam=function(k,sec,name,...)
            if sec=="aid" and name=="efth_limb_specific" then return true end
            return sys(k,sec,name,...)
        end
        efth.ITEMS_CACHE.aid={}
        efth.CItem.FindLimb=function(self)
            if self.item:id()==9 then checked=checked+1 end
            return nil
        end
        t.reset()
        press(63,false);drain()
        assert(checked==1 and not t.trace().eaten and not t.trace().animation)
        E.SYS_GetParam,efth.CItem.FindLimb,efth.ITEMS_CACHE.aid=sys,find,nil
        print("PASS EFT Health limb veto on ready quick-slot medicine")
    end
    t.reset()
    t.objects[9].owner=stash
    press(63,false);unused()
    t.objects[9].owner=actor
    -- Even if the backpack bottle has just one serving, Utjan must
    -- not switch the animation away from the selected ready bottle.
    local orig,modified=fd.originalAOIBU,fd.modifiedAOIBU
    drink.owner,pack.uses=actor,1
    gear.wear_hip(badge)
    for _,how in ipairs({"hotkey","wheel","no-wheel"}) do
        t.reset()
        log={}
        if how=="wheel" then button(saved.water,3):Click()
        else
            if how=="no-wheel" then E.haru_quick_action_wheel_mcm=nil end
            press(64,false)
            E.haru_quick_action_wheel_mcm=q
        end
        drain()
        assert(table.concat(log,",")=="drink" and t.trace().check==106 and t.trace().last==106 and t.trace().eaten==1)
        assert(fd.originalAOIBU==orig and fd.modifiedAOIBU==modified)
    end
    t.reset()
    t.block(true);press(191,false);drain();t.block(false)
    assert(t.trace().before==1 and not t.trace().eaten)
    -- Third-party script failures cannot leave the FDDA guards installed.
    t.reset()
    local old_eat=E.CInventory__eat
    E.CInventory__eat=function() error("injected use error") end
    press(191,false)
    E.CInventory__eat=old_eat
    assert(fd.originalAOIBU==orig and fd.modifiedAOIBU==modified)
    unused()
    dofile("tests/servings.lua")(t,press,drain)
    -- A second press on a different ready drink while FDDA is using
    -- the first must not queue another action, even after reopening QAW.
    t.reset()
    press(191,false)
    assert(a.consuming(106,"water"))
    local before=t.trace()
    button(tab(4).bread,3):Click()
    assert(not t.trace().before and before.before==1)
    drain()
    assert(t.trace().eaten==1 and t.trace().last==106)
    E.magazines.action_in_progress=yes
    button(saved.water,6):Click()
    unused()
    E.magazines.action_in_progress=no
    t.onclose(function() E.magazines.action_in_progress=yes end)
    button(saved.water,6):Click()
    unused()
    t.onclose(nil)
    E.magazines.action_in_progress=no
    drink.owner,pack.uses=stash,4
    gear.wear_hip(nil)
    hot("hold");callbacks.load_state({});unused()
    hot("close");pack.owner=stash;unused();pack.owner=actor
    for _,phase in ipairs({"open","hold","close"}) do
        hot(phase)
        quick_release()
        assert(qr.pending() and allocation.pack==102 and allocation.cargo[1].sec=="water")
        press(191,false)
        unused()
        allocation=nil
        reset()
    end
    q.override_quick_keys=keys
    for k in pairs(quick) do quick[k]=nil end
    -- Fire cancels a search, never injects a shot. An earlier input
    -- veto, disabled key, crouch or a different binding leaves it alone.
    E.key_bindings.kWPN_FIRE=197
    for _,stage in ipairs({"open","hold","close"}) do
        start(stage)
        local flags={ret_value=true}
        callbacks.on_before_key_press(337,197,true,flags)
        callbacks.on_before_key_press(337,197,false,{ret_value=false})
        callbacks.on_before_key_press(337,30,false,flags)
        assert(request.pending())
        callbacks.on_before_key_press(12,197,false,flags)
        assert(flags.ret_value and not request.pending())
        unused()
        start(stage)
        lam.stop_all_actions()
        unused()
        for _,event in ipairs({"load_state","actor_on_net_destroy","on_before_level_changing","actor_on_before_death"}) do
            start(stage)
            callbacks[event]({})
            unused()
        end
    end
    cfg.cancel_on_fire=false
    start("hold")
    E.IsMoveState=function(k)return k=="mcCrouch" end
    callbacks.on_before_key_press(337,197,false,{ret_value=true})
    drain()
    assert(t.trace().eaten==1)
    E.IsMoveState=no
    cfg.cancel_on_fire=true
    print("PASS fire bindings, crouch, LAM2 queue stops and lifecycle cancellation at each motion")
    print("PASS "..mod.." badges, source labels, quick slots, override keys, QoL selection and release interruption")
    for _,stage in ipairs({"open","hold","close"}) do
        start(stage)
        input.on_before_key_press(19,34,nil,{ret_value=true})
        unused()
    end
    local original=slots[13]
    start("hold");slots[13]=add(108,"itm_backpack");unused();slots[13]=original
    start("close");original.server=stash:id();unused();original.server=nil
    start("hold");pack.owner=stash;unused();pack.owner=actor
    start("close");pack.server=stash:id();unused();pack.server=nil
    start("hold");pack.uses=3;unused();pack.uses=4
    start("close");opt.wheel_provisions=false;unused();opt.wheel_provisions=true
    start("hold");slots[13]=nil;unused();slots[13]=original
    start("hold");E.IsMoveState=function(k)return k=="mcClimb" end;unused();E.IsMoveState=no
    start("open");t.busy(true);unused();t.busy(false)
    start("hold");t.manual(true);unused();t.manual(false)
    start("hold");E.magazines.action_in_progress=yes;unused();E.magazines.action_in_progress=no
    start("close");E.IsMoveState=function(k)return k=="mcSprint" end;unused();E.IsMoveState=no
    cfg.cancel_on_sprint=false
    start("open");E.IsMoveState=function(k)return k=="mcSprint" end;drain();E.IsMoveState=no
    assert(t.trace().eaten==1)
    cfg.cancel_on_sprint=true
    for _,stage in ipairs({"open","hold","close"}) do
        start(stage)
        quick_release()
        assert(not request.pending() and qr.pending() and allocation.pack==102 and allocation.cargo[1].sec=="water")
        unused()
        button(saved.water,4):Click()
        unused()
        allocation=nil
        reset()
    end
    for _,event in ipairs({"load_state","actor_on_net_destroy","on_before_level_changing","on_option_change"}) do
        start("hold")
        callbacks[event]({})
        assert(not request.pending() and not input.is_input_disabled)
        unused()
    end
    start("hold");callbacks.GUI_on_show("UIInventory");unused()
    start("open");callbacks.actor_item_to_ruck(original);unused()
    start("hold");callbacks.actor_on_item_drop(pack);unused()
    start("close");callbacks.server_entity_on_unregister({id=original:id()});unused()
    start("hold");callbacks.server_entity_on_unregister({id=1})
    local recycled=add(1,"water",1,1,"backpack",4)
    unused()
    assert(recycled.uses==4)
    t.objects[1]=pack
    t.onclose(function()callbacks.server_entity_on_unregister({id=1})end)
    button(saved.water,4):Click()
    unused()
    t.onclose(nil)
    start("hold");clock=clock+30000;callbacks.actor_on_update();unused()
    -- A failed template must not advance into item use, even though
    -- LAM2 normally runs the next action after either success or failure.
    local close=bp.get_template_action_backpack_close
    bp.get_template_action_backpack_close=function(faction)
        local step=close(faction)
        step.execute=function()return lam.states.fail end
        return step
    end
    start("close");unused()
    bp.get_template_action_backpack_close=function(faction)
        local step=close(faction)
        step.execute=function()error("injected animation error") end
        return step
    end
    start("close");unused()
    bp.get_template_action_backpack_close=close
    -- Use real camera/FOV and sound branches of the installed templates.
    local float,str,sound=E.ini_sys.r_float_ex,E.ini_sys.r_string_ex,E.sound_object
    local stopped,unlocked=0,0
    E.ini_sys.r_float_ex=function(_,sec,key)
        if key=="hud_fov" then return .61 end
        return float(_,sec,key)
    end
    E.ini_sys.r_string_ex=function(_,sec,key) if key=="snd" or key=="cam" then return key end end
    E.sound_object=setmetatable({s2d=0},{__call=function()
        return {play=noop,stop=function() stopped=stopped+1 end}
    end})
    E.level.enable_input=function()unlocked=unlocked+1 end
    E.level.disable_input=noop
    bp.get_template_action_backpack_close=function(faction)
        local step=close(faction)
        step.snd,step.cam="snd","cam"
        step.disable_input=true
        step.exit=function()error("injected exit error")end
        return step
    end
    start("close");assert(fov==.61 and not ladder and input.is_input_disabled);unused()
    assert(stopped==1 and unlocked==1)
    bp.get_template_action_backpack_close=close
    E.ini_sys.r_float_ex,E.ini_sys.r_string_ex,E.sound_object=float,str,sound
    lam.snd_obj=nil
    local damage=load("liz_fdda_redone_auto_cancel",dir)
    settings["consumables/auto_cancel"],settings["consumables/ac_wound"]=true,true
    damage.initialize()
    start("hold");damage.actor_on_before_hit({type=5});unused()
    start("drink")
    assert(a.consuming(1,"water"))
    quick_release()
    assert(not qr.pending() and not allocation)
    drain()
    assert(t.trace().before==1 and t.trace().eaten==1 and t.trace().last==1)
    start("hold");lam.add_action(lam.get_template_action_wait_for_seconds(.15));unused()
    start("close");t.block(true);drain();assert(t.trace().before==1 and not t.trace().eaten);t.block(false)
    lam.add_action(lam.get_template_action_wait_for_seconds(.15))
    button(saved.water,4):Click()
    unused()
    local function direct(id,n)
        log={}
        button(saved.water,n):Click()
        assert(t.trace().before==1 and t.trace().check==id and not request.pending())
        drain()
        assert(table.concat(log,",")=="drink" and t.trace().eaten==1 and t.trace().last==id)
    end
    drink.owner=actor;gear.wear_hip(badge);direct(106,6);drink.owner=stash;gear.wear_hip(nil)
    opt.backpack_retrieval=false;direct(1,4);opt.backpack_retrieval=true
    cfg.enabled=false;direct(1,4);cfg.enabled=true
    settings["backpack/enable"]=false;preview("PACK","Backpack");direct(1,4);settings["backpack/enable"]=true
    E.ini_sys.line_exist=no;direct(1,4);E.ini_sys.line_exist=yes
    bp.get_template_action_backpack_close=nil;direct(1,4)
    cfg.unavailable="block"
    preview("PACK","Unavailable")
    button(saved.water,4):Click()
    unused()
    cfg.unavailable="immediate"
    bp.get_template_action_backpack_close=close
    settings["consumables/enable"]=false
    fd.initialize()
    start("close");drain()
    assert(table.concat(log,",")=="open,hold,close" and t.trace().eaten==1 and t.trace().last==1)
    settings["consumables/enable"]=true
    fd.initialize()
    start("hold");lam.actor_on_before_death()
    assert(not t.trace().before and not t.trace().eaten and not request.pending() and not input.is_input_disabled)
    print("PASS "..mod.." retrieval, FDDA speed modes, interruption, ownership, release entry, veto and fallbacks")
end
