-- Real Haru tab manager, options, controls and FDDA consumption logic
-- under LuaJIT. Only the engine, native widgets and actor are simulated.
local root=assert(arg[1],"pass the GAMMA directory").."/mods/"
local haru="446- Quick Action Wheel - HarukaSai"
local gamma="G.A.M.M.A. Quick Action Wheel Balance"
local priler="GAMMA-Mags-Reloaded-Priler-Fork"
local function noop() end
local function no() return false end
local function yes() return true end

local function run(mod,override,search)
    local E=setmetatable({},{__index=_G})
    E._G=E
    local function load(name,dir)
        local m=setmetatable({},{__index=E})
        E[name]=m
        -- Emulate the class/super calls that X-Ray supplies to Lua.
        m.class=function(key)
            local cls={}
            m[key]=cls
            cls.__index=cls
            local function init(self,c,...)
                if not c or not c.__init then return end
                local saved=m.super
                m.super=function(...) return init(self,getmetatable(c).__index,...) end
                c.__init(self,...)
                m.super=saved
            end
            local mt={__call=function(c,...)
                local o=setmetatable({},c)
                init(o,c,...)
                return o
            end}
            setmetatable(cls,mt)
            return function(parent) mt.__index=parent end
        end
        m.script_name=function()return name end
        local path=(dir and root..dir.."/" or "").."gamedata/scripts/"..name..".script"
        setfenv(assert(loadfile(path)),m)()
        return m
    end
    local function tetris(name) return load("inventory_tetris_"..name) end
    local trace,objects,slots,positions={}, {}, {}, {}
    local actor={id=function()return 0 end,alive=yes,active_item=noop}
    local stash={id=function()return 7000 end}
    local busy,manual,animated,block,invalid,scans=false,false,false,false,false,0
    local kinds={water="i_drink",bread="i_food",aid="i_medical",raw="i_mutant_raw",
        meat="i_mutant_cooked",tea="custom",soda="custom",tool="i_tool",drug="custom"}
    local food={["Items (Food)"]={"bread","meat","raw"},["Items (Drink)"]={"water","tea"},
        ["Items (Medical)"]={"aid","drug"}}
    local function add(id,sec,x,y,where,uses)
        local o={owner=actor,uses=uses,id=function()return id end,section=function()return sec end,
            get_remaining_uses=function(self)return self.uses end,parent=function(self)return self.owner end}
        objects[id]=o
        if x then
            positions[id]={sec=sec,x=x,y=y,w=1,h=sec=="water" and 2 or 1,
                pocket=where=="pockets",rig=where=="rig" or where=="pouches"}
        end
        return o
    end
    function actor:item_in_slot(i) return slots[i] end
    function actor:is_on_belt(obj) return obj.belt end
    function actor:iterate_ruck(fn)
        scans=scans+1
        for _,o in pairs(objects) do if o.owner==self then fn(self,o) end end
    end
    actor.iterate_inventory=actor.iterate_ruck
    function actor:object(sec)
        local first
        for id,o in pairs(objects) do
            if o:section()==sec and o.owner==self and (not first or id<first:id()) then first=o end
        end
        return first
    end
    function actor:eat(o)
        if o:section()=="items_anm_dummy" then return end
        trace.eaten=(trace.eaten or 0)+1
        trace.last=o:id()
    end
    E.db={actor=actor}
    E.level={object_by_id=function(id)return objects[id] end}
    E.alife_object=function(id)
        local o=objects[id]
        if o then return {parent_id=o.server or o.owner:id(),section_name=o.section} end
    end
    E.IsItem=function(t,sec)
        if t=="multiuse" then return sec=="water" or sec=="aid" end
        return t=="consumable" and kinds[sec]~=nil
    end
    E.SYS_GetParam=function(_,sec,key,def)
        if key=="kind" then return kinds[sec] or def end
        if key=="is_mag" then return sec=="mag" end
        if key=="efth_item" then return sec=="drug" or sec=="water" end
        if key=="inventory_tetris_pockets" and sec=="coat" then return 3 end
        return def
    end
    local ini=dofile("tests/ini.lua")
    E.ini_file=function(k)
        if k==[[inventory_tetris\access.ltx]] then return ini(k,override) end
        if k:match("^inventory_tetris") then return ini(k) end
        return {section_exist=yes}
    end
    E.printf=function(fmt) if fmt:find("Invalid access.ltx",1,true) then invalid=true end end
    E.ui_inventory={GUI={IsShown=function()return manual end},UIInventory={}}
    E.RegisterScriptCallback=noop
    E.inventory_tetris_transfer={busy=function() return busy end}
    E.inventory_tetris_storage={mount_matches=yes}
    E.inventory_tetris_ground={protected=no}
    E.inventory_tetris_containers={kind=no}
    tetris("inventory")
    tetris("layout")
    tetris("wrist")
    local profiles=tetris("profiles")
    profiles.init()
    local gear=tetris("equipment")
    local a=tetris("access")
    E.inventory_tetris_release={pending=no}
    tetris("retrieval")
    tetris("wheel")
    tetris("ejection")
    local reload=tetris("reload")
    local opt={enabled=true,medicine=true,wheel_provisions=true,backpack_retrieval=true,reloads=true,
        quick_slots=true,wheel_indicators=true}
    a.options(opt)
    slots[7]=add(101,"coat")
    slots[13]=add(102,"itm_backpack")
    add(103,"it_rig_smersh")
    add(104,"it_pouch_utility")
    gear.load({id=103,sec="it_rig_smersh",mounts={left={id=104,sec="it_pouch_utility",key=1}}})
    local pack=add(1,"water",1,1,"backpack",4)
    local pouch=add(2,"water",9,1,"pouches",1)
    -- The Utility pouch's two-cell pocket runs horizontally.
    positions[2].rotated=true
    local rig=add(3,"water",1,1,"rig",3)
    local partial=add(4,"water",8,1,"rig",2)
    local foodPack=add(5,"bread",2,1,"backpack")
    add(6,"bread",2,1,"rig")
    local pocket=add(7,"bread",1,1,"pockets")
    local aid=add(8,"aid",3,1,"backpack",3)
    local ready=add(9,"aid",2,1,"pockets",2)
    add(10,"raw",4,1,"backpack")
    add(11,"meat",5,1,"backpack")
    add(12,"tea",6,1,"backpack")
    add(13,"soda",7,1,"backpack")
    add(14,"tool",8,1,"backpack")
    add(15,"drug",9,1,"backpack")
    add(16,"items_anm_dummy")
    add(17,"water",9,1,"pouches",5).owner=stash
    positions[17].rotated=true
    add(18,"water",11,1,"backpack",5).belt=true
    add(19,"water",12,1,"backpack",5).server=stash:id()
    add(20,"water",13,1,"backpack",5)
    positions[20].sec="other"
    add(21,"water",8,2,"rig",5) -- crosses into a hole
    add(22,"water",3,1,"pockets",5) -- cannot fit
    add(23,"water",9,1,"pouches",0)
    positions[23].rotated=true
    local function bind() a.bind(positions,18,3) end
    bind()
    positions[2].rotated=false
    assert(not a.source(pouch,true))
    positions[2].rotated=true
    assert(a.source(pouch)=="pouches" and a.source(pocket)=="pockets")
    assert(a.source(pack,true)=="backpack" and not a.accessible(pack))
    assert(a.source(rig)=="rig" and not a.source(objects[21],true))
    if invalid then
        local cfg=profiles.access_config()
        assert(override and override.bad and cfg.drink=="prefer_ready" and cfg.rank.pockets==1)
        return
    end
    assert(not (override and override.bad),"bad configuration accepted")
    local rank=profiles.access_config().rank
    if override then
        assert(rank.hip==(override.quick_wheel.ready_order:find("hip") and 3 or 4))
    else assert(rank.hip==2) end
    E.GetARGB=function()return 1 end
    E.IsWeapon=no
    E.IsMoveState=no
    E.lam2={log=noop,add_action=function(action)
        assert(not trace.animation,"double queued use")
        trace.animation=action
    end}
    E.actor_effects={}
    E.ui_options={get=no}
    E.liz_fdda_redone_mcm={get_config=function(key)return animated and key=="consumables/enable" end}
    E.itms_manager={actor_on_item_before_use=function(o,flags)
        trace.before=(trace.before or 0)+1
        trace.check=o:id()
        if block then flags.ret_value=false end
    end}
    local fd=load("liz_fdda_redone_consumables","447- FDDA Redone - lizzardman")
    local real_template=fd.get_template_action_play_animation_fdda_config
    fd.get_template_action_play_animation_fdda_config=function() return {tm=0.1,duration=1} end
    fd.initialize()
    local quick={}
    E.get_console_cmd=function(kind,name) assert(kind==0) return quick[name] end
    if search then
        local ui=E.ui_inventory.UIInventory
        ui.Action_Use=function(_,obj)
            if type(obj)=="number" then obj=objects[obj] end
            if E.CInventory__eat(obj) then actor:eat(obj) end
        end
        ui.On_CC_Mouse1_DB,ui.On_CC_Mouse2=noop,noop
        load("quick_use_prio","337- QoL Bundle - Utjan")
        if mod==gamma then
            -- CUSTOM load order. Western Goods replaces Utjan's field
            -- callback but leaves its inventory double-click hook intact.
            E.western_goods_core={}
            E.SendScriptCallback=function(name,o,flags)
                assert(name=="western_goods_on_item_before_use")
                trace.western=o:id()
            end
            load("z_liz_fdda_redone_western_goods_patch","447- FDDA Redone - lizzardman")
            E.utils_ui={}
            load("aaa_efth_lua","EFT Style Health System")
            load("zzz_efth_items","EFT Style Health System")
        end
    end
    load("zzzz_inventory_tetris_medical").on_game_start()
    E.CInventory__eat=function(o)
        local flags={ret_value=true}
        E.itms_manager.actor_on_item_before_use(o,flags)
        return flags.ret_value
    end
    E.CUIScriptWnd={}
    local arm=load("haru_arm",haru)
    E.sound_object=noop
    E.device=function()return {height=768,width=1024} end
    E.vector2=function()return {set=function(_,x,y)return {x=x,y=y} end} end
    local function widget()
        return {GetWidth=function()return 40 end,GetHeight=function()return 40 end,
            GetWndPos=function()return {x=0,y=0} end,SetWndPos=noop,SetWndSize=noop,
            TextControl=function(self)return self end,SetText=function(self,s)self.text=s end,
            SetTextColor=function(self,v)self.color=v end,Show=function(self,v)self.shown=v end}
    end
    E.ui_item={get_sec_name=tostring}
    E.CScriptXmlInit=function()return {ParseFile=noop,ReadAttribute=function()return "0" end,
        InitStatic=function(_,path)
            local w=widget()
            if path=="wheel_mark" then trace.mark=w end
            return w
        end} end
    E.utils_ui={UICellContainer=function()
        local c={cell=widget(),W=1,H=1,Colorize=function(self,v)self.color=v end}
        return {AddItemManual=noop,prof=widget(),cell={c}}
    end}
    E.utils_xml={screen_ratio=function()return 1 end}
    E.game={translate_string=tostring}
    E.ui_debug_main={get_spawn_table=function(name)return food[name] or {} end}
    E.ini_sys={r_float_ex=noop,r_string_ex=function(_,sec)return kinds[sec] end,section_exist=yes}
    E.ui_mcm={}
    E.utils_item={}
    E.SCANNED_SLOTS={}
    E.DIK_keys={}
    E.dup_table=function(t)local r={} for k,v in pairs(t) do r[k]=v end return r end
    E.invert_table=function(t)local r={} for k,v in pairs(t) do r[v]=k end return r end
    E.custom_functor_autoinject={add_functor=noop}
    E.item_weapon={}
    E.magazine_binder={is_magazine=no,is_supported_weapon=no}
    E.magazines={}
    E.AC_ID=0
    reload.install_wheel() -- before QAW exists
    local q=load("haru_quick_action_wheel_mcm",mod)
    q.on_game_start()
    local m=q.TAB_MANAGER
    local function priler_patch()
        E.CreateTimeEvent=function(_,_,_,fn) assert(fn()) end
        load("mag_qaw_field_load_patch",priler).on_game_start()
        assert(m.__mag_qaw_field_load_installed)
    end
    if mod==gamma then priler_patch() end
    reload.install_wheel()
    if mod==haru then priler_patch() end
    local cls=m.classes.QConsumableWheelOption
    local click,ammo,mag=cls.OnClick,m.classes.QAmmoWheelOption.OnClick,m.classes.QMagazineWheelOption.OnClick
    reload.install_wheel()
    assert(click==cls.OnClick and ammo==m.classes.QAmmoWheelOption.OnClick and mag==m.classes.QMagazineWheelOption.OnClick)
    local open,onclose
    local gui={IsShown=function()return open end,Close=function()
        trace.closed=(trace.closed or 0)+1
        open=false
        if onclose then onclose() end
    end,UpdateItems=noop,SetTitle=function(_,v)trace.title=v end}
    q.GUI=gui
    local function tab(number)
        m:SetCurrentTab(number,true)
        local items={}
        for _,item in ipairs(m.tabs[number]) do
            assert(item.class=="QConsumableWheelOption" and not items[item.section])
            items[item.section]=item
        end
        return items
    end
    local function button(entry,count)
        trace={}
        open=true
        local btn=m.classes[entry.class](E.CScriptXmlInit(),gui,unpack(entry.args))
        btn:Draw(40,40)
        local start=scans
        for _=1,30 do btn:Update() end
        assert(scans==start,"inventory rescanned in frame loop")
        local cell=btn:GetCellItem()
        assert(count==btn.count,"expected "..entry.section.." x"..count..", got "..btn.count)
        assert((count>0 and cell.cnt.text=="x"..count and cell.cnt.shown) or (count==0 and not cell.cnt.shown))
        if count==0 then assert(cell.color=="hide") end
        return btn
    end
    local function hover(btn,mark,label)
        assert((trace.mark and trace.mark.text)==mark,"wheel mark for "..btn.section)
        btn.AnimateCell=noop
        btn:SetState(arm.States.TOUCHED)
        assert(trace.title==btn.section..(label and "\\n"..label or ""),trace.title)
        local count=scans
        for i=1,20 do btn:SetState(arm.States.TOUCHED);btn:Update() end
        assert(count==scans,"rescanned while hovering")
        btn:SetState(arm.States.ENABLED)
        return btn
    end
    local function use(btn,id)
        btn:Click()
        if id then
            assert(trace.closed==1 and trace.before==1 and trace.check==id and trace.last==id and trace.eaten==1,
                "expected #"..id..", got "..tostring(trace.last))
        else
            assert(not trace.before and not trace.eaten and not trace.animation)
        end
    end
    local start=scans
    local dynamic=tab(4)
    assert(scans==start+1,"dynamic food tab must share one ruck walk")
    local meds=tab(5)
    assert(not dynamic.raw and not meds.drug and meds.aid.id==9)
    m:AddItem(1,pack,"water")
    m:AddItem(1,aid,"aid")
    m:AddItem(1,objects[13],"soda")
    m:AddItem(1,objects[14],"tool")
    local saved=tab(1)
    assert(saved.water.id==1 and saved.aid.id==8)
    if override then
        assert(dynamic.water.id==2 and not dynamic.tea and not dynamic.meat)
        assert(dynamic.bread.id==5 and a.find("bread"):id()==6)
        use(hover(button(dynamic.bread,3),nil,nil),5) -- native exception
        use(button(saved.water,6),2)
        use(button(saved.soda,0),nil)
        use(button(saved.tool,1),14)
        rig.owner,partial.owner,pouch.owner=stash,stash,stash
        assert(not tab(4).water)
        local empty=button(saved.water,0)
        use(empty,nil)
        m:SetCurrentTab(1)
        empty.idx=1
        empty:OnRightClick()
        assert(#m.tabs[1]==3 and not m.tabs[1].__sections.water)
        return
    end
    assert(dynamic.water.id==4 and dynamic.bread.id==7 and dynamic.meat and dynamic.tea)
    if not search then
        -- Stress the installed dynamic tab and the saved-button path.
        -- Count engine crossings as well as time, independent of CPU speed.
        local slot,reads=actor.item_in_slot,0
        actor.item_in_slot=function(self,i) reads=reads+1;return slot(self,i) end
        for i=1,512 do add(500+i,i%2==0 and "water" or "bread",nil,nil,nil,2) end
        local started,n=os.clock(),scans
        for i=1,40 do
            local items=tab(4)
            assert(items.water.id==4 and items.bread.id==7)
        end
        local tab_ms=(os.clock()-started)*1000/40
        assert(scans==n+40)
        local per_tab=reads/40
        assert(per_tab<60,"equipment scanned per item")
        local btn=button(saved.water,522)
        started,n=os.clock(),scans
        for i=1,100 do hover(btn,"READY","Rig") end
        assert(scans==n+100)
        print(("BENCH %s +512 objects | %.3f ms/tab | %.3f ms/hover +20 frames | %d slot reads/tab")
            :format(mod,tab_ms,(os.clock()-started)*10,per_tab))
        for i=1,512 do objects[500+i]=nil end
        actor.item_in_slot=slot
    end
    local hip=add(107,"it_case_hip")
    local badge={id=107,sec="it_case_hip",key=1704}
    gear.wear_hip(badge)
    local drink=add(106,"water",1,1,nil,2)
    positions[106].hip=badge.key
    assert(a.source(drink)=="hip" and not a.in_rig(drink))
    assert(tab(4).water.id==106)
    use(hover(button(saved.water,12),"READY","Hip pouch"),106)
    local stale=button(saved.water,12)
    gear.wear_hip({id=107,sec="it_case_hip",key=1705})
    assert(not a.source(drink,true))
    use(stale,4)
    gear.wear_hip(badge)
    hip.owner=stash
    assert(tab(4).water.id==4)
    hip.owner=actor
    gear.wear_hip(nil)
    drink.owner=stash
    use(hover(button(dynamic.water,10),"READY","Rig"),4)
    use(button(saved.water,10),4)
    use(hover(button(dynamic.bread,3),"READY","Pocket"),7)
    use(button(meds.aid,2),9)
    use(button(saved.aid,2),9)
    assert(saved.water.id==1 and saved.aid.id==8,"rewrote pinned entries")
    ready.owner=stash
    assert(not tab(5).aid)
    use(hover(button(saved.aid,0),"--","Unavailable"),nil)
    ready.owner=actor
    manual=true
    assert(E.CInventory__eat(pack) and trace.check==1 and E.CInventory__eat(aid) and trace.check==8)
    manual=false
    block=true
    local veto=button(saved.water,10)
    veto:Click()
    assert(trace.before==1 and trace.check==4 and not trace.eaten)
    block=false
    local before,attempts=E.CInventory__eat,0
    E.CInventory__eat=function(obj)
        attempts=attempts+1
        assert(attempts==1 and obj==partial)
        E.inventory_tetris_wheel.use_exact(obj)
        obj.uses=obj.uses-1
        return true
    end
    local old_uses=partial.uses
    button(saved.water,10):Click()
    assert(partial.uses==old_uses-1 and attempts==1 and not trace.eaten)
    partial.uses,E.CInventory__eat=old_uses,before
    animated=true
    fd.initialize()
    local anim=button(saved.water,10)
    anim:Click()
    anim:Click()
    assert(trace.closed==1 and trace.before==1 and trace.animation.item==partial and not trace.eaten)
    assert(a.consuming(4,"water") and not a.consuming(3,"water"))
    assert(tab(4).water.id==3,"FDDA's pending drink was selected again")
    trace.animation:on_execute(0.5)
    trace.animation:on_execute(1)
    assert(trace.eaten==1 and trace.last==4 and not a.consuming(4,"water"))
    animated=false
    fd.initialize()
    local btn=button(saved.water,10)
    partial.uses=0
    use(btn,3)
    rig.owner=stash
    use(hover(button(saved.water,5),"READY","Rig pouch"),2)
    objects[104].owner=stash
    if search then
        fd.get_template_action_play_animation_fdda_config=real_template
        return dofile("tests/retrieval.lua")({E=E,load=load,fd=fd,mod=mod,actor=actor,slots=slots,objects=objects,
            add=add,stash=stash,saved=saved,tab=tab,button=button,opt=opt,positions=positions,drink=drink,badge=badge,
            hover=hover,quick=quick,reset=function() open=false;trace={} end,
            trace=function()return trace end,block=function(v)block=v end,manual=function(v)manual=v end,
            busy=function(v)busy=v end,onclose=function(f)onclose=f end})
    end
    use(button(saved.water,4),1)
    slots[13]=nil
    assert(not tab(4).water)
    use(button(saved.water,0),nil)
    slots[13]=objects[102]
    positions[1]=nil
    use(button(saved.water,4),1) -- fresh pickup
    busy=true
    assert(not tab(4).water and not tab(5).aid)
    use(button(saved.water,0),nil)
    busy=false
    onclose=function() pack.owner=stash end
    use(button(saved.water,4),nil)
    assert(trace.closed==1)
    pack.owner=actor
    onclose=function() busy=true end
    use(button(saved.water,4),nil)
    busy=false
    onclose=function() slots[13]=add(105,"itm_backpack") end
    use(button(saved.water,4),nil)
    slots[13],onclose=objects[102],nil
    a.suspend()
    assert(not tab(4).water)
    bind()
    opt.wheel_provisions=false
    assert(tab(4).water.id==1 and not tab(5).drug)
    opt.medicine=false
    use(button(saved.aid,5),8)
    opt.enabled=false
    assert(tab(5).drug and tab(4).bread.id==5)
    opt.enabled,opt.wheel_provisions,opt.medicine=true,true,true
    a.bind({},nil,0)
    assert(tab(4).bread.id==5)
    bind()
    local data={}
    m:save_state(data)
    local old=cls.OnClick
    m:InitClasses()
    reload.install_wheel()
    m:load_state(data)
    assert(cls.OnClick==old)
    assert(tab(4).bread.id==7)
    assert(arm.WheelOption.Click)

    -- Run Priler's real right-click -> ammo tab -> timer path. Its
    -- section lookup returns the reserve first. Only the ready box may
    -- be passed to begin_mag_load, even if it moves during the timer.
    local mb=E.magazine_binder
    mb.is_carried_mag,mb.is_compatible,mb.toggle_carried_mag=yes,yes,noop
    mb.get_magazine_caliber=function() return {"ammo"} end
    local rounds=add(40,"ammo",14,1,"backpack")
    local available=add(41,"ammo",4,1,"rig")
    rounds.ammo_get_count,available.ammo_get_count=function()return 20 end,function()return 3 end
    local field=add(42,"mag",6,1,"rig")
    add(43,"mag",15,1,"backpack")
    local used,delay
    E.magazines.begin_mag_load=function(mag,box)
        assert(mag==field and box==available)
        used=box:id()
        return true
    end
    reload.install()
    local magClass=m.classes.QMagazineWheelOption
    local option=magClass(E.CScriptXmlInit(),gui,"mag",42)
    assert(option:CanLoadInActiveWeapon(field))
    assert(not magClass(E.CScriptXmlInit(),gui,"mag",43):CanLoadInActiveWeapon(objects[43]))
    E.CreateTimeEvent=function(_,_,_,fn) delay=fn end
    local function choose()
        used,delay=nil,nil
        open=true
        option:OnRightClick()
        assert(m.mag_to_reload==field)
        local supply=m.classes.QAmmoWheelOption(E.CScriptXmlInit(),gui,"ammo")
        supply:Click()
        assert(delay and not m.mag_to_reload and not used)
    end
    choose()
    assert(delay() and used==41)
    gear.wear_hip(badge)
    positions[41].rig,positions[41].hip,positions[41].x=false,badge.key,1
    assert(a.source(available)=="hip" and not a.in_rig(available))
    choose()
    assert(delay() and used==41)
    choose()
    gear.wear_hip(nil)
    assert(delay() and not used)
    positions[41].rig,positions[41].hip,positions[41].x=true,nil,4
    choose()
    available.owner=stash
    assert(delay() and not used)
    available.owner=actor
    choose()
    busy=true
    assert(delay() and not used)

    -- Haru calls LoadInActiveWeapon after GUI:Close, which can run
    -- other handlers. No unload or switch may start on a stale click.
    busy=false
    local gun={id=function() return 77 end,section=function() return "gun" end,
        weapon_in_grenade_mode=no,cast_Weapon=function(self) return self end,
        GetAmmoType=function() return 0 end,
        AmmoTypeForEach=function(_,fn) fn(1,"ammo") end}
    local current=gun
    E.IsWeapon=function(obj) return obj==gun end
    actor.active_item=function() return current end
    local unload,change,load_mag,insert=0,0,0,0
    gun.unload_magazine=function() unload=unload+1 end
    gun.set_ammo_type=function(_,n) assert(n==1); change=change+1 end
    actor.reload_weapon=function() load_mag=load_mag+1 end
    local function ammo_click(hook)
        open,onclose=true,hook
        local supply=m.classes.QAmmoWheelOption(E.CScriptXmlInit(),gui,"ammo")
        supply:UpdateCanLoad()
        assert(supply.can_load_in_weapon and not supply.is_loaded)
        supply:Click()
        assert(not open)
    end
    ammo_click(function() current=nil end)
    current=gun
    ammo_click(function() available.owner=stash end)
    available.owner=actor
    ammo_click(function() busy=true end)
    busy=false
    assert(unload==0 and change==0 and load_mag==0)
    ammo_click()
    assert(unload==1 and change==1 and load_mag==1)
    E.magazines_mcm={get_config=no}
    gun.switch_state=function() insert=insert+1 end
    E.magazines.count_ammo=function()return {} end
    E.magazines.action_start_reload=noop
    E.magazines.create_time_event=noop
    open,onclose=true,function() field.owner=stash end
    option:Click()
    assert(not open and insert==0)
    field.owner,open,onclose=actor,true,nil
    option:Click()
    assert(not open and insert==1)
end
for _,mod in ipairs({gamma,haru}) do
    run(mod)
    run(mod,nil,true)
    run(mod,{quick_wheel={food="ready_only",drink="ready_only",ready_order="pouches,rig,pockets"},
        wheel_sections={soda="ready_only",bread="native"}})
    run(mod,{quick_wheel={food="ready_only",drink="ready_only",ready_order="pouches,rig,hip,pockets"},
        wheel_sections={soda="ready_only",bread="native"}})
    print("PASS "..mod.." dynamic and saved options, counters, FDDA, veto, owner changes, Mags hooks and LTX")
end
for _,v in ipairs({{food="invalid"},{drink="immediate"},{ready_order="rig,pockets,rig"},{ready_order="pouches,rig"},
    {indicators="yes"},{quick_slots="2"}}) do
    run(gamma,{bad={},quick_wheel=v})
end
print("PASS invalid wheel settings fall back without disabling storage")
