-- Run inside the profile's real Quick Release scenario. Drive the wheel
-- handler through a short fake motion, then resume it *after* the save or
-- release. The other wheel suite runs the installed LAM2 and FDDA code.
return function(E,item,pack,reload,deploy,whole,press)
    local function yes() return true end
    local function no() return false end
    local request=E.inventory_tetris_retrieval
    local attempts,stops=0,0
    local function prohibited() attempts=attempts+1;return false end
    local function motion(name)
        return {speed=1,sec=name,anm=name,enter=yes,exit=yes,execute=function()return 1 end}
    end
    local search
    local option={OnClick=prohibited}
    local m={dynamic_tab_handlers={},classes={QConsumableWheelOption=option}}
    E.inventory_tetris_wheel.install(m)
    local original={}
    local function replace(key,value)
        original[#original+1]={key,E[key]}
        E[key]=value
    end
    local sections=E.inventory_tetris_profiles.access_config().sections
    local sec=item:section()
    local prior=sections[sec]
    sections[sec]="prefer_ready"
    local visible=true
    replace("haru_quick_action_wheel_mcm",{GUI={Close=function()visible=false end,
        IsShown=function()return visible end},TAB_MANAGER=m})
    local is_item=E.IsItem
    replace("IsItem",function(kind,s,...)
        if kind=="consumable" and sec==s then return true end
        if is_item then return is_item(kind,s,...) end
    end)
    replace("get_console_cmd",function(_,slot) if slot=="slot_2" then return sec end end)
    replace("lam2",{is_running=function()return search~=nil end,has_queued_actions=no,
        add_action=function(action)search=action end,states={success=1,fail=2,running=0}})
    replace("liz_fdda_redone_backpack",{get_template_action_backpack_open=function()return motion("open")end,
        get_template_action_backpack_idle=function()return motion("idle")end,
        get_template_action_backpack_close=function()return motion("close")end})
    replace("liz_fdda_redone_mcm",{get_config=yes})
    replace("liz_fdda_input_manager",{})
    replace("character_community",function()return "actor_stalker" end)
    replace("IsMoveState",no)
    replace("ini_sys",setmetatable({section_exist=yes,line_exist=yes},{__index=E.ini_sys or {}}))
    replace("game",setmetatable({get_motion_length=function()return 500 end,
        stop_hud_motion=function() stops=stops+1 end},{__index=E.game}))
    replace("CInventory__eat",prohibited)
    local function begin(hotkey)
        assert(E.inventory_tetris_access.source(item,true)=="backpack")
        if hotkey then
            local f={ret_value=true}
            press(77,63,false,f)
            assert(not f.ret_value)
        else
            visible=true
            option.OnClick({section=sec})
        end
        assert(request.pending() and search and search:execute(.05)==0 and search:execute(.6)==0)
    end
    local function stale()
        assert(not request.pending() and search:execute(5)==2)
        search:exit()
        search=nil
        assert(attempts==0 and E.db.actor:item_in_slot(13)==pack and item:parent()==E.db.actor)
        whole()
    end
    begin(false)
    local save=reload()
    assert(save.inventory_tetris.items[item:id()].sec==sec and not save.inventory_tetris_storage.job)
    stale()
    begin(true)
    save=reload()
    assert(save.inventory_tetris.items[item:id()].sec==sec and not save.inventory_tetris_storage.job)
    stale()
    begin(true)
    local box=deploy()
    assert(not request.pending() and search:execute(5)==2)
    assert(stops==3 and attempts==0 and box.children[item:id()]==item)
    for _,pair in ipairs(original) do E[pair[1]]=pair[2] end
    sections[sec]=prior
    -- Pretend a stale callback survives through a full release and return.
    return box,stale
end
