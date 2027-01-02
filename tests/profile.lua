-- Simulation scaffold adapted from the local Inventory Sections test harness.
-- LuaJIT smoke test with the GAMMA 0.9.5.1 CUSTOM packages. Run from
-- project root, passing the GAMMA directory that contains mods/.
-- Uses local scripts in memory. All objects, config writes, time and UI
-- controls in this process are fake. No third-party source is packaged.
local order=arg[2] or "standalone"
local sections=os.getenv("IT_TEST_SECTIONS") or "Inventory-Sections-v1.0.0-beta.1"
local root = assert(arg[1], "pass the GAMMA directory") .. "/mods/"
local function read(path)
    local f = assert(io.open(path, "rb"))
    local src = f:read("*a"):gsub("\r","")
    f:close()
    return src
end
local function upstream(mod, name)
    return read(root .. mod .. "/gamedata/" .. name)
end
local function noop() end
local function execute(src, env, name)
    local fn = assert(loadstring(src, name))
    setfenv(fn, env)()
end
local function method(src, name)
    local start = "function " .. name:gsub("%.", "%%.") .. "%b()"
    return assert(src:match(start .. ".-\nend\n"), "method missing " .. name)
end
local E={assert=assert,error=error,ipairs=ipairs,pairs=pairs,math=math,table=table,type=type,
    unpack=unpack,tostring=tostring,tonumber=tonumber,string=string,pcall=pcall,select=select,
    setmetatable=setmetatable,rawget=rawget,rawequal=rawequal,print=print,DIK_keys={},sound_object=noop,GetARGB=function(...) return {...} end,
    GetFontLetterica16Russian=noop,device=function() return {time_delta=16,height=arg[3]=="optimized" and 1080 or 1440} end,
    CreateTimeEvent=noop,RemoveTimeEvent=noop,time_continual=function() return 100 end,
    empty_table=function(t) for k in pairs(t) do t[k]=nil end end,
    is_empty=function(t) return next(t)==nil end,
    size_table=function(t) local i=0 for _ in pairs(t) do i=i+1 end return i end,
    clamp=function(v,a,b) return math.max(a,math.min(b,v)) end,
    str_explode=function(s) local t={} for v in s:gmatch("[^,]+") do t[#t+1]=v end return t end,
    rax_dynamic_custom_functor={add_functor=noop},rax_persistent_highlight={register=noop},
    rax_icon_layers={register=noop},ui_inventory={UIInventory={}}}
E._G=E
E.CGameObject_NetSpawn=noop
E.CSpecificCharacterInit=noop -- DXML supplies the character money policy.
E.next=next
E.is_not_empty=function(t) return next(t)~=nil end
local drag_time=100
E.get_time=function() return drag_time end
E.DIK_keys={DIK_ESCAPE=12,DIK_BACK=14,DIK_R=19,MOUSE_1=1,MOUSE_2=2,DIK_K=3,DIK_J=4,DIK_F=5,DIK_LCONTROL=8,DIK_LSHIFT=9}
E.DIK_keys.DIK_RSHIFT=10
E.ui_events={WINDOW_KEY_PRESSED=1,WINDOW_KEY_RELEASED=2}
E.DIK_keys.DIK_D=32
E.DIK_keys.DIK_LMENU,E.DIK_keys.DIK_RMENU=56,184
local active_bag, mouse_y, mouse_x
E.GetCursorPosition=function() return {x=mouse_x or 60,y=mouse_y or 0} end
local tick = 0
E.time_global=function() return tick end
local function module(name)
    local m=setmetatable({},{__index=E})
    E[name]=m
    return m
end
local function addon(name)
    local m=module(name)
    execute(read("gamedata/scripts/"..name..".script"),m,name)
    return m
end
local messages, callbacks={},{}
function E.printf(fmt,...)
    messages[#messages+1]=fmt:format(...)
    if messages[#messages]:find("Inventory Tetris",1,true) then print(messages[#messages]) end
end
function E.RegisterScriptCallback(name,fn)
    if type(fn)~="function" then return end
    local prev=callbacks[name]
    if not prev then callbacks[name]=fn
    else callbacks[name]=function(...) prev(...); fn(...) end end
end
function E.spairs(t,cmp)
    local idx={}
    for i in pairs(t) do idx[#idx+1]=i end
    table.sort(idx,function(a,b) return cmp(t,a,b) end)
    local i=0
    return function() i=i+1 local k=idx[i] if k then return k,t[k] end end
end

local ini,section={}
for s in upstream("110- SortingPlus - RavenAscendant","configs/sortingplus.ltx"):gmatch("[^\n]+") do
    local h=s:match("^%[(.-)%]")
    if h then section=h ini[h]={} end
    local k,v=s:match("^%s*([%w_]+)%s*=%s*([^;%s]+)")
    if k and section then table.insert(ini[section],{k,v}) end
end
E.ini_file=function() return {line_count=function(self,k) return #ini[k] end,
    r_line_ex=function(self,k,i) return true,unpack(ini[k][i+1]) end} end
local config={}
local function options(node,path)
    path=(path or "")..node.id
    if node.def~=nil then config[path]=node.def end
    for _,sub in ipairs(node.gr or {}) do options(sub,path.."/") end
end
E.ui_mcm={get=function(k) assert(config[k]~=nil,"bad setting "..k); return config[k] end,
          set=function() error("foreign settings write") end}

local W={}
E.Frect=function()return {set=function(s,a,b,c,d) s.x1,s.y1,s.x2,s.y2=a,b,c,d; return s end} end
function W:GetAbsoluteRect(r)
    r.x1,r.y1=self.ox or 0,self.oy or 0
    if self.layout then
        local parent=self.layout_parent
        r.x1,r.y1=self.x+(parent and parent.x or 0),self.y+(parent and parent.y or 0)
    end
    r.x2,r.y2=r.x1+self.w,r.y1+self.h
end
function W:GetHeading() return self.angle or 0 end
function W:EnableHeading(b) self.angle_enabled=b end
function W:SetHeading(angle) self.angle=angle end
function W:InitTexture(name) self.texture=name end
function W:SetTextureRect(r)
    self.texrect=r
    if self.texture==[[ui\inventory_tetris_equipment]] or self.texture==[[ui\inventory_tetris_field]] then
        local width=self.texture==[[ui\inventory_tetris_field]] and 2048 or 1024
        assert(r.x1>=0 and r.x2<=width and r.y1>=0 and r.y2<=1024 and r.x1<r.x2 and r.y1<r.y2)
    end
end
W.SetStretchTexture=noop
W.__index=W
local function window(w,h) return setmetatable({w=w or 40,h=h or 40,shown=true,x=0,y=0,pos=0},W) end
E.vector2=function() return {set=function(_,x,y) return {x=x,y=y} end} end
function W:SetWndPos(p)
    if self.fault then self.fault=false; error("injected move failure") end
    self.x,self.y=p.x,p.y
end
function W:GetWndPos() return {x=self.x,y=self.y} end
function W:GetWidth() return self.w end
function W:GetHeight() return self.h end
function W:SetWndSize(p) self.w,self.h=p.x,p.y end
function W:IsShown() return self.shown end
function W:IsCursorOverWindow()
    if not self.parent or not mouse_x or not mouse_y then return false end
    local x,y=mouse_x-self.parent.ox-self.x,mouse_y-self.parent.oy-self.y
    return x>=0 and y>=0 and x<self.w and y<self.h
end
function W:Show(v) self.shown=v end
function W:TextControl() return self end
function W:SetText(t) self.text=t end
function W:SetTextureColor(c) self.rgb=c end
W.SetTextColor,W.SetFont,W.SetVTextAlignment,W.SetAutoDelete=noop,noop,noop,noop
function W:Clear() self.content=nil end
function W:AddWindow(w)
    assert(not self.content)
    self.content=w
    self.cached_w,self.cached_h=w.w,w.h
end
function W:GetMinScrollPos() return 0 end
function W:GetMaxScrollPos() return self.content and self.content.h or 0 end
function W:GetCurrentScrollPos() return self.pos end
function W:SetScrollPos(p) self.pos=p end
E.CScriptXmlInit=function() return {
    ParseFile=function(self,path) self.path=path end,
    InitStatic=function(self,k,parent)
        -- The opening benchmark excludes the test-only disk read per widget.
        if arg[4]~="opening" and self.path~="ui_inventory_antifreeze.xml" then
            local p="configs/ui/"..self.path
            local xml=self.path=="inventory_sections.xml" and upstream(sections,p) or read("gamedata/"..p)
            assert(xml:find("<"..k:match("[^:]+$").." "))
        end
        local win=window()
        if parent then
            parent.draw_count=(parent.draw_count or 0)+1
            win.draw_parent,win.draw_order=parent,parent.draw_count
        end
        return win
    end} end
local ratio=0.75
E.utils_xml={screen_ratio=function() return ratio end,
    get_icons_texture=noop, get_item_axis=function()return {w=1,h=1} end, sync_element=function(a,b) a.x,a.y,a.w,a.h=b.x,b.y,b.w,b.h end}
local objs,carried={},{}
local actor={id=function() return 0 end}
E.db={actor=actor}
local slots={}
local function equipment(slot,sec)
    slots[slot]=sec and {section=function() return sec end}
end
equipment(7,"medium_trenchcoat_base")
equipment(13,"equ_military_pack")
function actor:item_in_slot(slot)
    if slot==2 and self.active_item then return self:active_item() end
    return slots[slot]
end
-- Stock weights from Anomaly's packed configs/items/outfits/o_backpack.ltx.
-- Exercise these even on machines that have no loose backpack replacer.
local ratings={itm_backpack=21,equ_small_pack=28,equ_small_military_pack=34,
    equ_military_pack=41,equ_tourist_pack=47}
local kinds={rifle="w_rifle",tool="i_tool",bandage="i_medical",medkit="i_medical",part="i_part",beans="i_food",
    quest="i_quest",note="i_letter",ammo="w_ammo",powder="w_ammo",mag="w_ammo",unknown="custom"}
local case_params={}
for _,suffix in ipairs({"_cases","_pouches","_backpacks",""}) do
    local current
    for line in io.lines("gamedata/configs/mod_system_inventory_tetris"..suffix..".ltx") do
        local sec,parent=line:match("^%[([%w_]+)%]:?([%w_]*)")
        if sec then
            current=setmetatable({},{__index=case_params[parent]})
            case_params[sec]=current
        elseif current then
            local k,v=line:match("^([%w_]+) = (.+)")
            if k then current[k]=tonumber(v) or v end
        end
    end
end
for sec,params in pairs(case_params) do
    if sec:match("^it_pack_") then ratings[sec]=params.additional_inventory_weight end
end
function E.SYS_GetParam(_,sec,k,def)
    if case_params[sec] and case_params[sec][k] then return case_params[sec][k] end
    if k=="slot" and ratings[sec] then return 12 end
    if k=="additional_inventory_weight" then return ratings[sec] or def end
    if sec=="custom_pack" and k=="inventory_tetris_bag_rows" then return 1 end
    if sec=="custom_outfit" and k=="inventory_tetris_pockets" then return 5 end
    if k=="quest_item" then return sec=="quest" end
    if k=="kind" then return kinds[sec] or def end
    if k=="class" then return ({ammo="AMMO_S",rifle="WP_AK74"})[sec] or def end
    if k=="is_mag" then return sec=="mag" end
    if k=="is_component" then return sec=="powder" end
    if k=="inv_grid_width" then return sec=="rifle" and 10 or 1 end
    if k=="inv_grid_height" then return sec=="rifle" and 4 or 1 end
    if k=="inv_grid_scale" then return sec=="rifle" and 2 or 1 end
    if k=="inv_grid_x" or k=="inv_grid_y" then return 0 end
    return def
end
E.magazine_binder={is_magazine=function(sec) return sec=="mag" end,
    is_carried_mag=function(id) return carried[id] end}
local outfits=upstream("GAMMA-Mags-Reloaded-Priler-Fork","configs/magazines/outfitloadouts/l_vanilla.ltx")
function E.magazine_binder.get_loadout_slots(o)
    local body=assert(outfits:match("%["..o:section().."%]([^%[]+)"))
    return tonumber(body:match("mag_limit_small%s*=%s*(%d+)")),
        tonumber(body:match("mag_limit_medium%s*=%s*(%d+)")),
        tonumber(body:match("mag_limit_large%s*=%s*(%d+)"))
end
E.level={object_by_id=function(id) return objs[id] end}
E.IsAmmo=function(o) return o:section()=="ammo" end
local function obj(id,sec,kg)
    objs[id]={id=function() return id end,section=function() return sec end,clsid=noop,name=noop,parent=function() return actor end,
        condition=function() return 1 end,weight=function() return kg or 0.25 end,
        ammo_get_count=function() return 30 end}
    return objs[id]
end

local U=module("utils_ui")
local C={Print=noop, On_Select=noop, Update=function() return "base" end, GetSortMethod=noop}
local Cell={Print=noop,GetXML=noop,Add_Icon=function(self,_,w,h) self.ico.w,self.ico.h=w*ratio,h end,Add_Shadow=noop,Add_Layers=noop,
    Update=function() return true end,UseMeatSortingLogic=function() return false end,Highlight=noop}
U.UICellContainer,U.UICellItem=C,Cell
-- Luabind dispatches == on two different UI instances to an unsupported
-- operator. Plain Lua tables silently allowed this in the original harness.
local cell_mt={__index=Cell,__eq=function() error("No such operator [__eq] defined in class [UICellItem]") end}
local bag_mt={__index=C,__eq=function() error("No such operator [__eq] defined in class [UICellContainer]") end}
setmetatable(Cell,{__call=function(_,cc,st,i)
    local hit=window()
    hit.parent=cc.st
    return setmetatable({ico=window(),shadow=window(),cell=hit,hl=window(),container=cc,indx=i,showcase=0,grid_size=cc.grid_size,
        grid_line=cc.grid_line,flags={}},cell_mt)
end})
local raw=upstream("Obriens_GAMMA_Overhaul_v1.6.2_FOMOD","scripts/utils_ui.script")
U.UICellProperties={}
execute(method(raw,"UICellProperties:OnListItemDbClicked"),U,"properties click")
local inv=upstream("G.A.M.M.A. Accurate Defense Values","scripts/ui_inventory.script")
local UI=E.ui_inventory.UIInventory
local I=module("test_interface")
-- Exercise another installation's trade UI without requiring the CUSTOM
-- weapon, equipment and rendering mods in that installation.
do
    local profile=os.getenv("IT_TEST_TRADE_PROFILE")
    local gamma=os.getenv("IT_TEST_TRADE_GAMMA") or arg[1]
    local mods=profile and read(dofile("tests/modlist.lua")(gamma,profile))
    function I.trade_source(name,default)
        if not mods then return default end
        for mod in mods:gmatch("[^\n]+") do
            if mod:sub(1,1)=="+" then
                local path=gamma.."/mods/"..mod:sub(2).."/gamedata/"..name
                local f=io.open(path,"rb")
                if f then
                    f:close()
                    print("Trade test",profile,name,mod)
                    return read(path)
                end
            end
        end
        error("missing "..name.." in "..profile)
    end
end
I.trade_inventory=I.trade_source("scripts/ui_inventory.script",inv)
I.trade_cells=I.trade_source("scripts/utils_ui.script",raw)
I.UIInventory=UI
I.CUIScriptWnd={OnKeyboard=function() return false end}
I.dik_to_bind=function() return 1 end
I.key_bindings={}
I.K_M1,I.K_M2,I.E_PRESS,I.E_RELEASE=1,2,1,2
I.K_CTRL,I.K_SHFT=8,9
I._GUIs={}
I.update_gui=noop
I.IsStalker=function(o) return o.dead==true end
execute(method(inv,"func_index"),I,"sort index")
E.ui_inventory.func_index=I.func_index
execute(method(inv,"UIInventory:Picker_Ownership"),I,"picker source")
execute(method(inv,"UIInventory:On_CC_Mouse2"),I,"inventory right click")
execute(method(inv,"UIInventory:InitProperties"),I,"properties")
execute(method(inv,"UIInventory:OnKeyboard"),I,"keyboard")
for _,name in ipairs({"LMode_PutAll","TMode_Sell","TMode_Buy","TMode_RefreshInventories","TMode_UpdatePrice","Action_Move","Action_Move_All","On_CC_Mouse1_DB","Cond_Childs","Action_Drop","Action_Drop_All","Cond_Move","Cond_Quest","LMode_ResetInventories","LMode_RefreshInventories"}) do
    local source=(name:match("^LMode") or name:match("^Action_Drop")) and inv or I.trade_inventory
    execute(method(source,"UIInventory:"..name),I,name)
end
U.K_M1,U.K_M2,U.E_PRESS,U.E_RELEASE=1,2,1,2
U.K_SHFT=9
execute(method(raw,"UICellContainer:OnKeyboard"),U,"bag keyboard")
local clicks=0
function C:On_Mouse1(idx) clicks=clicks+1 end
execute(method(raw,"UICellContainer:On_Mouse2"),U,"cell right click")
execute(method(raw,"UICellContainer:GetObj"),U,"cell object")
function C:IsCursorOverWindow() return rawequal(self,active_bag) end
for key,methods in pairs({
    UICellContainer={"AddItem","AddItemInCell","GetID","GetCell_ID","GetCell_SEC","GetCell_Focused","Callback","AddIndex",
        "RemoveIndex","RemoveItem_byID","Reset","IsFreeRoom","TakeRoom","Grow","Scroll_SetPos",
        "Scroll_GetHeight","Scroll_Reinit","IsShown","IsCellVisible","Update","On_Hover"},
    UICellItem={"AddChild","Add_Counter","HasChild","PopChild","ResetToChild","Reset","Show","IsShown","IsCursorOverWindow"}}) do
    for _,name in ipairs(methods) do execute(method(raw,key..":"..name),U,name) end
end
if arg[3]=="optimized" then
    local fixes=read(arg[1].."/../Anomaly/gamedata/scripts/aaaa_script_fixes_mp.script")
    local patch=assert(fixes:match("local function patch_uicellcontainer_update%b().-\nend\npatch_uicellcontainer_update%(%)"))
    local base=C.Update
    execute(patch,E,"aaaa_script_fixes_mp.script")
    assert(C.Update~=base,"optimized hover method failed to install")
end
execute(raw:match("local function is_row_used%b().-\nend\n")..method(raw,"UICellContainer:FreeRoom"),U,"FreeRoom")
function Cell:FindChildIdByBestCondition() return next(self.childs) end
do
    local native={}
    local rules=setmetatable({utils_ui={UICellContainer=native},IsWeapon=noop,IsOutfit=noop,
        IsHeadgear=noop},{__index=E})
    execute(upstream("GAMMA-Mags-Reloaded-Priler-Fork","scripts/rax_stacking_control.script"),rules,"Priler stacking")
    C.ValidateSimilar=native.ValidateSimilar
    function C:FindSimilar(o,sec)
        if self.priler_stacking then return native.FindSimilar(self,o,sec) end
        if self.stack then return self:GetCell_SEC(sec) end
    end
end
local hd="HD_Inventory_Icons_Framework"
local icon=module("icon")
icon.icon_override={section_exist=function() return false end}
icon.sync_element=E.utils_xml.sync_element
execute(method(upstream(hd,"scripts/aaa_rax_icon_override_mcm.script"),"utils_ui.UICellItem:Set"),icon,"HD")
icon.ratio=ratio
icon.clr_list={drag=0}
execute(method(upstream(hd,"scripts/aaa_rax_icon_override_mcm.script"),"utils_ui.UICellContainer:On_Drag"),icon,"HD drag")
function C:On_Scroll() drag_time=drag_time+150 end
local sp=module("zzz_rax_sortingplus_mcm")
local src=upstream(hd,"scripts/zzz_rax_sortingplus_mcm.script")
-- Apply the three engine unlocalizers shipped with #464.
local reducer="464- Inventory Open Lag Reducer - sea-ex"
for name in upstream(reducer,"configs/unlocalizers/unlocalizers.ltx"):gmatch("\n([%w_]+)") do
    src=src:gsub("local "..name.." = ",name.." = ")
end
execute(src,sp,"SortingPlus")
options(sp.on_mcm_load())
execute(upstream("Kos' GRIP v1.6 (GAMMA Remastered Icon Pack)","scripts/seax_sortingplus_opt_sort_by_kind.script"),
    module("seax_sortingplus_opt_sort_by_kind"),"GRIP")
execute(upstream(reducer,"scripts/zzz_ray_sortingplus_mcm.script"),module("lag"),"Lag reducer")
local af=module("antifreeze")
execute(upstream("468- Inventory Antifreeze - Demonized","scripts/demonized_utils_ui_uicellcontainer_optimize_mcm.script"),af,"Antifreeze")
options(af.on_mcm_load())
af.patch()
local function installed_options()
    local name="G.A.M.M.A. MCM values - Rename to keep your personal changes"
    local file="configs/axr_options.ltx"
    local f=io.open(root..name.."/gamedata/"..file,"rb")
    if f then f:close() else name="CUSTOM_"..name end
    return upstream(name,file)
end
for s in installed_options():gmatch("[^\n]+") do
    local k,v=s:match("^%s*([%w_/]+)%s*=%s*(%S+)")
    if k and config[k]~=nil then
        if v=="false" then config[k]=false elseif v=="true" then config[k]=true else config[k]=tonumber(v) end
    end
end
sp.loadsettings()
local function start_sections()
    for _,k in ipairs({"layout","rules","controls","mcm",""}) do
        local name="inventory_sections"..(k=="" and "" or "_"..k)
        local m=module(name)
        execute(upstream(sections,"scripts/"..name..".script"),m,name)
        if k=="mcm" then options(m.on_mcm_load()) end
    end
    E.inventory_sections.on_game_start()
end
if order=="before" then start_sections() end
local layout=addon("inventory_tetris_layout")
addon("inventory_tetris_sort")
local sorting_ini=E.ini_file
local profiles_ini=dofile("tests/ini.lua")
E.ini_file=function(k)
    if k==[[inventory_tetris\containers.ltx]] then
        return profiles_ini(k,{containers={test_case="AA./BBC,field",test_tin="2x1,tiny"},
            policies={tiny="medical,0.5,2,auto"},
            rules={field="kind:i_medical,section:tool,-section:bandage"}})
    end
    if k:match("^inventory_tetris") then return profiles_ini(k) end
    return sorting_ini(k)
end
addon("inventory_tetris_inventory")
addon("inventory_tetris_profiles").init()
addon("inventory_tetris_skin")
addon("inventory_tetris_wrist")
addon("inventory_tetris_geometry")
addon("inventory_tetris_adaptive")
local gear=addon("inventory_tetris_equipment")
addon("inventory_tetris_slots")
addon("inventory_tetris_external")
addon("inventory_tetris_loot")
addon("inventory_tetris_sections")
local function fit(sec)
    local obj=sec and obj(65500,sec)
    gear.load(obj and {id=obj:id(),sec=sec})
end
fit("it_rig_field_mk2")
addon("inventory_tetris_overlays")
addon("inventory_tetris_view")
addon("inventory_tetris_loot_view")
addon("inventory_tetris_kit")
addon("inventory_tetris_ground")
addon("inventory_tetris_controls")
options(addon("inventory_tetris_mcm").on_mcm_load())
local access=addon("inventory_tetris_access")
addon("inventory_tetris_wheel")
addon("inventory_tetris_retrieval")
addon("inventory_tetris_ejection")
addon("inventory_tetris_refunds")
addon("inventory_tetris_reload")
E.itms_manager={actor_on_item_before_use=function(obj,flags) flags.passed=obj:id() end}
addon("zzzz_inventory_tetris_medical").on_game_start()
addon("inventory_tetris_persistence")
addon("inventory_tetris_storage")
addon("inventory_tetris_transfer")
addon("inventory_tetris_diagnostics")
addon("inventory_tetris_cases")
addon("inventory_tetris_cartons")
addon("inventory_tetris_containers")
addon("inventory_tetris_traders")
do
    local source=upstream("Wildkins's Ammo Parts on Hover","scripts/itms_manager.script")
    local native=setmetatable({},{__index=E})
    execute(method(source,"save_state")..method(source,"actor_on_first_update"),native,"GAMMA bolt persistence")
    E.itms_manager.actor_on_item_use=function(obj) return "native",obj end
    E.itms_manager.save_state=native.save_state
    E.itms_manager.actor_on_first_update=native.actor_on_first_update
end
addon("inventory_tetris_bolt_pack")
addon("inventory_tetris_bolts")
addon("inventory_tetris_trade")
addon("inventory_tetris_distribution")
addon("inventory_tetris_pickups")
addon("inventory_tetris_window")
addon("inventory_tetris_tooltip")
addon("inventory_tetris_shortcuts")
addon("inventory_tetris_bulk")
addon("inventory_tetris_selection")
addon("inventory_tetris_actions")
addon("inventory_tetris_pouches")
addon("inventory_tetris_hip")
addon("inventory_tetris_mounts")
addon("inventory_tetris_rigs")
addon("inventory_tetris_packs")
addon("inventory_tetris_release")
addon("inventory_tetris_sources")
addon("inventory_tetris_crafting")
addon("inventory_tetris_service")
addon("inventory_tetris_recovery")
addon("inventory_tetris_rig_loot")
do
    local api=module("item_backpack")
    local file=upstream("G.A.M.M.A. Better Quick Release System","scripts/item_backpack.script")
    execute(method(file,"actor_on_item_use")..method(file,"actor_on_item_take_from_box")..
        method(file,"menu_stash")..method(file,"func_stash"),api,"GAMMA Quick Release")
    if order~="standalone" then
        local priler=upstream("GAMMA-Mags-Reloaded-Priler-Fork","scripts/actor_stash_patch.script")
        execute(method(priler,"item_backpack.actor_on_item_use"),E,"Priler Quick Release")
    end
end
addon("zzzz_inventory_tetris_release")
E.RegisterScriptCallback("actor_on_item_use",E.item_backpack.actor_on_item_use)
E.RegisterScriptCallback("actor_on_item_take_from_box",E.item_backpack.actor_on_item_take_from_box)
local main=addon("inventory_tetris")
do
    local inspect=dofile("tests/native_hover.lua")(E,upstream,method,execute)
    main.on_game_start()
    inspect()
end
main.on_game_start()
if order=="after" then start_sections() end
local gui={mode="inventory",CC={},IsShown=function(self) return self.open end,Show=noop,UpdateItems=noop}
setmetatable(gui,{__index=UI})
gui.CheckItem=function(self,obj) return obj end
execute(method(inv,"UIInventory:Cond_NotQuest"),I,"native quest guard")
local ruck,drops={},{}
function actor:alive() return true end
function actor:iterate_ruck(fn)
    for _,o in ipairs(ruck) do fn(self,o) end
end
function actor:drop_item(o)
    drops[#drops+1]=o:id()
    callbacks.actor_on_item_drop(o)
end
gui.properties={example={index=26,name="other_mod",action={"OtherAction"}},
    custom_19={index=29,name="later_action",action={"OtherAction"}}}
gui.PlaySND,gui.Print,gui.OtherAction=noop,noop,noop
gui.Picker_IsFocused=function() return false end
gui.Picker_Toggle,gui.sort_btn,gui.tg_m1,gui.hover=noop,{},0,{}
local menu=dofile("tests/context_menu.lua")(E,U,gui,window,method,execute,raw,upstream,arg[3]=="optimized")
gui.item_props=menu
E.ui_inventory.GUI=gui
E.game={translate_string=function(k)return k end}
local function bag(id,w,h)
    local cc=setmetatable({owner=gui,ID=id,cell={},grid={},indx_id={},indx_sec={},line={},row_end=0,
        grid_size=41,grid_line=2,cols=math.floor(w/(43*ratio)),st=window(w,h),scroll=window(w,h),
        prof=window(w,h),pad=window(),sort_method="kind",rKind={},hold={},hover={},pd={power=1},
        db={},disable_callback={},cell_vis_offset=20},bag_mt)
    cc.pad:Show(false)
    cc.hold.ico=window()
    cc.hold.ico:Show(false)
    cc.scroll.ox,cc.st.ox=120,120
    cc.scroll.oy,cc.st.oy=220,220
    function cc.scroll:SetScrollPos(p) self.pos=p; cc.st.oy=self.oy-p end
    gui.CC[id]=cc
    return cc
end
local function show() gui.open=true callbacks.GUI_on_show("UIInventory") end
local function hide() gui.open=false callbacks.GUI_on_hide("UIInventory") end
local external=0
function gui:On_CC_DragDrop(id,idx)
    if id=="npc_bag" and self.accept_loot then return self:accept_loot(idx) end
    assert(id=="actor_bag" and idx)
    external=external+1
end
local a=bag("actor_bag",606,430)
-- Keep the physical actor inventory independent from projected UI cells.
local function populate(list)
    ruck={unpack(list)}
    a:Reinit(list)
end
local function remove(id)
    callbacks.actor_on_item_drop(objs[id])
    for i,o in ipairs(ruck) do if o:id()==id then table.remove(ruck,i) break end end
    a:RemoveItem_byID(id)
end
local function check()
    local s=assert(a.inventory_tetris_state)
    assert(s.live and s.board,messages[#messages])
    assert(not a.inv_sections or not a.inv_sections.live)
    if s.options.lines then
        local liner,dividers=unpack(s.grid_layers)
        assert(liner.draw_parent==a.st and dividers.draw_parent==a.st and liner.draw_order<dividers.draw_order)
        for _,w in ipairs(s.wells) do assert(w.draw_parent==liner) end
        for _,w in ipairs(s.lines) do assert(w.draw_parent==dividers) end
    end
    for _,item in ipairs(s.board.items) do
        local ci=item.ci
        assert(rawequal(ci,a.cell[item.index]) and ci.ID==item.ids[1])
        assert(ci.cell.x==ci.hl.x and ci.cell.y==ci.hl.y and ci.cell.w==ci.hl.w and ci.cell.h==ci.hl.h)
        assert(ci.cell.x>=0 and ci.cell.x+ci.cell.w<=a.scroll.w and ci.cell.y+ci.cell.h<=s.height)
        assert(layout.fits(s.board,item,item.x,item.y,item.rotated))
        assert(ci.area.w==item.w and ci.area.h==item.h)
        local c=ci.cell
        for _,w in ipairs(s.wells) do
            if w:IsShown() then
                assert(w.texture==[[ui\inventory_tetris_equipment]] and w.texrect.y1>=768)
                assert(c.x+c.w<=w.x or w.x+w.w<=c.x or c.y+c.h<=w.y or w.y+w.h<=c.y,"vacant grid covers item")
            end
        end
    end
    return s
end
local sample_sections={"rifle","medkit","tool","powder","ammo","note","quest","part","bandage","unknown","mag"}
local function batch(n)
    local list={}
    for i=1,n do list[i]=obj(i,sample_sections[(i-1)%#sample_sections+1]) end
    return list
end
local native_xml
local function panel(src,name)
    local x,y,w,h=src:match("<"..name..' x="([%-0-9.]+)" y="([%-0-9.]+)" width="([%d.]+)" height="([%d.]+)"')
    assert(h,name)
    local win=window(tonumber(w),tonumber(h))
    win.x,win.y,win.layout=tonumber(x),tonumber(y),true
    return win
end
local function manual(name,tag,n,source)
    local xml=assert((source or native_xml):match("<"..tag.." .-</"..tag..">"))
    local prof=panel(xml,tag)
    local container=bag(name,prof.w,prof.h)
    container.manual,container.disable_scroll,container.prof=true,true,prof
    container:Scroll_Reinit(false)
    for i=1,n do
        container.cell[i]={cell=panel(xml,"cell_"..i),hl=window(),ico=window(),shadow=window(),bar=window()}
    end
    return container
end
if arg[4]=="opening" then
    return dofile("tests/opening.lua")({
        E=E,a=a,gui=gui,config=config,callbacks=callbacks,obj=obj,batch=batch,
        panel=panel,manual=manual,upstream=upstream,window=window,read=read,
        populate=populate,show=show,hide=hide,check=check,
    })
end
if arg[4]=="performance" then
    return dofile("tests/performance.lua")({
        E=E,a=a,W=W,actor=actor,callbacks=callbacks,objs=objs,obj=obj,batch=batch,
        populate=populate,show=show,hide=hide,check=check,remove=remove,
        add=function(o) ruck[#ruck+1]=o; a:AddItem(o) end,
        advance=function(ms) tick=tick+ms end
    })
end
for _,n in ipairs({0,1,199,200,500,1000}) do
    local started=os.clock()
    populate(batch(n))
    show()
    local count=0
    repeat
        a:Update()
        count=count+1
        assert(count<200)
        if a.sorter then assert(not a.inventory_tetris_state.board) end
    until not a.sorter
    local s=a.inventory_tetris_state
    if s.review then
        assert(s.live and s.board and s.status:IsShown() and #s.review.drop>0)
    else
    check()
    -- Include each compartment border and its interior row and column lines.
    local budget=95-(18+9+2)
    for _,part in ipairs(s.board.profile.parts) do budget=budget+part.w+part.h+2 end
    assert(#s.board.items==n and #s.lines<budget)
    assert(s.targets.rig.title.text=="TACTICAL RIG" and s.targets.bag.title.text=="BACKPACK")
    assert(s.board.rig.rows==3 and s.board.rows==9)
    assert(n<1000)
    end
    local row=a.row_end
    a:Scroll_SetPos(100000,true)
    a:Update()
    assert(row==a.row_end)
    if n>=500 and arg[4]=="bench" then
        print(("BENCH initial %d items through scroll, %d updates in %.1f ms"):format(n,count,1000*(os.clock()-started)))
    end
    hide()
    for _,ci in ipairs(a.cell) do
        if ci.ID then
            assert(ci.cell.y==43*(ci.area.y-1)+2)
            assert(ci.cell.x==41*ratio*(ci.area.x-1)+ci.area.x*2)
        end
    end
    print(("PASS %d objects, %d frames"):format(n,count))
end

local function key(k,down) gui:OnKeyboard(k,down and 1 or 2) end
local function hover(x,y,rig)
    local s=assert(a.inventory_tetris_state)
    local p=s.panes[rig or false]
    mouse_x=a.st.ox+p.left+(x-0.5)*p.dx
    local offset=p.top+(y-0.5)*p.dy
    if offset<a.scroll_pos or offset>=a.scroll_pos+a.scroll.h then
        a:Scroll_SetPos(math.max(0,offset-a.scroll.h/2),true)
    end
    mouse_y=a.st.oy+offset
    assert(mouse_y>=a.scroll.oy and mouse_y<a.scroll.oy+a.scroll.h,"test cursor outside viewport")
    active_bag=a
    local item=(layout.destination(s.board,rig).cells[y] or {})[x]
    a:Update()
    assert(a.hover.idx==(item and item.ci and item.index or false),"native hover and grid disagree")
end
local function start(x,y,rig)
    hover(x,y,rig)
    key(1,true)
    assert(a.inventory_tetris_state.drag)
end
local function release(x,y,valid,rig)
    hover(x,y,rig)
    a:Update()
    assert(a.inventory_tetris_state.last_preview and a.inventory_tetris_state.last_preview.ok==valid)
    key(1,false)
    assert(not a.hold.idx and not gui.item_in_hold and not a.hold.ico:IsShown())
    assert(not a.inventory_tetris_state.drag and not a.inventory_tetris_state.preview[1].shown)
end
dofile("tests/ammo_merge.lua")({E=E,a=a,objs=objs,obj=obj,params=case_params,upstream=upstream,execute=execute,
    load=callbacks.load_state,save=callbacks.save_state,populate=populate,show=show,hide=hide,check=check,
    start=start,hover=hover,release=release,key=key})
-- Continue the legacy stacking fixture. This scenario uses grouped medkits.
callbacks.load_state({inventory_tetris={version=4}})
fit("it_rig_field_mk2")
a.stack=true
local function small()return {obj(1,"rifle"),obj(2,"medkit"),obj(3,"medkit")}end
populate(small())
a.line[1]=window()
show()
a:Update()
local s=check()
assert(#s.board.items==2 and not a.line[1]:IsShown())
local function lookup(id) return s.board.by_index[a.indx_id[id]] end
local function right_click(o,suppressed)
    local it=assert(lookup(o:id()))
    assert(it.ids[1]==o:id())
    hover(it.x,it.y,layout.location(it))
    key(2,true)
    assert(not menu:IsShown(),"properties opened on press")
    key(2,false)
    if suppressed then return menu:IsShown() and menu.entries end
    assert(menu:IsShown() and menu.entries.other_mod.params[1]==o:id(),"missing native menu for "..it.sec)
    assert(menu.entries.later_action and gui.properties.it_open.index>gui.properties.custom_19.index)
    return menu.entries
end
do
    local first,second=s.board.items[1],s.board.items[2]
    hover(first.x,first.y)
    hover(second.x,second.y)
    assert(not first.ci:IsCursorOverWindow() and second.ci:IsCursorOverWindow())
    -- If the UI reuses a pooled index between frames, reject the stale
    -- mapping without dispatching the unsupported equality operator.
    a.cell[second.index]=first.ci
    assert(not E.inventory_tetris_view.hit(a,s) and s.dirty)
    a.cell[second.index]=second.ci
    a:Update()
    check()
    print("PASS Luabind hover across distinct cells and stale cell replacement")
end
local gun,med=lookup(1),lookup(2)
assert(gun.w==5 and gun.h==2 and #med.ids==2)
local native=gun.ci.area
gun.ci.ico_scope=window(17,12)
gun.ci.ico_scope.x,gun.ci.ico_scope.y=10,12
gun.ci.bar=window(75,3)
gun.ci.cnt=window(16,12)
gun.ci.cnt.x=114
start(gun.x,gun.y)
release(6,3,true)
assert(gun.x==6 and gun.y==3 and gun.ci.area==native and not gun.rotated)
start(6,3)
release(7,3,true)
assert(gun.x==7)
start(7,3)
key(19,true)
key(19,true)
key(19,false)
release(8,1,true)
assert(gun.rotated and gun.x==7 and gun.y==1 and gun.ci.cell.h>gun.ci.cell.w)
assert(gun.ci.ico:GetHeading()~=0)
assert(gun.ci.ico_scope:GetHeading()==gun.ci.ico:GetHeading())
assert(gun.ci.cnt.x+gun.ci.cnt.w<=gun.ci.cell.w and gun.ci.bar.w<=gun.ci.cell.w)
assert(a.hold.ico:GetHeading()==0)
a:Scroll_SetPos(75,true)
start(med.x,med.y)
release(7,4,false)
assert(med.x~=7 or med.y~=4)
start(7,5)
release(s.board.cols,4,false)
assert(gun.x==7 and gun.y==1)
start(med.x,med.y)
release(8,7,true)
assert(external==0 and clicks==0)
start(8,7)
key(1,false)
assert(clicks==1)
start(8,7)
active_bag=nil
a.hover.idx=false
key(1,false)
assert(external==1)
start(8,7)
gui.holding_ctrl=true
hover(7,5)
key(1,false)
gui.holding_ctrl=false
assert(external==2)
print("PASS native HD drag, nudge, rotate, preview, bounds, collisions, click and external drops")
local data={}
callbacks.save_state(data)
assert(data.inventory_tetris.items[1].rotated and data.inventory_tetris.items[3].x==8)
hide()
assert(gun.ci.ico:GetHeading()==0 and a.line[1]:IsShown())
assert(gun.ci.ico_scope:GetHeading()==0 and gun.ci.ico_scope.x==10 and gun.ci.ico_scope.y==12)
assert(gun.ci.cnt.x==114 and gun.ci.bar.w==75)
callbacks.load_state(data)
populate(small())
show()
a:Update()
s=check()
assert(lookup(1).rotated and lookup(1).y==1 and lookup(1).x==7)
remove(2)
a:Update()
assert(lookup(3).x==8 and lookup(3).y==7)
gui.possible_kind={medical=true}
a:Reinit({objs[3]})
a:Update()
assert(s.board and s.partial and not (a.inv_sections and a.inv_sections.live))
gui.possible_kind={s_all=true}
populate(small())
a:Update()
assert(lookup(1).rotated and lookup(3).x==8)
local refreshed=lookup(1).ci
assert(refreshed:Set(objs[1],refreshed.area))
a:Update()
assert(lookup(1).rotated and refreshed.ico:GetHeading()~=0)
a.scroll.h=160
a:Update()
a:Scroll_SetPos(s.panes[false].top+100,true)
hover(7,5)
assert(a:IsCellVisible(refreshed))
do
    local step=a.grid_size+a.grid_line
    assert((refreshed.area.y-1+refreshed.area.h)*step < a.scroll_pos-step)
    local info={calls=0}
    function info:Update(o,section)
        self.calls=self.calls+1
        self.obj,self.sec=o,section
    end
    -- Force a cold hover while the item's original rows are offscreen.
    -- A hidden pass must clear the old focus without showing a tooltip.
    assert(not a:Update(info,false,true))
    assert(not a.hover.idx and info.calls==0)
    assert(a:Update(info,false) and a.hover.idx==refreshed.indx)
    assert(info.calls==1 and info.obj:id()==refreshed.ID and info.sec==refreshed.section)
    assert(not a:Update(info,false,true))
    assert(a:Update(info,true) and info.calls==2 and not info.obj)
    assert(a:Update(info,false) and info.calls==3 and info.obj:id()==refreshed.ID)
    print("PASS scrolled hover, tooltip identity, hidden and suppressed tooltip passes")
end
active_bag=nil
assert(not a:IsCellVisible(refreshed))
a.scroll.h=430
a:Update()
a:Scroll_SetPos(75,true)
start(7,5)
release(12,5,true)
assert(lookup(1).x==12 and lookup(1).y==1)
key(8,true);key(14,true);key(14,false);key(8,false)
assert(not lookup(1).rotated and a.scroll.pos==0)
check()
local previous_clicks,previous_transfers=clicks,external
start(lookup(1).x,lookup(1).y)
hover(7,3)
a:Update()
assert(a.hold.ico:IsShown())
populate(small())
a:Update()
check()
hover(lookup(2).x,lookup(2).y)
key(1,false)
assert(not gui.item_in_hold and not a.hold.idx and not s.drag and not a.scroll_pause)
assert(previous_clicks==clicks and previous_transfers==external)
start(lookup(1).x,lookup(1).y)
release(7,3,true)
assert(lookup(1).x==7 and lookup(1).y==3)
hide()
print("PASS save/load, stack promotion, filters, live refresh, tall icons, scrolled placement and repack")
print("PASS reset during drag, suppressed stale click and subsequent move")

-- A single missing native cell used to leave tooltips live while swallowing
-- every mouse event on the actor bag, even for an unrelated loose rifle.
do
    local function partial_input()
        local previous={}
        callbacks.save_state(previous)
        local rifle,case,med,hidden=obj(61,"rifle"),obj(62,"it_case_medical"),obj(63,"medkit"),obj(64,"part")
        local parse=gui.ParseInventory
        -- No legacy placements, migrations or old save data. Start with
        -- an ordinary complete All view and interrupt a live refresh.
        callbacks.load_state({})
        fit("it_rig_field_mk2")
        populate({rifle,case,med,hidden})
        show()
        a:Update()
        assert(not s.partial)
        start(lookup(64).x,lookup(64).y)
        release(10,3,true)
        start(lookup(63).x,lookup(63).y)
        release(1,1,true,true)
        gui.ParseInventory=function() return {rifle,case,med} end
        a:RemoveItem_byID(64)
        a:Update();a:Update()
        assert(s.incomplete and s.partial and lookup(63).rig and not lookup(64))
        right_click(rifle)
        menu:OnHide()
        right_click(med)
        menu:OnHide()
        assert(right_click(case).st_it_open)
        menu:OnHide()
        local audit=E.inventory_tetris_diagnostics.report()
        assert(table.concat(audit,"\n"):find("missing native cell #64 part",1,true))
        -- Use GAMMA's actual equipment drop branch with a fake slot and
        -- record the exact engine call, including the destination index.
        local native,received=gui.On_CC_DragDrop,nil
        local env=setmetatable({UIInventory={},IsArtefact=noop,SYS_GetParam=function() return 2 end,
            itms_manager={play_item_sound=noop},db={actor={move_to_slot=function(_,o,slot)
                assert(not received and slot==3)
                received=o
            end}}},{__index=E})
        execute(method(inv,"UIInventory:On_CC_DragDrop"),env,"native rifle equip")
        local target=setmetatable({slot_cell={[3]={3}},Cond_Equip=function() return true end,
            trash={IsShown=noop},On_Item_Update=noop,CC={actor_bag=a,
            actor_equ={GetCell_Focused=function() return "actor_equ",3 end}}},{__index=gui})
        function gui:On_CC_DragDrop(...) env.UIInventory.On_CC_DragDrop(target,...) end
        local it=lookup(61)
        start(it.x,it.y)
        tick=tick+450
        active_bag=nil
        a:Update()
        key(1,false)
        assert(received==rifle and not s.drag and not a.hold.idx and not gui.item_in_hold)
        gui.On_CC_DragDrop=native
        a:Update()
        start(1,1,true)
        tick=tick+450
        release(10,3,false)
        assert(lookup(63).rig)
        start(1,1,true)
        tick=tick+450
        release(11,3,true)
        assert(lookup(63).x==11 and not lookup(63).rig and s.incomplete)
        -- A real ownership change must still invalidate the gesture.
        local old=external
        start(11,3)
        local parent=med.parent
        med.parent=noop
        active_bag=nil
        key(1,false)
        assert(external==old and not s.drag and not a.hold.idx and not gui.item_in_hold)
        med.parent=parent
        a:Update()
        right_click(rifle)
        menu:OnHide()
        local state={}
        callbacks.save_state(state)
        assert(state.inventory_tetris.items[64].x==10 and state.inventory_tetris.items[63].x==11)
        assert(not E.inventory_tetris_packs.contents(s))
        -- Both UI and ruck can omit an actor-owned item while it is
        -- resolving. Keep its saved footprint and reject duplicate IDs.
        table.remove(ruck)
        tick=tick+450
        a:Update()
        assert(s.incomplete and s.board.cells[3][10].ids[1]==64)
        right_click(med)
        menu:OnHide()
        ruck[#ruck+1]=med
        assert(not right_click(med,true))
        ruck[#ruck]=hidden
        gui.ParseInventory=parse
        a:Reinit(ruck)
        a:Update()
        assert(not s.partial and lookup(64).x==10 and lookup(63).x==11)
        hide()
        callbacks.load_state(previous)
        print("PASS missing native cell, rifle and rig menus, case actions, native equipment handoff and slow drag across retries")
    end
    partial_input()
end

-- Use OWC's live rectangle calculation with a fake model. Matrix math
-- and the engine's object renderer still require an in-game check.
local owc=module("owc_3d_inventory_icons")
local owc_source=upstream("Obriens Weapon Component System - 3DSS","scripts/owc_3d_inventory_icons.script")
owc.sizing={max_grow=1,fill_w=1,fill_h=1}
owc.seen={}
owc.look=function() return {scale=1,slot_scale=1} end
owc.apply_look=function(st,sec,fit,heading) st.model_heading=heading end
execute(method(owc_source,"static_size")..method(owc_source,"is_slot")
    ..method(owc_source,"place_rect")..method(owc_source,"frame"),owc,"OWC framing")
populate(small())
show()
a:Update()
local model_item=lookup(1)
local mc=model_item.ci
local old_update=mc.Update
mc.owc_3d_on=true
local model=window()
function mc:Update(obj)
    if obj then owc.frame(self,model,obj) end
    return old_update(self,obj)
end
start(model_item.x,model_item.y)
a.owc_3d_drag_id,a.owc_3d_drag=1,window()
key(19,true)
key(19,false)
release(8,1,true)
assert(model.model_heading==-math.pi/2 and model.h>model.w)
assert(a.owc_3d_drag.model_heading==model.model_heading and a.owc_3d_drag.h>a.owc_3d_drag.w)
a.owc_3d_drag_id,a.owc_3d_drag=nil,nil
hide()
assert(model.model_heading==0 and model.w>model.h)
mc.Update,mc.owc_3d_on=old_update,nil
print("PASS OWC frame size, drag heading and restored model geometry")
if order~="standalone" then
    gui.mode,gui.npc_is_box,gui.npc_id="loot",false,777
    local stash=bag("npc_bag",342,600)
    local hidden=true
    E.zzzz_loot_searching={is_item_hidden=function(owner,id) assert(owner==777 and id==11) return hidden end}
    stash:Reinit({obj(11,"rifle")})
    populate(small())
    show()
    stash:Update();a:Update()
    check()
    assert(not stash.inv_sections or not stash.inv_sections.live)
    hidden=false
    stash:Update()
    assert(stash.inv_sections and stash.inv_sections.live and stash.inv_sections.height,messages[#messages])
    hide()
    E.zzzz_loot_searching=nil
    gui.npc_is_box=true
    show()
    stash:Update();a:Update()
    check()
    assert(stash.inv_sections.live and stash.inv_sections.height and not stash.inventory_tetris_state)
    hide()
    a.prof:Show(false)
    stash.prof:Show(false)
    gui.mode="trade"
    local trade=bag("actor_trade_bag",370,430)
    local vendor=bag("npc_trade_bag",342,600)
    trade:Reinit(small());vendor:Reinit({obj(15,"note")})
    show()
    trade:Update();vendor:Update()
    assert(not trade.inv_sections.live and vendor.inv_sections.live)
    assert(trade.inventory_tetris_state.board and trade.inventory_tetris_state.partial and not vendor.inventory_tetris_state)
    hide()
    a.prof:Show(true); trade.prof:Show(false); vendor.prof:Show(false)
    print("PASS Inventory Sections "..order.." Inventory Tetris, stash and both trader panels")
end
gui.mode="inventory"
config["inventory_tetris/support/enabled"]=false
populate(small())
show()
a:Update()
assert(not s.live)
if order~="standalone" then assert(a.inv_sections.live) end
hide()
config["inventory_tetris/support/enabled"]=true
populate(small())
show()
a:Update()
s=check()
local ci=lookup(1).ci
ci.hl.fault=true
s.dirty=true
a:Update()
assert(not s.live and not s.height and ci.cell.y==43*(ci.area.y-1)+2)
hide()
show()
a:Update()
check()
hide()
print("PASS disable, injected UI failure fallback and retry")

-- Exercise the access policy with the local selectors and real callback
-- signatures. Simulated objects let us assert which exact ID was consumed.
local priler="GAMMA-Mags-Reloaded-Priler-Fork"
local magSource=upstream(priler,"scripts/magazines.script")
local binderSource=upstream(priler,"scripts/magazine_binder.script")
local mb=E.magazine_binder
setmetatable(mb,{__index=E})
mb.carried_mags=carried
mb.mags_storage={[20]={section="mag",loaded={"ammo","ammo"}},
    [21]={section="mag",loaded={"ammo","ammo","ammo"}},[22]={section="mag",loaded={"ammo"}}}
local room=true
mb.room_in_pouch=function() return room end
mb.is_supported_weapon=function(w) return w:section()=="rifle" end
E.copy_table=function(out,src) for k,v in pairs(src) do out[k]=v end end
execute(method(binderSource,"toggle_carried_mag")..method(binderSource,"get_carried_mags")
    ..method(binderSource,"is_carried_mag"),mb,"Priler loadout")

local mags=module("magazines")
local reload_id,box_id,one_box
local playing,instant,rounds=false,true,0
mags.get_carried_mags=mb.get_carried_mags
mags.is_compatible=function(_,sec) return sec=="mag" end
mags.stack={peek=function(t) return t[#t] end}
mags.print_dbg=noop
mags.get_config=function(k) if k=="load_behavior" then return instant and 1 or 0 end return false end
mags.get_mag_data=function(id) return mb.mags_storage[id] end
mags.get_magazine_caliber=function() return {"ammo"} end
mags.is_magazine=function(obj) return mb.is_magazine(obj:section()) end
mags.action_in_progress=function() return playing end
mags.is_loading_mag=function() return playing end
mags.get_mag_time=function()return 0 end
mags.action_start_magload=function()playing=true end
mags.begin_round_loop=noop
mags.load_magazine=function()rounds=rounds+1 return false end
mags.is_jammed_weapon=function() return false end
mags.actor_on_weapon_reload=function(_,wpn)
    local chosen=mags.find_magazine(wpn)
    reload_id=chosen and chosen:id()
end
mags.fast_load_magazine=function(_,ammo,one) box_id,one_box=ammo:id(),one end
mags.do_interrupt=function() playing=false end
mags.find_next_box=function() return objs[51] end
E.invert_table=function(t) local r={} for i,v in ipairs(t) do r[v]=i end return r end
execute(method(magSource,"find_magazine")..method(magSource,"begin_mag_load"),mags,"Priler magazine selection")

local active_weapon=obj(40,"rifle")
local loose_weapon=obj(41,"shotgun")
for _,wpn in ipairs({active_weapon,loose_weapon}) do
    wpn.get_ammo_type=function() return 0 end
    wpn.weapon_in_grenade_mode=function() return false end
    wpn.get_state=function() return 0 end
end
E.IsWeapon=function(w) return w==objs[40] or w==objs[41] end
E.utils_item={get_ammo=function()return {"ammo","other_ammo"} end}
E.key_bindings={kWPN_RELOAD=12}
actor.active_item=function() return active_weapon end
actor.active_slot=function() return 2 end
local loose_count=0
actor.reload_weapon=function() loose_count=loose_count+1 end
local okr=module("ammo_check_onekey_mcm")
okr.weapon_is_jammed=function() return false end
okr.mags_supported=mb.is_supported_weapon
execute(method(upstream("Ammo Check - Priler","scripts/ammo_check_onekey_mcm.script"),"try_reload_weapon"),
    okr,"One-Key reload")
okr.try_switch_to_ammo_type=function() return true end
local tabs={meds={GetItemTable=function()return {{sec="medkit"},{sec="bandage"}} end}}
local classes={QMagazineWheelOption={CanLoadInActiveWeapon=function()return true end},
    QAmmoWheelOption={LoadInActiveWeapon=function() loose_count=loose_count+1 end}}
E.haru_quick_action_wheel_mcm={TAB_MANAGER={classes=classes,dynamic_tab_handlers=tabs}}
local ammo_menu={OnAmmo=function()loose_count=loose_count+1 end,SwitchNextAmmo=function()loose_count=loose_count+1 end,
    avail={true,true},ammo_max=2,Close=noop}
E.mags_patches={UIWheelAmmoWuut=ammo_menu}
local timer,consumed
E.CreateTimeEvent=function(group,name,time,fn) if group=="inventory_tetris" then timer=fn end end
local function use(o)
    local flags={ret_value=true}
    E.itms_manager.actor_on_item_before_use(o,flags)
    return flags
end
E.CInventory__eat=function(o)return use(o).ret_value end
actor.eat=function(_,o)consumed=o:id() end
local function quick(it)
    key(9,true)
    start(it.x,it.y,layout.location(it))
    key(1,false)
    key(9,false)
    a:Update()
end

callbacks.load_state({inventory_tetris={version=1,items={[2]={sec="medkit",w=1,h=1,x=2,y=2,manual=true}}}})
fit("it_rig_field_mk2")
E.actor_stash_patch={add_condition=function(fn) E.keep_in_ruck=fn end}
E.mag_pouches={precond_install=function()return true end,install_pouch=function()return true end}
E.item_parts={menu_disassembly=function()return true end,disassembly_item=function()return true end}
UI.Action_Donate=function()return true end
UI.LMode_TakeAll=function(self) if self.test_take_all then return self:test_take_all() end return true end
E.ui_inventory.start=function(mode,obj) return mode,obj end
E.ui_hud_dotmarks={
    get_args_for_valid_objects=function(id) return id end,
    deploy_backpack=function(id)return id end,
    pick_up_backpack=function(id)return id end,
    remove_placed_backpack=function(id)return id end,
    take_all_from_box=function(id)
        local box=assert(objs[id])
        box:iterate_inventory_box(function(_,o) box:transfer_item(o,actor) end)
    end
}
do
    local dots=E.ui_hud_dotmarks
    local file=io.open(root.."452- Interaction Dot Marks - Catspaw/gamedata/scripts/ui_hud_dotmarks.script","rb")
    if file then
        local src=file:read("*a"):gsub("\r","")
        file:close()
        setmetatable(dots,{__index=E})
        dots.get_game_object=function(id) return objs[id] end
        dots.nameid,dots.vl,dots.is_body_claimed,dots.get_mark=noop,noop,noop,noop
        dots.utils_obj={play_sound=noop}
        dots.iterate_any_inventory=function(box,fn) box:iterate_inventory_box(fn) end
        dots.try_init_search_anim=function(id,mark,fn)
            if dots.delay then dots.resume=function() return fn(id,mark,true) end; return true end
        end
        execute(method(src,"take_all_from_box"),dots,"Interaction Dot Marks")
    end
end
callbacks.actor_on_first_update()
callbacks.actor_on_first_update()
assert(use(objs[2]).passed==2)
local supplies={obj(2,"medkit"),obj(3,"medkit"),obj(10,"bandage"),obj(20,"mag"),
    obj(21,"mag"),obj(50,"ammo"),obj(55,"tool"),obj(1,"rifle")}
populate(supplies)
show()
a:Update()
s=check()
assert(lookup(2).x==2 and lookup(2).y==2 and not lookup(2).rig)
assert(lookup(20)~=lookup(21))
assert(use(objs[10]).passed==10)
local clicked,transfers=clicks,external
start(2,2)
release(2,2,true,true)
assert(lookup(2).rig and access.in_rig(objs[3]) and s.board.rig.used==1)
local first=lookup(10)
start(first.x,first.y)
release(2,2,false,true)
assert(not lookup(10).rig and lookup(2).rig)
start(2,2,true)
release(2,2,true,false)
assert(not lookup(2).rig and s.board.rig.used==0)
quick(lookup(2))
assert(lookup(2).rig and lookup(2).x==1)
do
    local q=E.inventory_tetris_profiles.quick_config()
    q.rig_modifier=2
    local it=lookup(2)
    key(8,true);start(it.x,it.y,true);key(1,false);key(8,false)
    a:Update()
    assert(not lookup(2).rig)
    q.rig_modifier=1
    quick(lookup(2))
    assert(lookup(2).rig)
    print("PASS remapped Ctrl-click rig transfer and original Shift-click return")
end
local large=lookup(1)
start(large.x,large.y)
key(19,true) key(19,false)
release(5,1,false,true)
assert(not large.rig and not large.rotated)
start(large.x,large.y)
release(4,1,false,true)
assert(not large.rig and s.board.rig.used==1)
assert(not large.rig)
room=false
quick(lookup(20))
assert(not lookup(20).rig and not carried[20])
room=true
quick(lookup(20))
assert(carried[20] and lookup(20).rig)
mb.toggle_carried_mag(20)
lookup(20).ci:Update(objs[20])
a:Update()
assert(lookup(20).rig and access.ready_mag(objs[20]))
mb.toggle_carried_mag(20)
lookup(20).ci:Update(objs[20])
a:Update()
assert(lookup(20).rig)
quick(lookup(20))
assert(not carried[20] and not lookup(20).rig)
quick(lookup(20))
assert(clicks==clicked and external==transfers)
key(8,true) key(14,true) key(14,false) key(8,false)
assert(lookup(2).rig and lookup(20).rig and not lookup(21).rig)
local save={}
callbacks.save_state(save)
assert(save.inventory_tetris.version==4 and save.inventory_tetris.items[3].rig and save.inventory_tetris.rig_rows==3)
hide()
assert(not s.bands[1]:IsShown() and not s.slot_pool.grid_bag.bg:IsShown())
callbacks.load_state(save)
supplies[#supplies+1]=obj(4,"medkit")
populate(supplies)
show()
a:Update()
check()
assert(lookup(2).rig and lookup(20).rig and not lookup(4).rig)
assert(not rawequal(lookup(2).ci,lookup(4).ci))
hide()
print("PASS v1 migration, two-way drag, rotation boundary, Shift-click, pouch checks and stack separation")

assert(use(objs[2]).passed==2 and use(objs[55]).passed==55)
local denied=use(objs[10])
assert(not denied.ret_value and not denied.passed)
assert(not use(objs[4]).ret_value and timer and not consumed)
timer()
assert(consumed==2 or consumed==3)
local chosen=consumed
consumed=nil
assert(not use(objs[4]).ret_value)
callbacks.actor_on_item_drop(objs[chosen])
timer()
assert(not consumed,"stale queued medicine")
callbacks.load_state(save)
local list=tabs.meds:GetItemTable()
assert(#list==1 and list[1].sec=="medkit" and access.in_rig(list[1].obj))
assert(not classes.QMagazineWheelOption:CanLoadInActiveWeapon(objs[21]))
assert(classes.QMagazineWheelOption:CanLoadInActiveWeapon(objs[20]))
carried[21]=mb.mags_storage[21]
assert(mags.find_magazine(active_weapon)==objs[20] and carried[21])
okr.try_reload_weapon()
assert(reload_id==20)
carried[20]=nil
reload_id=nil
okr.try_reload_weapon()
assert(reload_id==20 and carried[20] and mags.find_magazine(active_weapon)==objs[20])
do
    local rounds=mb.mags_storage[20].loaded
    mb.mags_storage[20].loaded={}
    assert(mags.find_magazine(active_weapon)==objs[20],"empty rig mag must beat a loaded backpack mag")
    reload_id=nil
    okr.try_reload_weapon()
    assert(reload_id==20 and carried[21],"empty rig mag unavailable to One-Key or binder changed")
    mb.mags_storage[20].loaded=nil
    assert(not mags.find_magazine(active_weapon),"missing round data must not count as an empty magazine")
    mb.mags_storage[20].loaded=rounds
end
carried[21]=nil
assert(not mags.begin_mag_load(objs[20],objs[50]))
print("PASS quick-use denial and redirection, wheel, magazine selection and One-Key reload")

active_weapon=loose_weapon
local function reload()
    local flags={ret_value=true}
    callbacks.on_before_key_press(19,12,false,flags)
    return flags.ret_value
end
assert(not reload())
okr.try_reload_weapon()
ammo_menu:OnAmmo(2)
ammo_menu:SwitchNextAmmo()
classes.QAmmoWheelOption.LoadInActiveWeapon({section="ammo"})
assert(loose_count==0)
E.arti_jamming={get_jammed=function() return true end}
assert(reload())
E.arti_jamming=nil
populate(supplies)
show()
a:Update()
quick(lookup(50))
assert(lookup(50).rig)
hide()
assert(reload())
okr.try_reload_weapon()
assert(loose_count==1 and not okr.try_switch_to_ammo_type(loose_weapon,2))
assert(okr.try_switch_to_ammo_type(loose_weapon,1))
classes.QAmmoWheelOption.LoadInActiveWeapon({section="ammo"})
assert(loose_count==2)
do
    local reserve=obj(566,"ammo")
    ruck[#ruck+1]=reserve
    assert(reload())
    config["inventory_tetris/access/strict_loose"]=true
    access.options()
    assert(not reload() and not okr.try_switch_to_ammo_type(loose_weapon,1))
    classes.QAmmoWheelOption.LoadInActiveWeapon({section="ammo"})
    okr.try_reload_weapon()
    assert(loose_count==2)
    reserve.ammo_get_count=function() return 0 end
    assert(reload())
    ruck[#ruck]=obj(567,"other_ammo")
    assert(not reload() and okr.try_switch_to_ammo_type(loose_weapon,1))
    classes.QAmmoWheelOption.LoadInActiveWeapon({section="ammo"})
    assert(loose_count==3,"wheel must check only the requested caliber")
    table.remove(ruck)
    config["inventory_tetris/access/strict_loose"]=false
    access.options()
    assert(reload())
    print("PASS optional loose-round guard, duplicate boxes, empty reserves and selected ammo type")
end
obj(51,"ammo")
assert(mags.begin_mag_load(objs[20],objs[51]) and box_id==50 and one_box)
assert(mags.find_next_box("ammo",50)==objs[51],"fast mode leaked into native box search")
assert(not mags.begin_mag_load(objs[21],objs[51]))
instant=false
assert(mags.begin_mag_load(objs[20],objs[51]) and playing)
assert(not mags.load_magazine(objs[20]) and rounds==1)
assert(not mags.find_next_box("ammo",50),"continued with a backpack box")
mags.do_interrupt()
assert(mags.begin_mag_load(objs[20],objs[51]) and playing)
carried[22]=mb.mags_storage[22]
assert(access.ready_mag(obj(22,"mag")) and access.in_rig(objs[22]))
callbacks.actor_on_item_drop(objs[50])
assert(not reload() and mags.load_magazine(objs[20]) and not playing and rounds==1)
callbacks.server_entity_on_unregister({id=22})
assert(not access.in_rig(objs[22]))
print("PASS loose-ammo gate, jam exemption, ammo wheel, field loading, retained mag and removal")
print("PASS stale medicine cancellation, loadout refresh and animated load interruption")
config["inventory_tetris/access/medicine"]=false
callbacks.on_option_change()
assert(use(objs[10]).passed==10 and not reload())
config["inventory_tetris/support/enabled"]=false
callbacks.on_option_change()
assert(reload() and use(objs[10]).passed==10)
print("PASS independent restriction controls and master disable")

-- Physical R may arrive at Priler's input handler before the UI gets it.
-- Exercise both by-value registrations with the real key-down/release code.
config["inventory_tetris/support/enabled"],config["inventory_tetris/access/medicine"]=true,true
callbacks.on_option_change()
callbacks.load_state({})
local keyCode=upstream("Ammo Check - Priler","scripts/ammo_check_onekey_mcm.script")
execute(method(keyCode,"is_reload_key")..method(keyCode,"on_before_key_press")
    ..method(keyCode,"on_key_release"),okr,"One-Key input")
execute(method(magSource,"on_key_press"),mags,"Priler input")
local taps,triggered=0,0
okr.enabled,okr.mcm_key_reload,okr.mcm_doubletap_behavior=true,19,"none"
okr.okr_last_press_t,okr.okr_down_t=0,0
okr.is_ammo_wheel_open=noop
okr.time_global=function()return 500 end
okr.okr_do_single_action=function()taps=taps+1 end
okr.IsItem=function()return false end
E.ui_mcm.get_mod_key=function()return false end
mags.is_supported_weapon=mb.is_supported_weapon
mags.actor_on_weapon_reload=function()triggered=triggered+1 end
active_weapon=objs[40]
addon("zzzz_inventory_tetris_input").on_game_start()
local one_press,mag_press=okr.on_before_key_press,mags.on_key_press
local function physical_press(bind,first)
    local f={ret_value=true}
    if first then callbacks.on_before_key_press(19,bind,false,f) end
    one_press(19,bind,false,f)
    mag_press(19,bind,false,f)
    if not first then callbacks.on_before_key_press(19,bind,false,f) end
    assert(not f.ret_value)
end
local function physical_release()
    callbacks.on_key_release(19)
    okr.on_key_release(19)
end
populate(small())
show()
a:Update()
s=check()
start(lookup(1).x,lookup(1).y)
physical_press(0,false)
assert(s.drag.rotated and okr.okr_down_t==0)
key(19,true)
a:OnKeyboard(19,1)
assert(s.drag.rotated)
physical_release()
key(19,false)
key(19,true)
physical_press(12,true)
assert(not s.drag.rotated and s.r_down)
physical_release()
physical_press(0,true)
release(9,1,true)
physical_release()
assert(lookup(1).rotated and triggered==0 and taps==0)
hide()
physical_press(0,false)
physical_release()
assert(taps==1 and triggered==0)
mag_press(19,12,false,{ret_value=true})
assert(triggered==1)
print("PASS physical R rotates once in either callback order, no delayed reload, normal reload outside drag")

for sec,n in pairs({jacket_base=1,sunrise_base=2,medium_trenchcoat_base=3,skat_base=4,custom_outfit=5}) do
    equipment(7,sec)
    local rr,br,pk=gear.current()
    assert(rr==0 and pk==n and br==9,sec)
end
equipment(7,"custom_outfit")
for sec,n in pairs({itm_backpack=4,equ_small_pack=6,equ_small_military_pack=8,equ_military_pack=9,
                    equ_tourist_pack=12,custom_pack=1}) do
    equipment(13,sec)
    local rr,br,pk=gear.current()
    assert(rr==0 and pk==5 and br==n,sec)
end
print("PASS native GAMMA backpack ratings, outfit pouch profiles and explicit row overrides")

equipment(7,"medium_trenchcoat_base")
equipment(13,"equ_military_pack")
callbacks.load_state({inventory_tetris={version=2,cols=18,items={
    [2]={sec="medkit",x=2,y=3,w=1,h=1,manual=true,rig=true},
    [1]={sec="rifle",x=5,y=8,w=5,h=2,manual=true}
}}})
fit("it_rig_field_mk2")
populate(small())
show()
a:Update()
s=check()
assert(lookup(2).rig and lookup(2).y==3 and lookup(1).y==8)
equipment(7,"jacket_base")
assert(access.in_rig(objs[2]))
a:Update()
assert(s.board.pockets.cols==1 and lookup(2).y==3)
fit("it_rig_hunter")
assert(not access.in_rig(objs[2]))
a:Update()
assert(lookup(2).rig and lookup(2).y==1 and lookup(1).y==8)
equipment(13,"equ_small_pack")
a:Update()
assert(s.board.rows==6 and lookup(1).y<=5 and not lookup(1).excess)
start(lookup(2).x,lookup(2).y,true)
equipment(7,nil)
fit(nil)
a:Update()
key(1,false)
assert(not s.drag and not gui.item_in_hold and s.board.rig.rows==0)
assert(not lookup(2).rig and not access.in_rig(objs[2]))
equipment(13,"custom_pack")
ruck={objs[1],objs[2],objs[3]}
a:Update()
assert(s.live and s.board and s.review and #s.review.drop==1 and s.review.drop[1]==1)
assert(s.status:IsShown() and s.tags[a.cell[a.indx_id[1]].cell]:IsShown() and #drops==0)
equipment(13,"equ_tourist_pack")
a:Update()
check()
assert(s.board.count==3 and not s.review and not s.status:IsShown())
hide()
assert(#drops==0)
print("PASS v2 migration, resizing, mid-drag removal and cancelled ground drop after re-equipping")

local pouches=mb.get_loadout_slots
mb.get_loadout_slots=nil
kinds.test_outfit="o_heavy"
equipment(7,"test_outfit")
equipment(13,"unknown_pack")
local rr,br,pk=gear.current()
assert(rr==0 and pk==4 and br==6)
mb.get_loadout_slots=pouches
equipment(7,nil)
equipment(13,nil)

-- Do not act on partial snapshots, dead actors, stale rucks or a cancelled drag.
local function full()
    callbacks.load_state({})
    ruck={obj(111,"ammo"),obj(112,"ammo"),obj(113,"quest"),obj(114,"special_delivery_case")}
    a:Reinit(ruck)
    show()
    a:Update()
    assert(s.live and s.review and #s.review.drop==2 and s.board,messages[#messages])
    assert(s.status:IsShown() and s.warning.text:match("2 items"))
end
assert(#drops==0)
full()
ruck[1]=obj(115,"tool")
hide()
full()
equipment(13,"equ_military_pack")
hide()
equipment(13,nil)
full()
a:RemoveItem_byID(112)
hide()
full()
gui.update_info=true
hide()
gui.update_info=false
full()
objs[111].parent=function()return nil end
hide()
full()
local live=actor.alive
actor.alive=function()return false end
hide()
actor.alive=live
full()
gui.possible_kind={medical=true}
a:Update()
assert(s.partial and s.review and s.warning.text:match("Open All"))
hide()
gui.possible_kind={s_all=true}
assert(#drops==0)
full()
hide()
hide()
table.sort(drops)
assert(#drops==2 and drops[1]==111 and drops[2]==112 and not s.status:IsShown())
print("PASS drop on close, stack members once, quest protection, no stale/filtered/dead-actor drops")

-- Recover a whole stack while all backpack rows are unavailable.
equipment(7,"jacket_base")
callbacks.load_state({})
fit("it_rig_hunter")
ruck={obj(116,"ammo"),obj(117,"ammo")}
a:Reinit(ruck)
show()
a:Update()
assert(s.review and #s.review.drop==2)
local waiting=a.cell[a.indx_id[116]]
active_bag=a
mouse_x,mouse_y=a.st.ox+waiting.cell.x+4,a.st.oy+waiting.cell.y+4
a:Update()
assert(a.hover.idx==waiting.indx)
key(9,true)
key(1,true)
key(1,false)
key(9,false)
a:Update()
check()
assert(not s.review and lookup(116).rig and access.in_rig(objs[117]))
hide()
assert(#drops==2)
print("PASS Shift-click saves a marked stack before close")

-- Only real equipment space is a valid destination while a drop is pending.
callbacks.load_state({})
ruck={obj(118,"bandage")}
a:Reinit(ruck)
show()
a:Update()
assert(s.review and s.board.rows==0 and lookup(118).excess)
start(lookup(118).x,lookup(118).y,false)
release(2,1,false,false)
assert(lookup(118).excess and #s.review.drop==1)
start(lookup(118).x,lookup(118).y,false)
release(1,1,true,"pocket")
a:Update()
assert(not s.review and lookup(118).pocket and access.accessible(objs[118]))
hide()
assert(#drops==2)
print("PASS marked items stay draggable, invalid space rejected, pocket rescue before drop")

-- Read the installed filter footprint and reproduce a stale native hit
-- window, a picker owning the ammo stack and a child promoted after a swap.
local filter=upstream("Radioactive_air_Toxic_Air_rework_by_Breaker_oak_v1.42","configs/items/items/items_oxygentanks.ltx")
local body=assert(filter:match("%[af_mask_filter_1%]([^%[]+)"))
assert(body:match("inv_grid_width%s*=%s*1") and body:match("inv_grid_height%s*=%s*1"))
kinds.af_mask_filter_1=body:match("kind%s*=%s*(%w+)")
equipment(7,"medium_trenchcoat_base")
equipment(13,"equ_military_pack")
callbacks.load_state({inventory_tetris={version=3,cols=18,rig_rows=3,items={
    [120]={sec="af_mask_filter_1",w=1,h=1,x=2,y=2,overflow=true}}}})
fit("it_rig_field_mk2")
ruck={obj(120,"af_mask_filter_1"),obj(121,"ammo"),obj(122,"ammo")}
a:Reinit(ruck)
show()
a:Update()
s=check()
local function dead_hit() return false end
lookup(120).ci.cell.IsCursorOverWindow=dead_hit
lookup(121).ci.cell.IsCursorOverWindow=dead_hit
start(lookup(120).x,lookup(120).y)
release(4,1,true,true)
assert(lookup(120).rig)
equipment(7,nil)
ruck[#ruck+1]=obj(123,"jacket_base")
a:AddItem(objs[123])
a:Update()
equipment(7,"medium_trenchcoat_base")
remove(123)
a:Update()
assert(lookup(121)==lookup(122))
local prior_focus=gui.Picker_IsFocused
gui.Picker_IsFocused=function()return true end
hover(lookup(121).x,lookup(121).y)
a.hover.idx=lookup(120).index
key(1,true)
assert(s.drag and s.drag.item==lookup(121))
release(5,1,true,true)
assert(access.in_rig(objs[121]) and access.in_rig(objs[122]))
remove(121)
a:Update()
quick(lookup(122))
assert(not lookup(122).rig)
gui.Picker_IsFocused=prior_focus
local picker=bag("picker",120,80)
active_bag=a
picker.IsCursorOverWindow=function()return true end
a:Update()
assert(not a.hover.idx)
gui.CC.picker=nil
hide()
print("PASS Radioactive Air filter, stale hit windows, stack picker, suit swap and promoted ammo")

-- A new vacant run used to be attached above existing divider statics.
-- Grow the pool after the first paint, then check both axes and an item
-- that spans a divider. All coordinates here are local to the scroller.
do
    local cc={st=window(96,96)}
    local item={}
    local grid={rows=3,cols=4,cells={},profile={parts={{x=1,y=1,w=4,h=3}}}}
    local pane={left=0,top=0,grid=grid,pad=0,ratio=.75,dx=24,dy=32}
    local none={grid={rows=0}}
    local state={width=96,height=96,viewport=96,options={lines=true},wells={},lines={},
        panes={[false]=pane,[true]=none,pocket=none}}
    local function divider(x,y)
        for _,w in ipairs(state.lines) do
            if w.shown and w.x<=x and w.x+w.w>x and w.y<=y and w.y+w.h>y then return w end
        end
    end
    E.inventory_tetris_view.lines(cc,state)
    assert(#state.wells==3 and divider(48,48))
    grid.cells[2]={[2]=item,[3]=item}
    state.line_top=nil
    E.inventory_tetris_view.lines(cc,state)
    local extra=assert(state.wells[4])
    assert(extra.shown and extra.draw_parent.draw_order<divider(48,80).draw_parent.draw_order)
    assert(divider(84,64) and divider(72,48) and not divider(48,48))
    print("PASS new empty runs stay under both divider axes and leave multi-cell artwork clear")
end

-- Use the profile's actual 16:9 panel and slot sizes. Validate all moved
-- equipment rectangles, projected icons, filters, quick slots and restoration.
native_xml=upstream("GAMMA Enhanced GUI Inventory","configs/ui/ui_inventory_16.xml")
dofile("tests/stock_kit.lua")({
    E=E,gui=gui,a=a,config=config,panel=panel,manual=manual,window=window,upstream=upstream,
    load=callbacks.load_state,fit=fit,equipment=equipment,populate=populate,obj=obj,
    show=show,hide=hide,check=function() s=check(); return s end,lookup=lookup,
    start=start,release=release,key=key,hover=hover,aspect=function(value) ratio,icon.ratio=value,value end
})
gui.player_dialog=panel(native_xml,"player")
gui.player_background=panel(native_xml,"background")
gui.equ_dialog=panel(native_xml,"equipment")
gui.sort_dialog=panel(native_xml,"sorter")
local equ=manual("actor_equ","cont_equ",13)
local belt=manual("actor_belt","cont_belt",5)
local quickbar=manual("actor_quick","cont_quick",4)
gui.blocker_helm=panel(native_xml,"blocker_12")
gui.blocker_bkpk=panel(native_xml,"blocker_13")
gui.scroll_prev,gui.scroll_next=window(),window()
a.drag_up,a.drag_down=window(),window()
a.prof=panel(native_xml,"cont_bag")
gui.player_background.layout_parent,a.prof.layout_parent=gui.player_dialog,gui.player_dialog
equ.prof.layout_parent,gui.sort_dialog.layout_parent=gui.equ_dialog,gui.equ_dialog
config["inventory_tetris/kit/loadout"]=true
local prev_x=equ.cell[7].cell.x
local prev_pack,prev_blocker=equ.cell[13].cell.x,gui.blocker_bkpk.x
callbacks.load_state({})
fit("it_rig_field_mk2")
populate(small())
show()
a:Update()
s=check()
assert(s.kit and s.panes[false].scale<1 and a.scroll.w==352 and s.board.cols==18)
for _,c in ipairs({quickbar,belt,equ}) do
    assert(c.scroll.content==c.st and c.scroll.cached_h<c.scroll.h and c.scroll.cached_w==c.scroll.w)
    assert(c.scroll.pos==0 and not c.pad.shown)
end
assert(gui.scroll_prev.x==966 and gui.scroll_next.x==987)
assert(belt.cell[1].ico.w<=33 and quickbar.cell[1].shadow.w<=34)
quickbar.cell[1].ico:SetWndSize(E.vector2():set(44,55))
do
    local legends={}
    for _,win in ipairs(s.trim) do
        assert(win.y>=153,"field kit covers faction banner")
        if win.text then legends[win.text]=true end
    end
    assert(s.guides==nil and legends.PRIMARY and legends.SECONDARY and legends.OPTICS and legends.OUTFIT)
    assert(#s.trim==1+11*3+2*2+9,"expected backing, tray and legend per slot, quick bar and belt")
    assert(s.trim[1].texture==[[ui\inventory_tetris_field]])
end
equ.cell[7].ID=123
a:Update()
assert(quickbar.cell[1].ico.w<=34 and quickbar.cell[1].ico.h<=48)
assert(s.guides==nil and s.trim[1]:IsShown() and equ.cell[7].ID==123)
equ.cell[7].ID=nil
assert(equ.prof.x+equ.prof.w<gui.sort_dialog.x and gui.sort_dialog.x+gui.sort_dialog.w<=a.prof.x+39)
assert(quickbar.prof.y+quickbar.prof.h<=a.prof.y and belt.prof.y+belt.prof.h<=a.prof.y and quickbar.prof.x+quickbar.prof.w<belt.prof.x)
for id,c in ipairs(equ.cell) do
    if id==13 then
        assert(c.cell.x==-10000 and c.hl.x==-10000 and gui.blocker_bkpk.x==-10000)
    elseif id~=11 then
        local v=c.cell
        assert(v.x>=0 and v.x+v.w<=equ.prof.w and v.y>=0 and v.y+v.h<=equ.prof.h)
        for j,o in ipairs(equ.cell) do
            local u=o.cell
            if j~=id and j~=11 then
                assert(v.x+v.w<=u.x or u.x+u.w<=v.x or v.y+v.h<=u.y or u.y+u.h<=v.y)
            end
        end
    end
end
local kitgun=lookup(1)
assert(kitgun.ci.ico.w<=kitgun.ci.cell.w and kitgun.ci.ico.h<=kitgun.ci.cell.h)
start(kitgun.x,kitgun.y)
kitgun.ci:Update(objs[1])
assert(s.drag and not s.dirty and kitgun.ci.ico.w<=kitgun.ci.cell.w)
key(19,true) key(19,false)
release(9,1,true)
assert(lookup(1).rotated)
gui.possible_kind={medical=true}
a:Update()
assert(s.kit and s.partial and s.board and a.scroll.w==352)
gui.possible_kind={s_all=true}
a:Update()
check()
assert(s.kit and s.trim[1]:IsShown() and lookup(1).rotated and lookup(1).x==8)
local item_texture=E.utils_xml.get_icons_texture
E.utils_xml.get_icons_texture=function(sec) return "item_"..sec end
equipment(13,nil)
a:Update()
assert(s.review and s.kit and a.scroll.w==352 and s.trim[1]:IsShown())
assert(not s.targets.bag.icon.shown)
equipment(13,"equ_military_pack")
a:Update()
check()
assert(s.targets.bag.icon.shown and s.targets.bag.icon.texture=="item_equ_military_pack")
E.utils_xml.get_icons_texture=item_texture
assert(s.kit and not s.review and lookup(1).rotated and not s.status:IsShown())
hide()
assert(equ.cell[13].cell.x==prev_pack and gui.blocker_bkpk.x==prev_blocker)
assert(not s.kit and a.scroll.w==606 and a.scroll.h==430 and a.prof.y==307)
assert(equ.prof.h==307 and gui.sort_dialog.x==1 and quickbar.prof.x==474)
for _,c in ipairs({quickbar,belt,equ}) do
    assert(c.scroll.cached_h==c.prof.h and c.scroll.cached_w==c.prof.w and c.st.h==c.prof.h)
end
assert(gui.scroll_prev.x==0 and gui.scroll_next.x==0)
print("PASS manual scroll contents refit after Field kit resize and restore, native belt navigation kept")
assert(quickbar.cell[1].ico.w==44 and quickbar.cell[1].ico.h==55 and belt.cell[1].ico.w==40)
config["inventory_tetris/kit/loadout"]=false
populate(small())
show()
a:Update()
check()
assert(not s.kit and a.scroll.w==606)
hide()
print("PASS Field kit trays, empty and refilled slots, compact rotation, tab and MCM restoration")

dofile("tests/overlays.lua")({
    E=E,gui=gui,a=a,load=callbacks.load_state,config=config,window=window,show=show,hide=hide,check=check,
    fit=fit,equipment=equipment,populate=populate,obj=obj,method=method,upstream=upstream,execute=execute
})
dofile("tests/responsive.lua")({
    E=E,gui=gui,a=a,slot=equ,belt=belt,quick=quickbar,window=window,load=callbacks.load_state,config=config,
    aspect=function(value) ratio,icon.ratio=value,value end,
    lookup=lookup,check=function() s=check(); return s end,show=show,hide=hide,fit=fit,bag=bag,
    equipment=equipment,populate=populate,obj=obj,hover=hover,start=start,key=key,release=release
})

-- Exercise both slot targets using the live keyboard/drag entry points.
local function gear_tests()
    local prior_texture=E.utils_xml.get_icons_texture
    E.utils_xml.get_icons_texture=function(sec) return "item_"..sec end
    callbacks.load_state({})
    equipment(7,"medium_trenchcoat_base")
    local original= obj(228,"equ_military_pack")
    slots[13]=original
    local pack=obj(229,"equ_small_pack")
    local rig=obj(230,"it_rig_field_mk2")
    local spare_rig=obj(231,"it_rig_patrol")
    local med,ammo,mag=obj(232,"medkit"),obj(233,"ammo"),obj(234,"mag")
    ruck={rig,spare_rig,med,ammo,mag,pack}
    local world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,function(name,...)
        if callbacks[name] then callbacks[name](...) end
    end,slots)
    world.online=true
    function gui:Cond_Equip(o,bag) return bag=="actor_bag" and o:parent()==actor end
    function gui:Action_UnEquip(o,where)
        assert(o==slots[13] and where=="actor_equ")
        ruck[#ruck+1]=o
        slots[13]=nil
        a:AddItem(o)
    end
    function gui:Action_Equip(o,where)
        assert((o==pack or o==original) and where=="actor_bag")
        if slots[13] then self:Action_UnEquip(slots[13],"actor_equ") end
        for i,v in ipairs(ruck) do if v==o then table.remove(ruck,i) break end end
        a:RemoveItem_byID(o:id())
        slots[13]=o
    end
    local function into(kind,o)
        active_bag=a
        if o then
            local it=lookup(o:id())
            start(it.x,it.y,layout.location(it))
        end
        local u=s.targets[kind]
        a:Scroll_SetPos(math.max(0,u.y-15),true)
        local origin=a.st
        mouse_x,mouse_y=(origin.ox or 0)+u.x+6,(origin.oy or 0)+u.y+5
        a:Update()
        assert(E.inventory_tetris_slots.target(a,s)==kind)
        if o then key(1,false) else key(2,true) key(2,false) end
        a:Update()
        if E.inventory_tetris_transfer.busy() then
            for i=1,10 do
                tick=tick+50
                world:flush()
                callbacks.actor_on_update()
                if not E.inventory_tetris_transfer.busy() then break end
            end
            assert(not E.inventory_tetris_transfer.busy())
            a:Reinit(ruck)
            a:Update()
            if not s.review then s=check() end
        end
        assert(s.live,messages[#messages])
    end
    local function move(o,x,ok,dest)
        local it=lookup(o:id())
        start(it.x,it.y,layout.location(it))
        release(x,1,ok,dest)
    end
    a:Reinit(ruck)
    show()
    a:Update()
    s=check()
    assert(s.board.rig.rows==0 and s.board.rows==9 and s.board.pockets.cols==3)
    assert(not s.targets.rig.icon.shown and s.targets.rig.count.text=="")
    into("rig",med)
    assert(not gear.rig_id())
    into("rig",rig)
    assert(gear.rig_id()==230 and not lookup(230) and s.targets.rig.object==230)
    assert(s.targets.rig.icon.shown and s.targets.rig.icon.texture=="item_it_rig_field_mk2")
    assert(s.board.rig.cols==7 and s.board.rig.rows==3)
    move(med,1,true,"pocket")
    move(ammo,2,true,"pocket")
    move(mag,3,false,"pocket")
    assert(s.board.pockets.used==2 and not access.in_rig(med) and access.accessible(med))
    move(med,2,true,"pocket")
    assert(lookup(232).x==2 and lookup(233).x==1)
    move(med,1,true,"pocket")
    assert(lookup(232).x==1 and lookup(233).x==2 and s.board.pockets.used==2)
    assert(not access.accessible(mag))
    into("bag",pack)
    assert(slots[13]==pack and lookup(228) and s.board.rows==6 and s.targets.bag.object==229)
    assert(E.inventory_tetris_storage.count(228)==2 and not lookup(231) and not lookup(234))
    assert(s.targets.bag.condition:IsShown() and s.targets.bag.condition.w<s.targets.bag.w)
    local data={}
    callbacks.save_state(data)
    assert(data.inventory_tetris.worn.id==230 and data.inventory_tetris.items[232].pocket and not data.inventory_tetris.items[230])
    hide()
    callbacks.load_state(data)
    assert(gear.rig_id()==230 and access.accessible(ammo))
    active_weapon=loose_weapon
    assert(reload() and use(med).ret_value)
    equipment(7,"jacket_base")
    assert(not reload() and use(med).ret_value and select(1,gear.current())==3)
    equipment(7,nil)
    assert(not use(med).ret_value and not access.accessible(ammo))
    a:Reinit(ruck)
    show()
    a:Update()
    s=check()
    assert(s.board.pockets.cols==0 and not lookup(232).pocket and not lookup(233).pocket)
    into("bag",original)
    assert(lookup(231) and lookup(234) and E.inventory_tetris_storage.count(229)==2)
    into("rig",spare_rig)
    assert(gear.rig_id()==231 and lookup(230) and s.board.rig.rows==2)
    assert(s.targets.rig.icon.texture=="item_it_rig_patrol")
    into("rig")
    assert(not gear.rig_id() and lookup(231) and s.board.rig.rows==0)
    assert(not s.targets.rig.icon.shown and s.targets.rig.name.text=="")
    into("bag")
    assert(not slots[13] and s.review and s.targets.bag.object==nil and not s.targets.bag.condition:IsShown())
    assert(not s.targets.bag.icon.shown)
    E.utils_xml.get_icons_texture=prior_texture
    into("rig",nil)
    into("bag",original)
    a:Update()
    check()
    into("rig",rig)
    callbacks.actor_on_item_drop(rig)
    assert(not gear.rig_id())
    a:Update()
    assert(lookup(230) and s.board.rig.rows==0)
    hide()
    print("PASS slot drag, swap, remove, worn ID save, outfit-only pockets, field medicine and loose reload")
end
gear_tests()

-- Direct placement follows an actual transfer. A denied transfer, a
-- hidden source or an occupied destination must never create a saved item.
local function incoming_tests()
    callbacks.load_state({})
    fit("it_rig_field_mk2")
    equipment(7,"medium_trenchcoat_base")
    equipment(13,"equ_military_pack")
    local npc={id=function() return 900 end}
    local src=gui.CC.npc_bag or bag("npc_bag",300,400)
    src.prof:Show(true)
    gui.mode,gui.npc_id,gui.npc_is_box="loot",900,false
    local gift=obj(240,"bandage")
    local hidden,refused=true,true
    gift.parent=function()return npc end
    E.zzzz_loot_searching={is_item_hidden=function(owner,id) return hidden end}
    gui.accept_loot=function(self,i)
        assert(src.cell[i].ID==240)
        if hidden or refused then return end
        gift.parent=function()return actor end
        src:RemoveItem_byID(240)
        ruck[#ruck+1]=gift
        a:AddItem(gift)
    end
    src:Reinit({gift})
    populate({obj(241,"bandage")})
    show()
    a:Update()
    src:Update()
    s=check()
    local i=src.indx_id[240]
    hover(2,1,"pocket")
    gui:On_CC_DragDrop("npc_bag",i)
    assert(not E.inventory_tetris_loot.requested(240))
    hidden=false
    src:Update()
    gui:On_CC_DragDrop("npc_bag",i)
    local data={}
    callbacks.save_state(data)
    assert(not data.inventory_tetris.items[240] and not access.accessible(gift))
    refused=false
    hover(1,1,false)
    gui:On_CC_DragDrop("npc_bag",i)
    assert(gift:parent()==npc)
    hover(2,1,"pocket")
    gui.item_in_hold,src.hold.idx="npc_bag",i
    a:Update()
    assert(s.last_preview and s.last_preview.ok)
    gui.item_in_hold,src.hold.idx=false,nil
    gui:On_CC_DragDrop("npc_bag",i)
    a:Update()
    assert(lookup(240).pocket and lookup(240).x==2 and access.accessible(gift))
    assert(not lookup(241).pocket and not access.accessible(objs[241]))
    hide()
    gui.accept_loot,E.zzzz_loot_searching=nil,nil
    src.prof:Show(false)
    local trade=gui.CC.actor_trade_bag or bag("actor_trade_bag",302,430)
    gui.mode="trade"
    a.prof:Show(false)
    trade.prof:Show(true)
    trade:Reinit({objs[241]})
    show()
    trade:Update()
    local state=trade.inventory_tetris_state
    assert(state.board and state.board.cols==18 and state.panes[false].scale<1)
    local b=state.board
    assert(b.pockets.cells[1][2].index==-240)
    assert(not layout.fits(b,b.by_index[trade.indx_id[241]],2,1,false,"pocket"))
    assert(not trade.inv_sections or not trade.inv_sections.live)
    active_bag=trade
    trade:Scroll_SetPos(0,true)
    local function point(x,y)
        mouse_x=trade.st.ox+state.panes[false].left+(x-0.5)*state.panes[false].dx
        mouse_y=trade.st.oy+state.panes[false].top+(y-0.5)*state.panes[false].dy
        trade:Update()
    end
    local visible=b.by_index[trade.indx_id[241]]
    point(visible.x,visible.y)
    key(1,true)
    assert(state.drag and state.drag.item==visible)
    point(7,3)
    key(1,false)
    assert(visible.x==7 and visible.y==3 and not state.drag)
    hide()
    callbacks.save_state(data)
    assert(data.inventory_tetris.items[241].x==7 and data.inventory_tetris.items[241].y==3)
    assert(data.inventory_tetris.items[240].pocket and data.inventory_tetris.items[240].x==2)
    a.prof:Show(true)
    trade.prof:Show(false)
    gui.mode="inventory"
    print("PASS hidden and refused loot, direct placement, separate stacks and reserved trader footprints")
end
incoming_tests()

-- A body can be the first window opened after loading. Its wider host
-- pane must not change the player's cell pitch or move native equipment.
do
    local style=E.inventory_tetris_profiles.field()
    local src=gui.CC.npc_bag
    local left={obj(255,"tool"),obj(256,"tool"),obj(257,"rifle")}
    local function fill()
        src.prof:Show(true)
        src:Reinit(left)
        if order~="standalone" then
            -- A presorted item from far below the fold moves into the
            -- first visible category. The optimized scanner skips its row.
            src:RemoveItem_byID(255)
            local find=src.FindFreeCell
            src.FindFreeCell=function(self)
                while #self.grid<41 do self:Grow() end
                return self:TakeRoom(41,1,1,1)
            end
            src:AddItem(objs[255])
            src.FindFreeCell=find
        end
    end
    local function open(mode,box)
        gui.mode,gui.npc_is_box=mode,box
        if mode=="loot" then fill() else src.prof:Show(false) end
        populate({objs[241]})
        show()
        a:Update()
        s=check()
        if mode=="loot" then
            assert(not s.kit and a.scroll.w==606 and a.scroll.h==430 and equ.prof.h==307)
            src:Update() -- an existing Inventory Sections hook takes ownership on the first update
            src:Update()
            local p=s.panes[false]
            local function test_cell(id,w,h)
                local ci=src.cell[src.indx_id[id]]
                local c=ci.cell
                assert(math.abs(c.w-(p.dx*w-p.gapx))<.001 and math.abs(c.h-(p.dy*h-p.gapy))<.001,
                    ("loot item #%d %.2fx%.2f vs player %.2fx%.2f"):format(id,c.w,c.h,p.dx*w-p.gapx,p.dy*h-p.gapy))
                assert(c.x==ci.hl.x and c.y==ci.hl.y and c.w==ci.hl.w and c.h==ci.hl.h)
                assert(ci.ico.w<=c.w+.001 and ci.ico.h<=c.h+.001)
                assert(c.x>=0 and c.x+c.w<=src.scroll.w+.001)
                local x,y=c.x+c.w/2,c.y+c.h/2
                active_bag,mouse_x,mouse_y=src,src.st.ox+x,src.st.oy+y
                src:Update()
                assert(src.hover.idx==ci.indx and ci.area.w==w and ci.area.h==h)
                return ci
            end
            local tool=test_cell(255,1,1)
            test_cell(257,5,2)
            local area=tool.area
            tool:Set(objs[255],area)
            src:Update()
            test_cell(255,1,1)
            src:AddItem(obj(258,"part"))
            src:Update()
            test_cell(258,1,1)
            src:RemoveItem_byID(258)
            src:Update()
            assert(tool.area==area)
            if order~="standalone" then
                assert(src.inv_sections and src.inv_sections.live and #src.inv_sections.groups>0)
            end
            active_bag=a
        else
            assert(s.kit and a.scroll.w==(E.inventory_tetris_profiles.field().kit_layout==2 and 606 or 352))
        end
        return s.panes
    end
    config["inventory_tetris/kit/loadout"]=true
    for _,aspect in ipairs({5/9,.75,1,5/6,24/43,3/8}) do
        ratio,icon.ratio=aspect,aspect
        callbacks.load_state({})
        fit("it_rig_patrol")
        equipment(13,"itm_backpack")
        local body=open("loot",false)
        assert(s.board.rig.capacity==12 and s.board.capacity==72)
        hide()
        assert(src.grid_size==41 and src.grid_line==2 and src.cell[src.indx_id[255]].cell.h==41)
        for _,ci in ipairs(src.cell) do assert(ci.grid_size==41 and ci.grid_line==2) end
        local inv=open("inventory")
        hide()
        local stash=open("loot",true)
        for _,k in ipairs({true,"pocket",false}) do
            local p=inv[k]
            for _,q in ipairs({body[k],stash[k]}) do
                assert(p.dy==q.dy and p.dx==q.dx,("Field kit %.2f vs loot %.2f"):format(p.dy,q.dy))
                assert(p.top==q.top and math.abs(q.left-p.left-127)<.001)
                if p.slot then assert(p.slot.w==q.slot.w and p.slot.h==q.slot.h) end
            end
        end
        local it=lookup(241)
        start(it.x,it.y,layout.location(it))
        release(18,4,true)
        hover(18,4)
        assert(lookup(241).x==18 and lookup(241).y==4)
        hide()
        open("inventory")
        hover(18,4)
        assert(lookup(241).x==18 and lookup(241).y==4)
        hide()
    end
    -- Adaptive keeps full inventory width even with a narrow hidden search
    -- panel. The visible search grid still has to fit every native column.
    config["inventory_tetris/kit/kit_layout"]=2
    ratio,icon.ratio=.75,.75
    local oldCols=src.cols
    src.cols=14
    local adaptive=open("inventory")[false]
    assert(math.abs(adaptive.dy*720/768-math.min(35.67,64*720/E.device().height))<.001)
    hide()
    for _,box in ipairs({true,false}) do
        local loot=open("loot",box)[false]
        assert(loot.dy<adaptive.dy and math.abs(loot.dx*src.cols-src.scroll.w)<.001)
        hide()
        assert(src.grid_size==41 and src.grid_line==2)
    end
    src.cols=oldCols
    config["inventory_tetris/kit/kit_layout"]=nil
    assert(style.match_loot_size)
    ratio,icon.ratio=5/9,5/9
    local function native()
        gui.mode="loot"
        fill()
        populate({objs[241]})
        show()
        a:Update()
        src:Update()
        assert(check().panes[false].dy==style.cell_size and src.grid_size==41 and src.cell[src.indx_id[255]].cell.h==41)
        hide()
    end
    config["inventory_tetris/kit/match_loot_size"]=false
    native()
    config["inventory_tetris/kit/match_loot_size"]=true
    gui.equ_dialog.w=500
    native()
    gui.equ_dialog.w=650
    config["inventory_tetris/kit/loadout"]=false
    native()
    src.prof:Show(false)
    gui.mode,gui.npc_is_box="inventory",false
    ratio,icon.ratio=.75,.75
    print("PASS Field kit pitch on both sides, first body and stash, pooled cells, last-cell drag, MCM and layout opt-out")
end

-- Exercise the uneven map in the projected GAMMA equipment view at
-- 3840x1600, then switch to an ordinary pane without losing coordinates.
local function smersh_tests()
    callbacks.load_state({})
    fit("it_rig_smersh")
    equipment(7,"medium_trenchcoat_base")
    equipment(13,"itm_backpack")
    config["inventory_tetris/kit/loadout"]=true
    ratio,icon.ratio=5/9,5/9
    local param=E.SYS_GetParam
    E.SYS_GetParam=function(t,sec,key,def)
        if sec=="mag" and key=="inv_grid_height" then return 2 end
        return param(t,sec,key,def)
    end
    carried[22]=nil
    local med,mag=obj(250,"medkit"),obj(22,"mag")
    local function open()
        populate({med,mag})
        show()
        a:Update()
        s=check()
    end
    open()
    assert(s.kit and s.panes.pocket.y==0 and s.board.rig.capacity==19)
    assert(s.targets.rig.count.text=="0 / 19" and s.targets.bag.count.text=="3 / 72")
    local r=s.panes[true]
    assert(r.slot.x+r.slot.w<r.left and r.left+8*r.dx<=s.panes.pocket.x)
    -- EFTH and Item UI Improvements place these directly under the
    -- native cell using the unprojected item height.
    local stack=lookup(250)
    local mc,tc=stack.ci,lookup(22).ci
    mc.med_uses=window(14,9)
    mc.med_uses.x,mc.med_uses.y=7,33
    tc.mag_ammo_count=window(14,9)
    tc.mag_ammo_count.y=73
    tc.mag_ammo_name={window(50,9)}
    tc.mag_ammo_name[1].y=64
    mc:Update(med)
    tc:Update(mag)
    assert(mc.med_uses.y+mc.med_uses.h<=mc.cell.h and mc.med_uses.x+mc.med_uses.w<=mc.cell.w)
    assert(tc.mag_ammo_count.y+tc.mag_ammo_count.h<=tc.cell.h and not tc.mag_ammo_name[1]:IsShown())
    start(stack.x,stack.y)
    release(1,3,false,true)
    assert(not stack.rig and not access.in_rig(med))
    start(stack.x,stack.y)
    release(2,3,true,true)
    assert(stack.rig and access.in_rig(med))
    hover(2,3,true)
    mouse_x=a.st.ox+r.left+r.dx
    a:Update()
    assert(not a.hover.idx and not E.inventory_tetris_view.hit(a,s))
    local tall=lookup(22)
    assert(tall.h==2)
    start(tall.x,tall.y)
    key(19,true) key(19,false)
    release(2,1,false,true) -- now 2x1, crossing A/B
    assert(not carried[22] and not tall.rotated)
    start(tall.x,tall.y)
    key(19,true) key(19,false)
    release(3,1,true,true)
    assert(tall.rig and tall.rotated and tall.x==2 and carried[22])
    a:Update()
    assert(s.targets.rig.count.text=="3 / 19" and s.targets.bag.count.text=="0 / 72")
    assert(tc.mag_ammo_count.y+tc.mag_ammo_count.h<=tc.cell.h)
    hide()
    assert(mc.med_uses.y==33 and tc.mag_ammo_count.y==73 and tc.mag_ammo_name[1]:IsShown())
    mc.med_uses,tc.mag_ammo_name,tc.mag_ammo_count=nil,nil,nil
    local data={}
    callbacks.save_state(data)
    callbacks.load_state(data)
    config["inventory_tetris/kit/loadout"]=false
    ratio,icon.ratio=.75,.75
    open()
    assert(not s.kit and lookup(250).y==3 and lookup(22).rotated and access.ready_mag(mag))
    start(2,3,true)
    release(1,1,true,"pocket")
    assert(lookup(250).pocket and access.accessible(med))
    hide()
    -- A retained 1x2 magazine cannot fit into three isolated single
    -- cells or across two adjacent pouches even if enough cells are free.
    local reserved={}
    for i=1,16 do
        reserved[i]={sec="bandage",w=1,h=1,x=(i-1)%8+1,y=math.ceil(i/8),rig=true}
    end
    access.bind(reserved,18,3)
    assert(not access.ready_mag(mag))
    reserved[1],reserved[2]=nil,nil
    assert(not access.ready_mag(mag))
    reserved[3]=nil
    assert(access.ready_mag(mag) and reserved[22].x==2 and reserved[22].rotated)
    reserved[22].x=1
    assert(not access.in_rig(mag))
    carried[22]=nil
    E.SYS_GetParam=param
    print("PASS Smersh-AK ultrawide drag, hover, gaps, seam rotation, pockets, retained magazines and save reload")
end
smersh_tests()

-- Use the real slot controls, Inventory Tetris, native keyboard methods and
-- Priler selectors. Only the game engine, objects and windows are fakes.
local function storage_tests()
    callbacks.load_state({inventory_tetris={version=4}})
    equipment(7,"medium_trenchcoat_base")
    equipment(13,"equ_military_pack")
    local original_ruck,original_param=ruck,E.SYS_GetParam
    local first,second=obj(261,"it_rig_smersh",2.1),obj(262,"it_rig_smersh",2.1)
    local med,mag,ammo=obj(263,"medkit",.15),obj(22,"mag",.48),obj(265,"ammo",.2)
    local bandage=obj(266,"bandage",.1)
    local med2=obj(267,"medkit",.1)
    carried[22]=nil
    local rounds=mb.mags_storage[22]
    rounds.loaded={"ammo","other_ammo","ammo"}
    ruck={first,second,med,mag,ammo,bandage,med2}
    local world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,function(name,...)
        if callbacks[name] then callbacks[name](...) end
    end)
    E.SYS_GetParam=function(t,sec,k,default)
        if sec=="mag" and k=="inv_grid_height" then return 2 end
        return original_param(t,sec,k,default)
    end
    local transfer,store=E.inventory_tetris_transfer,E.inventory_tetris_storage
    local function frame(ms)
        tick=tick+(ms or 50)
        callbacks.actor_on_update()
        if gui.open then
            if gui.update_info then gui.update_info=false; a:Reinit(ruck) end
            a:Update()
        end
    end
    function gui:On_Item_Update() self.update_info=true end
    local function open()
        a:Reinit(ruck)
        show()
        frame()
        s=check()
    end
    local function slot(o)
        active_bag=a
        if o then
            local it=assert(lookup(o:id()))
            start(it.x,it.y,layout.location(it))
        end
        local u=s.targets.rig
        a:Scroll_SetPos(0,true)
        mouse_x,mouse_y=a.st.ox+u.x+5,a.st.oy+u.y+5
        a:Update()
        assert(E.inventory_tetris_slots.target(a,s)=="rig")
        if o then key(1,false) else key(2,true) key(2,false) end
        frame()
    end
    local function place(o,x,y,where,turn)
        local it=lookup(o:id())
        start(it.x,it.y,layout.location(it))
        if turn then key(19,true) key(19,false) end
        release(x,y,true,where)
    end
    local function settle()
        for i=1,10 do
            world:flush()
            frame()
            if not transfer.busy() then
                if gui.open then frame(); s=check() end
                return
            end
        end
        error("transfer did not finish")
    end
    local function mass(expected)
        local kg=0
        for _,v in ipairs(ruck) do kg=kg+v:weight() end
        assert(math.abs(kg-expected)<.0001,kg)
    end
    local weight=2*2.1+.15+.48+.2+.1+.1
    a.stack=true
    open()
    slot(first)
    assert(gear.rig_id()==261)
    place(med,2,3,true)
    place(mag,3,1,true,true)
    place(ammo,1,1,"pocket")
    assert(lookup(263)==lookup(267) and lookup(22).rotated and access.ready_mag(mag))
    assert(E.keep_in_ruck(first) and E.keep_in_ruck(ammo) and E.keep_in_ruck(mag) and not E.keep_in_ruck(second))
    assert(not E.item_parts.menu_disassembly(first) and E.item_parts.menu_disassembly(second))
    assert(not E.mag_pouches.precond_install(first) and E.mag_pouches.precond_install(second))
    assert(not gui:Action_Donate(first) and gui:Action_Donate(second))
    local small={w=1,h=1,container=true}
    assert(not layout.inside(s.board.rig,small,2,1,false) and not layout.inside(s.board.pockets,small,1,1,false))
    slot(second)
    assert(transfer.busy() and not access.in_rig(med) and access.accessible(ammo))
    assert(world.woke and #world.queue==0 and not s.review)
    world.online=true
    frame(1100); frame()
    assert(#world.queue==3 and not carried[22])
    world:deliver(2)
    -- Simulate a host disappearing for a frame while a box comes online.
    objs[261]=nil
    frame()
    assert(transfer.busy() and #world.queue==2 and not transfer.hold_drops())
    objs[261]=first
    frame()
    mass(weight)
    assert(transfer.busy() and gear.rig_id()==261 and #world.queue==2)
    settle()
    local record=assert(store.record(261))
    assert(record.count==3 and gear.rig_id()==262 and s.board.rig.used==0)
    assert(world.boxes[record.box].pinned==false)
    assert(not lookup(22) and not lookup(263) and not lookup(267))
    assert(s.badges[lookup(261).ci].label.text=="+3")
    lookup(261).ci:Update(first)
    assert(s.badges[lookup(261).ci].bg:IsShown())
    assert(not gui:Action_Donate(261) and not E.item_parts.disassembly_item(first) and not E.mag_pouches.install_pouch(first))
    assert(not access.ready_mag(mag) and access.accessible(ammo))
    mass(weight)
    local flags={ret_value=true}
    callbacks.ActorMenu_on_item_before_move(flags,1,first,"trade")
    assert(not flags.ret_value)
    flags.ret_value=true
    callbacks.ActorMenu_on_item_before_move(flags,1,first,"loot")
    assert(flags.ret_value)
    place(bandage,6,3,true)
    hide()
    local data={}
    callbacks.save_state(data)
    local saved=data.inventory_tetris_storage.records[261]
    assert(saved.count==3 and saved.items[22].rotated and saved.items[263].y==3)
    assert(not data.inventory_tetris.items[22] and data.inventory_tetris.items[266].rig)
    -- Take the backing box offline, as during a map transition.
    objs[saved.box]=nil
    first:set_weight(2.1)
    callbacks.load_state(data)
    callbacks.actor_on_first_update()
    mass(weight)
    open()
    slot(first)
    frame(1100); frame()
    assert(#world.queue==1)
    world:flush()
    frame()
    assert(#world.queue==3)
    world:deliver()
    frame()
    mass(weight)
    local during_retrieve={}
    callbacks.save_state(during_retrieve)
    assert(during_retrieve.inventory_tetris_storage.job.phase=="retrieve")
    hide()
    world.queue={}
    callbacks.load_state(during_retrieve)
    objs[262]=nil
    callbacks.actor_on_first_update()
    frame()
    assert(transfer.busy() and #world.queue==0)
    objs[262]=second
    settle()
    assert(gear.rig_id()==262 and store.count(261)==3 and store.count(262)==0)
    print("PASS late host during storage and during rollback of a mid-retrieval save")
    assert(not access.ready_mag(mag) and access.accessible(bandage))
    mass(weight)
    open()
    room=false
    slot(first)
    settle()
    room=true
    assert(gear.rig_id()==262 and not carried[22] and store.count(261)==3 and store.count(262)==0)
    assert(access.accessible(bandage) and not lookup(22) and store.record(261).items[22].rotated)
    mass(weight)
    print("PASS whole rig refused by the binder returns all objects and restores previous gear")
    slot(first)
    settle()
    assert(world.woke==saved.box and not store.record(261) and store.count(262)==1)
    assert(gear.rig_id()==261 and lookup(263).x==2 and lookup(263).y==3)
    assert(lookup(22).rotated and lookup(22).x==2 and access.ready_mag(mag))
    assert(access.accessible(med2) and access.accessible(ammo) and not access.accessible(bandage))
    assert(carried[22]==rounds and table.concat(rounds.loaded,",")=="ammo,other_ammo,ammo")
    assert(saved.count==3 and world.released==1)
    mass(weight)
    print("PASS two Smersh rigs, private box wake, stacked medicine, rotated mag, pocket, save, weight and sale guard")

    -- A failed request and a save halfway through a transfer both
    -- restore only confirmed moves, even with no inventory window open.
    slot(nil)
    assert(#world.queue==3)
    world:deliver()
    world.queue={}
    frame(6100)
    assert(transfer.busy() and #world.queue==1)
    settle()
    assert(gear.rig_id()==261 and access.ready_mag(mag) and store.count(261)==0)
    mass(weight)
    slot(nil)
    assert(#world.queue==3)
    world:deliver()
    hide()
    local interrupted={}
    callbacks.save_state(interrupted)
    assert(interrupted.inventory_tetris_storage.job.phase=="store")
    world.queue={}
    callbacks.load_state(interrupted)
    callbacks.actor_on_first_update()
    settle()
    assert(gear.rig_id()==261 and access.ready_mag(mag) and access.accessible(med))
    open()
    assert(lookup(22).rotated and lookup(263).y==3)
    mass(weight)
    print("PASS timeout and mid-transfer save rollback without replay or duplicate cargo")

    slot(nil)
    settle()
    assert(not gear.rig_id() and store.count(261)==3 and store.count(262)==1)
    local box=store.record(261).box
    local serial=world.tags[box]
    world.tags[box]=serial+999
    slot(first)
    frame(6100)
    assert(not transfer.busy() and not gear.rig_id() and store.count(261)==3 and #world.queue==0)
    world.tags[box]=serial
    slot(first)
    settle()
    assert(gear.rig_id()==261 and access.ready_mag(mag))
    mass(weight)
    print("PASS unequip to backpack, stale box identity refusal and successful retry")

    -- One item reached the box. Simulate the engine refusing both the
    -- rest of the batch and the single compensating transfer.
    local dropped=#drops
    slot(nil)
    local landed=world:deliver()
    world.queue={}
    frame(6100)
    assert(#world.queue==1 and world.queue[1].item==landed)
    world.queue={}
    frame(6100)
    assert(not transfer.busy() and not gear.rig_id() and transfer.hold_drops())
    assert(store.count(261)==1 and store.record(261).items[landed:id()])
    mass(weight)
    local protected_save={}
    callbacks.save_state(protected_save)
    assert(protected_save.inventory_tetris_storage.hold)
    callbacks.load_state(protected_save)
    callbacks.actor_on_first_update()
    assert(transfer.hold_drops())
    slots[13]=nil
    frame()
    assert(s.review and s.review.hold and #s.review.drop==0)
    hide()
    assert(#drops==dropped)
    equipment(13,"equ_military_pack")
    open()
    assert(not transfer.hold_drops())
    slot(first)
    settle()
    assert(access.in_rig(landed) and not store.record(261) and #ruck==6)
    mass(weight)
    hide()
    ruck=original_ruck
    E.SYS_GetParam=original_param
    gui.On_Item_Update=nil
    carried[22]=nil
    print("PASS failed compensation keeps real owners, holds ground drops and permits recovery")
end
storage_tests()

menu.label_context={addon=addon,config=config,right_click=right_click}
function menu.test_loot_menu(extra,sm,loose,frame,tx)
    -- A child window consumes M2 before the actor bag can dispatch.
    local native=I.CUIScriptWnd.OnKeyboard
    I.CUIScriptWnd.OnKeyboard=function(_,k,event) return k==2 and event==2 end
    assert(right_click(extra).st_it_open)
    menu:OnHide()
    assert(not right_click(loose,true))
    I.CUIScriptWnd.OnKeyboard=native
    -- A menu provider declines a real container. Its recovery menu
    -- must dispatch the correct object and never equip or move it.
    gui.InitProperties=noop
    local recovered=assert(right_click(sm,true))
    assert(not recovered.other_mod and not recovered.st_it_automatic)
    menu.clicked=assert(recovered.st_it_open)
    U.UICellProperties.OnListItemDbClicked(menu)
    frame()
    assert(s.window.view.path[1].id==sm:id() and sm:parent()==actor and not tx.busy())
    E.inventory_tetris_window.close(s)
    E.game.only_movekeys_allowed=function() return true end
    assert(not right_click(extra,true))
    E.game.only_movekeys_allowed=nil
    local other=lookup(extra:id())
    local rig=lookup(sm:id())
    hover(rig.x,rig.y,layout.location(rig))
    key(2,true)
    hover(other.x,other.y,layout.location(other))
    key(2,false)
    assert(not menu:IsShown(),"recovered a release over a different item")
    local owner=extra.parent
    gui.InitProperties=function() extra.parent=function() return nil end end
    assert(not right_click(extra,true),"recovered a container which left the player")
    extra.parent=owner
    gui.InitProperties=function() s.dirty=true end
    assert(not right_click(extra,true))
    gui.InitProperties=nil
    frame()
end
function menu.test_case_menu(clinical,rifle,frame,store,tx)
    local function recovered_action(mode)
        local rows=assert(right_click(clinical,true))
        assert(rows.st_it_open and not rows.other_mod)
        menu.clicked=assert(rows["st_it_"..mode])
        U.UICellProperties.OnListItemDbClicked(menu)
        frame()
        assert((store.route(clinical:id(),clinical:section()) or "manual")==mode)
    end
    gui.InitProperties=function() error("injected menu failure") end
    recovered_action("preferred")
    gui.InitProperties=noop
    recovered_action("automatic")
    recovered_action("manual")
    assert(not right_click(rifle,true))
    gui.InitProperties=nil
    assert(not store.record(clinical:id()) and not tx.busy())
    local route=E.inventory_tetris_distribution.eligible
    E.inventory_tetris_distribution.eligible=function() error("injected routing check failure") end
    local rows=right_click(clinical)
    assert(rows.st_it_open and not rows.st_it_automatic)
    menu:OnHide()
    E.inventory_tetris_distribution.eligible=route
    print("PASS consumed releases, missing/failed menu, mark recovery, changed target, owner and inventory guards")
end

local function backpack_tests()
    callbacks.load_state({})
    local original_ruck=ruck
    local pack,spare=obj(410,"equ_military_pack",2),obj(411,"equ_military_pack",2)
    slots[13]=pack
    equipment(7,"medium_trenchcoat_base")
    local function slots_suit() return {bIsBackpackAvaliable=true} end
    slots[7].cast_CustomOutfit=slots_suit
    local sm,worn=obj(412,"it_rig_smersh",2.1),obj(413,"it_rig_smersh",2.1)
    local med,mag,ammo=obj(414,"medkit",.1),obj(22,"mag",.45),obj(415,"ammo",.3)
    local bandage,loose,quest=obj(416,"bandage",.15),obj(417,"tool",.25),obj(418,"quest",.05)
    local qr=obj(419,"itm_actor_backpack",.27)
    ruck={sm,worn,spare,med,mag,ammo,bandage,loose,quest,qr}
    local function fire(name,...)
        if callbacks[name] then callbacks[name](...) end
    end
    local world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
    world.online=true
    local tx,store=E.inventory_tetris_transfer,E.inventory_tetris_storage
    local marker,data,created=nil,{},0
    E.strformat=string.format
    E.alife_storage_manager={get_state=function() return data end}
    E.level.map_add_object_spot_ser=function(id,tag)
        assert(tag=="treasure_player" and not marker)
        marker=id
        created=created+1
    end
    E.level.map_remove_object_spot=function(id,tag)
        assert(id==marker and tag=="treasure_player")
        marker=nil
    end
    E.level.map_has_object_spot=function(id,tag)
        assert(tag=="treasure_player")
        return id==marker and 1 or 0
    end
    E.SendScriptCallback=fire
    E.alife_create_item=function() error("duplicate backpack creation") end
    E.hide_hud_inventory=function() hide() end
    actor.character_name=function()return "Test" end
    pack.condition=function()return .61 end
    pack.upgrade="carry"
    local base=assert(gui.it_pack_actions)
    base.equip=function(_,o)actor:make_item_active(o)end
    base.remove=function(_,o)actor:move_to_ruck(o)end
    function gui:On_Item_Update() self.update_info=true end
    local function frame(ms)
        tick=tick+(ms or 50)
        fire("actor_on_update")
        if gui.open then
            if gui.update_info then gui.update_info=false; a:Reinit(ruck) end
            a:Update()
        end
    end
    local function open()
        gui.mode="inventory"
        gui.update_info=nil
        a:Reinit(ruck)
        show()
        frame()
        s=a.inventory_tetris_state
        assert(s.live and s.board)
    end
    local function settle()
        for i=1,16 do
            world:flush()
            frame()
            if not tx.busy() and #world.queue==0 then frame();return end
        end
        error("backpack transfer still pending")
    end
    local function reload_state()
        local save={}
        fire("save_state",save)
        fire("load_state",save)
        fire("actor_on_first_update")
        return save
    end
    local function mass()
        local total=slots[13] and slots[13]:weight() or 0
        for _,item in ipairs(ruck) do total=total+item:weight() end
        return total
    end
    local weight=mass()
    local function whole()
        assert(math.abs(mass()-weight)<.0001,"load mass "..mass().." expected "..weight)
        assert(gear.rig_id()==413 and access.accessible(ammo) and access.accessible(bandage))
        assert(not access.ready_mag(mag) and not access.accessible(med))
        assert(store.count(412)==2 and store.record(412).items[414].x==2)
    end
    local function pos(o,x,y,where,w,h)
        return {sec=o:section(),x=x,y=y,w=w or 1,h=h or 1,rig=where==true,pocket=where=="pocket",manual=true}
    end
    local seed={inventory_tetris={version=4,cols=18,rig_rows=3,worn={id=412,sec=sm:section()},items={
        [414]=pos(med,2,3,true),[22]=pos(mag,4,3,true),[415]=pos(ammo,1,1,"pocket"),
        [417]=pos(loose,10,3,false),[416]=pos(bandage,12,2,false)
    }}}
    carried[22]=mb.mags_storage[22]
    fire("load_state",seed)
    fire("actor_on_first_update")
    open()
    assert(E.inventory_tetris_rigs.change(a,s,worn))
    settle()
    assert(store.count(412)==2 and lookup(416))
    local it=lookup(416)
    active_bag=a
    start(it.x,it.y,false)
    release(6,3,true,true)
    whole()
    local function equip(o)
        assert(gui:Action_Equip(o,"actor_bag")~=false)
        settle()
        assert(slots[13]==o)
    end
    playing=true
    assert(not gui:Action_Equip(spare,"actor_bag") and not tx.busy())
    assert(not E.inventory_tetris_rigs.change(a,s,nil) and not tx.busy())
    assert(E.inventory_tetris_release.use() and not tx.busy() and slots[13]==pack)
    playing=false
    E.liz_fdda_redone_consumables={check_ready=function(cell)
        if cell.container.ID=="actor_bag" and cell.ID==417 then return 123 end
    end}
    assert(E.inventory_tetris_release.use() and not tx.busy() and not marker and slots[13]==pack)
    assert(not gui:Action_Equip(spare,"actor_bag") and not tx.busy() and slots[13]==pack)
    E.liz_fdda_redone_consumables=nil
    print("PASS pending FDDA cargo blocks Quick Release and backpack swap before any transfer")
    assert(gui:Action_Equip(spare,"actor_bag")~=false)
    frame()
    assert(tx.busy())
    -- A refresh can run between actor and GUI updates. The item layer
    -- must stay hidden even before the next Inventory Tetris callback.
    a:Reinit(ruck)
    assert(not a.st:IsShown() and a:IsShown())
    frame()
    assert(not a.st:IsShown())
    settle()
    assert(a.st:IsShown() and not s.staged and slots[13]==spare)
    gui.tg_info=true
    a:Reinit(ruck)
    for i=1,40 do frame(); assert(not a.st:IsShown()) end
    gui.tg_info=nil
    frame()
    assert(a.st:IsShown() and s.board and not s.dirty)
    gui.tg_info=true
    a:Reinit(ruck)
    assert(not a.st:IsShown())
    hide()
    assert(a.st:IsShown() and not s.staged)
    gui.tg_info=nil
    open()
    for _,entry in ipairs(s.board.items) do
        assert(s.native[entry.ci] and entry.ci.cell.y>=s.panes[layout.location(entry)].top)
    end
    print("PASS slot swap during native redraw, delayed projection for two seconds and magazine action guards")
    assert(store.count(410)==2 and store.record(410).items[417].x==10)
    assert(sm:parent()==world.boxes[store.record(410).box] and med:parent()==world.boxes[store.record(412).box])
    assert(not lookup(412) and lookup(410) and lookup(418) and lookup(419))
    assert(math.abs(pack:weight()-4.9)<.0001)
    local function container_tests()
        local texture=E.utils_xml.get_icons_texture
        E.utils_xml.get_icons_texture=function() return "ui_test_icons" end
        local storage=E.inventory_tetris_containers
        local function popup()
            menu.clicked=assert(right_click(pack).st_it_open)
            U.UICellProperties.OnListItemDbClicked(menu)
            assert(not menu:IsShown())
            frame()
            return assert(s.window)
        end
        -- Reopen the same real window pool at both zoom limits. A loaded
        -- Smersh still occupies its full footprint when drawn at 65%.
        for _,case in ipairs({{3/8,160,750,650},{24/43,70,4,4},{5/6,131,75,75}}) do
            hide()
            local aspect,zoom,x,y=unpack(case)
            ratio,icon.ratio=aspect,aspect
            config["inventory_tetris/kit/window_scale"]=zoom
            config["inventory_tetris/kit/window_x"],config["inventory_tetris/kit/window_y"]=x,y
            config["inventory_tetris/kit/icon_scale"]=65
            open()
            local pane=popup()
            local shell
            for _,item in ipairs(pane.board.items) do if item.ids[1]==412 then shell=item end end
            assert(shell and not shell.rotated)
            local function point(col,row)
                mouse_x=pane.x+pane.left+(col-.5)*pane.dx
                mouse_y=pane.y+pane.top+(row-.5)*pane.dy
                a:Update()
            end
            local function close(v,expected) assert(math.abs(v-expected)<.001) end
            close(pane.x,math.min(x,1020-pane.width))
            close(pane.y,math.min(y,764-pane.height))
            close(pane.dy,math.min(s.panes[false].dy*zoom/100,4.38*zoom/(18*aspect),560/9))
            point(shell.x+1,shell.y+2)
            key(1,true)
            assert(pane.drag.dx==1 and pane.drag.dy==2)
            key(19,true);key(19,false)
            assert(pane.drag.rotated and pane.drag.dx==0 and pane.drag.dy==1)
            point(6,2)
            local ghost=pane.ui.ghost
            assert(pane.mark.shown and pane.mark.rgb[2]==98)
            close(ghost.x+ghost.w/2,pane.x+pane.mark.x+pane.mark.w/2)
            close(ghost.y+ghost.h/2,pane.y+pane.mark.y+pane.mark.h/2)
            close(ghost.w,2*pane.dy*.65)
            close(ghost.h,3*pane.dy*.65)
            key(1,false);frame()
            assert(shell.x==6 and shell.y==1 and shell.rotated)
            local icon=pane.icons[shell]
            close(icon.x+icon.w/2,pane.left+6.5*pane.dx)
            close(icon.y+icon.h/2,pane.top+pane.dy)
            close(icon.w,ghost.w)
            assert(storage.move(pane.view,shell,1,1,false))
            pane.board=nil
            frame()
        end
        hide()
        ratio,icon.ratio=.75,.75
        config["inventory_tetris/kit/window_x"],config["inventory_tetris/kit/window_y"]=25,122
        config["inventory_tetris/kit/icon_scale"],config["inventory_tetris/kit/window_scale"]=100,100
        open()
        print("PASS rotated loaded Smersh and ghost in zoomed windows, both screen edges and minimum artwork")
        local w=popup()
        local function point(x,y)
            mouse_x=w.x+w.left+(x-.5)*w.dx
            mouse_y=w.y+w.top+(y-.5)*w.dy
            a:Update()
        end
        local function nested(id)
            for _,item in ipairs(w.board.items) do
                if item.ids[1]==id then return item end
            end
        end
        local function enter_sm()
            local it=assert(nested(412))
            point(it.x,it.y)
            key(2,true);key(2,false)
            frame()
            assert(#w.view.path==2 and w.board.capacity==19)
            assert(nested(414) and nested(22) and not lookup(414))
        end
        local function click(x,y)
            mouse_x,mouse_y=x,y
            key(1,true);key(1,false)
            frame()
        end
        local function leave()
            click(w.x+w.width-15,w.y+11)
            assert(not s.window and not storage.opened())
        end
        local function move_window()
            mouse_x,mouse_y=w.x+90,w.y+11
            key(1,true)
            mouse_x,mouse_y=798,90
            frame()
            key(1,false)
            assert(w.x>500)
        end
        assert(gear.rig_id()==413 and slots[13]==spare and w.board.capacity==162)
        assert(storage.locked(410) and not storage.locked(411))
        assert(gui:Action_Drop(pack,"actor_bag")==false and gui:Action_Equip(pack,"actor_bag")==false)
        assert(not gui:IT_CanOpen(pack,"npc_bag") and not gui:IT_CanOpen(worn,"actor_bag"))
        assert(not gui:IT_CanOpen(spare,"actor_equ") and not gui:IT_CanOpen(quest,"actor_bag"))
        assert(nested(417) and not nested(414) and not nested(22))
        local shell=nested(412)
        point(shell.x,shell.y)
        key(1,true); key(19,true);key(19,false)
        assert(w.drag.rotated)
        point(12,2)
        assert(w.mark.shown and w.mark.rgb[2]==222) -- overlaps the tool at 10,3
        -- Both tile windows have a top-left origin. Check the actual
        -- heading pivot, with the popup offsets applied only to the ghost.
        local function anchored(win,cx,cy)
            assert(win.shown and win.angle_enabled and win.angle==-math.pi/2)
            assert(math.abs(win.x+win.w/2-cx)<.001 and math.abs(win.y+win.h/2-cy)<.001)
            assert(math.abs(win.w-2*w.dy)<.001 and math.abs(win.h-3*w.dy)<.001)
        end
        for _,aspect in ipairs({5/9,1,.75}) do
            if aspect~=w.ratio then
                if w.drag then key(12,true); key(12,false) end
                s.ratio=aspect
                frame()
                point(shell.x,shell.y)
                key(1,true); key(19,true);key(19,false)
            end
            point(13,2) -- stay inside Combat's central bay and clear of #417
            assert(w.drag and w.drag.rotated and w.mark.shown and not w.icons[shell].shown)
            anchored(w.ui.ghost,w.x+w.mark.x+w.mark.w/2,w.y+w.mark.y+w.mark.h/2)
            key(1,false);frame()
            assert(nested(412).rotated and store.record(410).items[412].rotated)
            anchored(w.icons[shell],w.left+(shell.x-1+1.5)*w.dx,w.top+(shell.y-1+1)*w.dy)
            if aspect~=.75 then
                assert(storage.move(w.view,shell,1,1,false))
                w.board=nil
                frame()
            end
        end
        E.utils_xml.get_icons_texture=texture
        print("PASS rotated 2x3 window art and drag pivot at 3840x1600, 4:3 and 16:9")
        assert(#world.queue==0)
        enter_sm()
        move_window()
        assert(storage.locked(412) and not storage.accepts_item(w.view,lookup(410)))
        point(2,3);key(1,true);point(3,3);key(1,false)
        assert(nested(414).x==2 and not tx.busy()) -- hole
        point(2,3);key(1,true);point(4,3);key(1,false)
        assert(nested(414).x==2 and not tx.busy()) -- occupied
        point(2,3);key(1,true);point(6,3);key(1,false);frame()
        assert(nested(414).x==6 and not tx.busy() and #world.queue==0)
        click(w.x+20,w.y+12)
        assert(#w.view.path==1 and nested(412).rotated)
        leave()
        hide()
        reload_state()
        open()
        w=popup()
        assert(nested(412).rotated)
        enter_sm()
        move_window()
        assert(nested(414).x==6)
        assert(not access.accessible(med) and not access.ready_mag(mag))
        local function withdraw(x,y,tx1,ty1,where)
            point(x,y);key(1,true)
            assert(w.drag)
            hover(tx1,ty1,where)
            key(1,false)
            assert(tx.busy())
            frame()
            assert(#world.queue==1)
        end
        local function deposit(id,x,y)
            local it=assert(lookup(id))
            start(it.x,it.y,layout.location(it))
            point(x,y);key(1,false)
            assert(not s.drag and not a.hold.idx and not gui.item_in_hold and tx.busy())
            settle()
        end
        withdraw(6,3,2,3,true)
        settle()
        assert(not nested(414) and lookup(414).rig and access.accessible(med))
        assert(store.count(412)==1 and store.count(410)==2 and math.abs(pack:weight()-4.8)<.0001)
        assert(math.abs(mass()-weight)<.0001 and not access.ready_mag(mag))
        deposit(414,2,3)
        assert(nested(414) and not lookup(414) and store.record(412).items[22].ready)
        assert(math.abs(pack:weight()-4.9)<.0001)
        whole()
        playing=true
        assert(not storage.transfer(a,s,w.view,nested(22),false,4,3,false,true))
        assert(not tx.busy() and not next(world.queue))
        playing=false
        withdraw(4,3,4,3,true)
        room=false
        settle()
        room=true
        assert(nested(22) and not lookup(22) and store.record(412).items[22].ready and not carried[22])
        whole()
        print("PASS nested Smersh magazine guard and lost pouch capacity restore original locker, parent weight and readiness")
        withdraw(4,3,4,3,true)
        settle()
        assert(lookup(22).rig and access.ready_mag(mag) and carried[22])
        deposit(22,4,3)
        assert(not carried[22] and store.record(412).items[22].ready)
        whole()
        print("PASS open stowed backpack and Smersh via native menu, rotate, navigate, save/load, take and return medicine and magazine, recursive weight")
        withdraw(2,3,2,3,true)
        world:flush()
        hide()
        local interrupted=reload_state()
        assert(interrupted.inventory_tetris_storage.job.kind=="cargo")
        settle()
        assert(not storage.opened() and med:parent()==world.boxes[store.record(412).box])
        open()
        whole()
        w=popup()
        enter_sm()
        move_window()
        withdraw(2,3,2,3,true)
        table.remove(world.queue)
        frame(6100)
        settle()
        whole()
        assert(nested(414) and not lookup(414))
        -- The engine may deliver a request after the timeout. A server
        -- and actor receipt must then remove only that authorized ID.
        withdraw(2,3,2,3,true)
        frame(6100)
        frame()
        assert(not tx.busy() and #world.queue==1 and store.record(412).awaiting[414])
        world:flush()
        gui:On_Item_Update()
        frame(400)
        frame(400)
        assert(not nested(414) and store.count(412)==1 and lookup(414))
        assert(not store.record(412).awaiting and math.abs(pack:weight()-4.8)<.0001)
        deposit(414,2,3)
        whole()
        local key0=world.tags[410]
        world.tags[410]=-1
        assert(not storage.move(w.view,nested(414),6,3,false))
        frame()
        assert(not storage.opened() and not s.window and not tx.busy())
        world.tags[410]=key0
        w=popup()
        enter_sm()
        point(2,3);key(1,true)
        key(12,true);key(12,false)
        key(1,false)
        assert(not w.drag and #w.view.path==2 and #world.queue==0)
        key(12,true);key(12,false);frame()
        assert(#w.view.path==1 and nested(412))
        key(12,true);key(12,false);frame()
        assert(not s.window and not storage.opened() and gui.open)
        whole()
        print("PASS nested load recovery, refused and late withdrawals, stale ancestor token, Esc cancellation and navigation")
    end
    config["inventory_tetris/windows/max_open"]=1
    container_tests()
    config["inventory_tetris/windows/max_open"]=4
    assert(not E.ui_hud_dotmarks.deploy_backpack(410))
    assert(E.ui_hud_dotmarks.pick_up_backpack(990)==990)
    assert(not E.item_backpack.menu_stash(pack) and not E.item_backpack.menu_stash(spare))
    whole()
    hide()
    sm:set_weight(2.1)
    pack:set_weight(2)
    local old=reload_state()
    whole()
    assert(old.inventory_tetris_storage.records[410].count==2)
    open()
    equip(pack)
    assert(lookup(417).x==10 and lookup(417).y==3 and lookup(412) and not store.record(410))
    whole()
    print("PASS identical backpack swap, loaded Smersh, exact mass after reset, pockets, worn rig, quest and utility")
    world.refuse_slot=true
    gui:Action_Equip(spare,"actor_bag")
    frame();world:flush();frame();frame(6100)
    settle()
    assert(slots[13]==pack and lookup(417).x==10)
    world.refuse_slot=nil
    whole()
    gui:Action_UnEquip(pack,"actor_equ")
    settle()
    assert(not slots[13] and store.count(410)==2 and s.review)
    equip(pack)
    whole()
    actor:make_item_active(spare)
    frame();settle()
    assert(store.count(410)==2 and slots[13]==spare)
    actor:make_item_active(pack)
    frame();settle()
    whole()
    hide()
    print("PASS refused slot rollback, context unequip and direct native slot events")
    do
        open()
        gui:Action_Equip(spare,"actor_bag")
        frame();world:flush();frame()
        assert(slots[13]==spare and tx.busy())
        hide()
        reload_state();frame();world:flush()
        local native,requests=actor.make_item_active,0
        actor.make_item_active=function(self,obj)
            assert(obj==pack)
            requests=requests+1
        end
        frame()
        assert(requests==1)
        local saved=reload_state()
        assert(saved.inventory_tetris_storage.job.undo_requested)
        frame()
        assert(requests==1 and tx.busy() and #world.queue==0)
        actor.make_item_active=native
        actor:make_item_active(pack)
        settle()
        assert(slots[13]==pack and sm:parent()==actor and loose:parent()==actor)
        whole()
        print("PASS second reload during delayed equipment undo preserves a single native slot request")
    end
    -- Saving before the handover has started must never initiate a new release.
    for steps=0,1 do
        fire("actor_on_item_use",qr)
        if steps>0 then
            frame()
            assert(not slots[13] and pack:parent()==actor)
            objs[410]=nil
        end
        reload_state()
        if steps>0 then
            frame(550)
            assert(tx.busy() and not slots[13] and #world.queue==0)
            objs[410]=pack
        end
        settle()
        assert(not marker and slots[13]==pack and #world.queue==0 and not tx.busy())
        whole()
    end
    print("PASS save during Quick Release allocation and slot removal cancels before handover")
    do
        local alive=actor.alive
        fire("actor_on_item_use",qr)
        frame();frame()
        world:flush()
        function actor:alive() return false end
        frame(8000)
        assert(tx.busy() and #world.queue==0 and not marker and loose:parent()==actor)
        actor.alive=alive
        settle()
        assert(slots[13]==pack and not marker and sm:parent()==actor)
        frame(6100)
        whole()
        -- No new stash may be created from a tree with a stale inner locker.
        local locker=store.record(412).box
        local key=world.tags[locker]
        world.tags[locker]=-1
        fire("actor_on_item_use",qr)
        assert(not tx.busy() and #world.queue==0 and slots[13]==pack and not marker)
        world.tags[locker]=key
        print("PASS death after private backpack delivery, rollback on recovery and stale nested token refusal")
    end
    -- Save after the original pack and one child moved. The public stash
    -- must be rolled back, without cloning either the rig or backpack.
    fire("actor_on_item_use",qr)
    frame();frame()
    assert(#world.queue==1 and world.queue[1].item==pack)
    world:flush()
    frame()
    assert(#world.queue==2)
    world:deliver()
    world.queue={}
    local during=reload_state()
    assert(during.inventory_tetris_storage.job.kind=="release")
    -- Both reverse requests can outlive a second load. Keep the actual
    -- engine queue this time and reject a duplicate before delivery.
    for _,private in ipairs({true,false}) do
        frame()
        assert(#world.queue==1 and (world.queue[1].item==pack)==private)
        local pending=world.queue[1]
        assert(reload_state().inventory_tetris_storage.job.phase=="rollback")
        frame()
        assert(#world.queue==1 and world.queue[1]==pending,"Quick Release replayed a pending return")
        world:flush()
    end
    settle()
    assert(not marker and pack==slots[13] and loose:parent()==actor and sm:parent()==actor)
    whole()
    print("PASS mid-release save reverses confirmed public and private transfers exactly once")
    local function deploy()
        fire("actor_on_item_use",qr)
        fire("actor_on_item_use",qr)
        assert(tx.busy())
        settle()
        local r=assert(store.record(assert(marker)))
        local public=world.boxes[marker]
        assert(not slots[13] and pack:parent()==world.boxes[r.box] and r.count==1)
        assert(public.children[412]==sm and public.children[417]==loose)
        assert(not public.children[414] and not public.children[410] and not public.children[413])
        assert(data.player_created_stashes[marker]==pack:section() and store.count(412)==2)
        assert(ammo:parent()==actor and bandage:parent()==actor and quest:parent()==actor and qr:parent()==actor)
        return public
    end
    local public,resume_search=dofile("tests/retrieval_storage.lua")(E,loose,pack,reload_state,deploy,whole,callbacks.on_before_key_press)
    local id=marker
    local saved=reload_state()
    assert(saved.inventory_tetris_storage.records[id].phase=="live")
    public:transfer_item(loose,actor)
    world:flush()
    frame(500)
    assert(marker==id and not slots[13] and not tx.busy())
    gui.mode,gui.npc_id="loot",id
    local before=#drops
    a:Reinit(ruck)
    show()
    frame()
    assert(s.review and s.review.reclaim and #s.review.drop==0)
    public:transfer_item(sm,actor)
    world:flush()
    frame()
    settle()
    assert(not gui.open and #drops==before)
    gui.mode,gui.npc_id="inventory",nil
    assert(not marker and not store.record(id) and not data.player_created_stashes[id])
    assert(pack==slots[13] and pack:condition()==.61 and pack.upgrade=="carry")
    resume_search()
    print("PASS wheel and quick-slot searches interrupted by reload and Quick Release, stale callback after nested reclaim")
    whole()
    open()
    assert(lookup(417).x==10 and lookup(417).y==3)
    hide()
    print("PASS GAMMA Quick Release, partial public loot, save, original backpack return and loaded Smersh")
    public=deploy()
    actor:move_to_slot(spare,13)
    frame()
    do
        local dots=E.ui_hud_dotmarks
        local r=store.record(marker)
        local key=world.tags[r.pack]
        world.tags[r.pack]=-1
        dots.pick_up_backpack(marker)
        assert(#world.queue==0 and not r.request,"Dot Marks accepted a stale backpack")
        world.tags[r.pack]=key
        public.children[412]=nil
        dots.take_all_from_box(marker)
        assert(#world.queue==0 and not r.request,"Dot Marks took a partial list")
        public.children[412]=sm
        local sim=E.alife
        E.alife=function() return {get_children=function() error("server streaming") end} end
        dots.pick_up_backpack(marker)
        assert(#world.queue==0 and not r.request,"failed server scan permitted pickup")
        E.alife=sim
        if dots.try_init_search_anim then
            dots.delay=true
            dots.pick_up_backpack(marker)
            assert(dots.resume and #world.queue==0)
            dots.delay=nil
            world.tags[r.pack]=-1
            dots.resume()
            assert(#world.queue==0,"delayed search took contents from a changed release")
            world.tags[r.pack]=key
            dots.resume=nil
            print("PASS Interaction Dot Marks animation rechecks release identity and public membership")
        end
    end
    E.ui_hud_dotmarks.pick_up_backpack(marker)
    assert(#world.queue==2)
    world:flush()
    frame()
    settle()
    assert(slots[13]==spare and pack:parent()==actor and not marker and created==2)
    whole()
    open()
    assert(E.inventory_tetris_rigs.change(a,s,sm))
    settle()
    assert(gear.rig_id()==412 and access.accessible(med) and access.ready_mag(mag))
    assert(lookup(414).x==2 and lookup(414).y==3 and carried[22]==mb.mags_storage[22])
    hide()
    print("PASS Dot Marks pickup, replacement pack stays equipped, recovered nested rig restores medicine and magazine")
    -- Move all pack cargo into an ordinary stash. An empty Quick
    -- Release stash must remain available until deliberately claimed.
    local other={id=function()return 455 end,children={}}
    for id in pairs(E.inventory_tetris_packs.contents()) do actor:transfer_item(objs[id],other) end
    world:flush()
    fire("actor_on_item_use",qr)
    settle()
    frame(500)
    assert(marker and not slots[13] and world.boxes[marker]:is_inv_box_empty())
    gui.npc_id=marker
    gui:LMode_TakeAll()
    settle()
    assert(slots[13]==spare and not marker and created==3)
    gui.npc_id=nil
    print("PASS empty Quick Release stays marked until Take All")
    fire("actor_on_item_use",qr)
    settle()
    local reclaimed=marker
    E.inventory_tetris_release.request(reclaimed)
    frame();frame()
    assert(#world.queue==1 and world:deliver()==spare)
    assert(reload_state().inventory_tetris_storage.job.phase=="retrieve")
    frame()
    assert(not tx.busy() and not marker and slots[13]==spare and #world.queue==0)
    assert(not data.player_created_stashes[reclaimed] and not world.boxes[reclaimed])
    print("PASS save between confirmed backpack receipt and marker removal does not send the pack back")
    do
        -- Someone adds an item after the shell's return was requested.
        -- A confirmed return to the locker consumes the prior receipt.
        fire("actor_on_item_use",qr)
        settle()
        local id=assert(marker)
        local stash=world.boxes[id]
        E.inventory_tetris_release.request(id)
        frame();frame()
        assert(#world.queue==1 and world:deliver()==spare)
        actor:transfer_item(quest,stash)
        world:flush()
        reload_state();frame()
        assert(#world.queue==1 and world.queue[1].item==spare and world.queue[1].to:id()==store.record(id).box)
        reload_state();frame()
        assert(#world.queue==1)
        settle()
        assert(marker==id and not store.record(id).return_pending)
        stash:transfer_item(quest,actor);world:flush();frame(500);settle()
        assert(not marker and slots[13]==spare and #world.queue==0)
        print("PASS new public loot during return, interrupted reversal and verified second reclaim")
    end
    local function loot_tests(popup,automatic,sample,trial)
        local storage=E.inventory_tetris_containers
        local clinical,armor=obj(800,"it_case_medical",1),obj(801,"it_case_armor",1)
        local model=sample and "it_rig_"..sample[1] or "it_rig_smersh"
        local rig=obj(802,model,sample and case_params[model].inv_weight or 2)
        local satchel=obj(803,trial or "equ_military_pack",trial and E.SYS_GetParam(2,trial,"inv_weight",1.5) or 1.5)
        local m1,m2,m3=obj(804,"medkit",.1),obj(805,"medkit",.1),obj(806,"medkit",.1)
        local tool,aid,food=obj(807,"tool",.25),obj(808,"bandage",.15),obj(809,"water",.4)
        local pair={obj(810,"medkit",.1),obj(811,"medkit",.1)}
        local spare_sec=automatic=="endurance" and (not arg[6] or tonumber(arg[6])%2==1)
            and "it_rig_assault_mk2" or "it_rig_smersh"
        local spare_rig,clip=obj(812,spare_sec,1.9),obj(813,"mag",.25)
        local reader=mb.get_data
        local clip_data={section="mag",loaded={"ammo","other_ammo","ammo"},mark="ap",is_weapon=false}
        mb.get_data=function(n) if n==813 then return clip_data end end
        local pack=slots[13]
        ruck={clinical,armor,rig,satchel,m1,m2,m3,tool,aid,food,pair[1],pair[2],spare_rig,clip}
        local found=trial and trial:match("^it_pack_") and automatic=="endurance"
        if found then assert(table.remove(ruck,4)==satchel) end
        if automatic=="endurance" and arg[4]=="backpacks" then assert(table.remove(ruck,2)==armor) end
        if automatic=="hips" or automatic=="field_cycle" then
            for i,sec in ipairs({"it_case_hip","it_hip_light","it_hip_trail","it_hip_cartridge","it_case_hip",
                "ammo_9x18_fmj","ammo_9x18_fmj","medkit","medkit","bandage","ammo_9x18_fmj"}) do
                local item=obj(813+i,sec,i<=5 and case_params[sec].inv_weight or .16)
                if not (automatic=="hips" and arg[4]=="backpacks" and i<=4) then ruck[#ruck+1]=item end
            end
        elseif automatic=="groups" then
            ruck={m1,m2,m3,tool,aid,food,pair[1],pair[2],clip,rig,satchel,
                obj(814,"ammo"),obj(815,"ammo"),obj(816,"medkit",.8),obj(817,"medkit",.8),
                obj(819,"mag"),obj(820,"mag"),obj(821,"it_hip_light",.2)}
        elseif automatic=="selection" then
            ruck={m1,m2,m3,tool,aid,food,pair[1],pair[2],clip,rig,clinical,
                obj(814,"ammo"),obj(815,"ammo"),obj(816,"medkit"),obj(817,"medkit"),obj(818,"medkit")}
        elseif automatic=="loot_fit" then
            ruck={m1,m2,m3,tool,aid,food,pair[1],pair[2],clip,obj(814,"part"),obj(815,"part")}
        elseif automatic=="stacking" then
            for i,sec in ipairs({"it_case_parts","part","part","part","it_case_magazine","mag",
                "matches","matches","box_matches","box_matches","box_matches","box_matches",
                "ammo_9x18_fmj","ammo_9x18_fmj","ammo_9x18_fmj","it_case_ammo","it_case_hip",
                "bandit_patch","bandit_patch","stalker_patch","stalker_patch"}) do
                ruck[#ruck+1]=obj(813+i,sec,.2)
            end
        elseif automatic=="sizes" then
            ruck[#ruck+1]=obj(814,"it_case_ammo",.2)
            for id=815,822 do ruck[#ruck+1]=obj(id,"ammo_9x19_ap",.2) end
        elseif automatic=="lockers" then
            for id=814,816 do ruck[#ruck+1]=obj(id,"it_case_food_small",.2) end
            for id=817,819 do ruck[#ruck+1]=obj(id,"beans",.32) end
        elseif automatic=="pickups" then
            for id=814,816 do ruck[#ruck+1]=obj(id,"it_case_ammo",.2) end
            for id=817,829 do ruck[#ruck+1]=obj(id,"ammo",.2) end
        elseif automatic and automatic~="balance" then
            for i,sec in ipairs({"it_case_medical","it_case_magazine","it_case_ammo","ammo","it_case_ammo_large",
                "ammo","ammo","it_case_medical","medkit","medkit","medkit"}) do
                ruck[#ruck+1]=obj(813+i,sec,.2)
            end
        end
        -- These scenarios deliberately use the previous save's medkit
        -- stacks for partial withdrawals and rollback of grouped items.
        local legacy=automatic=="pouches" or automatic=="shortcuts" or automatic=="tooltips"
            or automatic==true or not automatic
        fire("load_state",legacy and {inventory_tetris={version=4}} or {})
        world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
        world.online,world.defer_take_callback=true,true
        fire("actor_on_first_update")
        local initial=mass()
        local function source(dead,list)
            local se=E.alife_create("inv_backpack",{y=25},11,22)
            local npc=world.boxes[se.id]
            npc.dead=dead
            function npc:section() return dead and "stalker" or "stash" end
            function npc:alive() return false end
            if dead then
                npc.iterate_inventory=npc.iterate_inventory_box
                npc.iterate_inventory_box=nil
            end
            for _,o in ipairs(list) do actor:transfer_item(o,npc) end
            world:flush()
            return npc
        end
        local stash=source(false,{m1,m2,m3,tool})
        local body=source(true,{aid,food,pair[1],pair[2],clip})
        local src=gui.CC.npc_bag
        local veto,hidden,notifications=nil,nil,{}
        local cfg=E.inventory_tetris_profiles.loot_config()
        local isbox,search=E.IsInvbox,E.zzzz_loot_searching
        local mode=gui.Item_On_Mode
        E.zzzz_loot_searching={is_item_hidden=function(owner,id) return id==hidden end}
        E.IsInvbox=function(o) return not o.dead end
        I.IsInvbox=E.IsInvbox
        I.SendScriptCallback=function(name,...)
            if name=="ActorMenu_on_item_before_move" then
                local flags,_,o=...
                if o:id()==veto then flags.ret_value=false end
            elseif name=="actor_on_item_take_from_box" then
                local _,o=...
                notifications[o:id()]=(notifications[o:id()] or 0)+1
            end
            fire(name,...)
        end
        I.get_object_by_id=function(id) return objs[id] end
        execute(method(inv,"UIInventory:On_Item_Exchange"),I,"native loot transfer")
        function gui:GetPartner() return objs[self.npc_id] end
        function gui:Item_On_Mode(m,b) return m=="move" and (b=="npc_bag" or b=="actor_bag") end
        function gui:ParseInventory(who,_,dict)
            local t={}
            for _,o in pairs(who==actor and ruck or who.children) do t[dict and o:id() or #t+1]=o end
            return t
        end
        gui.flags,gui.bag_id={}, {actor_bag=1,npc_bag=2}
        local function loot(npc)
            if gui.open then hide() end
            gui.mode,gui.npc_id,gui.npc_is_box="loot",npc:id(),not npc.dead
            gui.holding_ctrl,gui.update_info,gui.item_in_hold=false,nil,false
            src.prof:Show(true)
            src.stack=true
            src:Reinit(gui:ParseInventory(npc))
            a:Reinit(ruck)
            show()
            frame()
            src:Update()
            s=a.inventory_tetris_state
            assert(s.live and s.board)
        end
        local function drag(id,all,u,v)
            active_bag,mouse_x,mouse_y=src,3,7
            if all then key(8,true) end
            local index=assert(src.indx_id[id])
            if u then
                local cell=src.cell[index].cell
                local pos=cell:GetWndPos()
                mouse_x,mouse_y=src.st.ox+pos.x+cell:GetWidth()*u,src.st.oy+pos.y+cell:GetHeight()*v
            end
            src.hover.idx=index
            key(1,true)
            src.hover.idx=false
            assert(s.loot and s.loot.index==index,("missed #%d at %g,%g, popup %s,%s"):format(
                id,mouse_x,mouse_y,tostring(s.window and s.window.x),tostring(s.window and s.window.y)))
            return s.loot.stack[1]
        end
        local function aim(id)
            local it=assert(lookup(id))
            hover(it.x,it.y,layout.location(it))
        end
        local function point(x,y)
            local w=s.window
            mouse_x=w.x+w.left+(x-.5)*w.dx
            mouse_y=w.y+w.top+(y-.5)*w.dy
            active_bag=a
            a:Update()
        end
        local function drop(n)
            local reason=s.loot.last and s.loot.last.reason
            key(1,false)
            if gui.holding_ctrl then key(8,false) end
            assert(not gui.holding_ctrl and not a.scroll_pause and not src.scroll_pause)
            assert(not src.hold.idx and not gui.item_in_hold and not s.loot)
            assert((not not tx.busy())==(n>0) and #world.queue==n,reason or tx.status() or "missing job")
            for _,e in ipairs(world.queue) do assert(e.to==actor and e.from==gui:GetPartner()) end
        end
        local function refresh()
            gui:LMode_RefreshInventories()
            gui.update_info=false
            frame()
        end
        local function intact()
            local lines,issues=E.inventory_tetris_diagnostics.report()
            assert(issues==0,table.concat(lines,"\n"))
            for id,r in store.records() do assert(store.intact(r),id) end
            for _,list in ipairs({{803,801},{801,802},{803,800}}) do
                local parent,id=unpack(list)
                local r=assert(store.record(parent))
                assert(r.items[id] and world.boxes[r.box].children[id]==objs[id])
            end
        end
        local function exercise(path,trade_test)
            local take=method(inv,"UIInventory:LMode_TakeAll")
            local hf=io.open(root.."245- Hideout Furniture - Aoldri/gamedata/scripts/hf_monkeypatches.script","rb")
            if hf then
                take=method(hf:read("*a"):gsub("\r","").."\n","ui_inventory.UIInventory:LMode_TakeAll")
                    :gsub("function ui_inventory%.UIInventory","function UIInventory")
                hf:close()
            end
            execute(take:gsub("LMode_TakeAll","test_take_all"),I,"native Take All")
            dofile(path)({E=E,U=U,actor=actor,gui=gui,a=a,objs=objs,menu=menu,storage=storage,upstream=upstream,sample=sample,found=found,
                field_cycle=automatic=="field_cycle",
                method=method,execute=execute,obj=obj,trade=trade_test,
                stash=stash,body=body,tx=tx,store=store,slots=slots,pack=pack,world=world,mb=mb,qr=qr,
                loot=loot,open=open,popup=popup,point=point,key=key,hover=hover,frame=frame,refresh=refresh,carried=carried,
                start=start,release=release,drag=drag,cursor=function(panel,x,y)
                    active_bag,mouse_x,mouse_y=panel and src or a,x,y
                    a:Update()
                end,
                reload=reload_state,hide=hide,settle=settle,fire=fire,lookup=lookup,mass=mass,intact=intact,
                initial=initial,notifications=notifications,marker=function() return marker end,
                hidden=function(id) hidden=id end,veto=function(id) veto=id end})
            UI.test_take_all=nil
            mb.get_data=reader
            gui.ParseInventory,gui.update_info=nil,nil
            E.IsInvbox,E.zzzz_loot_searching,gui.Item_On_Mode=isbox,search,mode
        end
        if automatic then
            local get,ownership=src.GetObj,gui.Picker_Ownership
            src.GetObj=function(self,i)return objs[self.cell[i].ID] end
            gui.Picker_Ownership=function(_,bag,i)return bag,i end
            if automatic=="lockers" then
                exercise("tests/lockers.lua")
            elseif automatic=="actions" then
                exercise("tests/actions.lua")
            elseif automatic=="labels" then
                exercise("tests/labels.lua")
            elseif automatic=="loot_fit" then
                exercise("tests/loot_fit.lua",{config=config})
            elseif automatic=="stacking" then
                exercise("tests/stacking.lua",{bag=bag,config=config,show=show,I=I,point=function(cc,x,y)
                    active_bag,mouse_x,mouse_y=cc,x,y
                end})
            elseif automatic=="hips" or automatic=="field_cycle" then
                exercise("tests/hips.lua")
            elseif automatic=="pack_mounts" then
                exercise("tests/pack_mounts.lua")
            elseif automatic=="pouches" then
                exercise("tests/pouches.lua")
            elseif automatic=="roster" then
                exercise("tests/roster_storage.lua")
            elseif automatic=="balance" then
                exercise("tests/balance.lua")
            elseif automatic=="slot_drags" then
                config["inventory_tetris/kit/grid_scale"]=77
                config["inventory_tetris/kit/icon_scale"]=75
                config["inventory_tetris/kit/window_scale"]=133
                exercise("tests/slot_drags.lua")
                config["inventory_tetris/kit/grid_scale"],config["inventory_tetris/kit/icon_scale"],config["inventory_tetris/kit/window_scale"]=100,100,100
            elseif automatic=="sizes" then
                exercise("tests/footprint.lua")
            elseif automatic=="recovery" then
                exercise("tests/recovery.lua")
            elseif automatic=="endurance" then
                exercise("tests/endurance.lua")
            elseif automatic=="tooltips" then
                exercise("tests/tooltips.lua")
            elseif automatic=="bulk" then
                exercise("tests/bulk.lua")
            elseif automatic=="groups" then
                exercise("tests/groups.lua")
            elseif automatic=="selection" then
                exercise("tests/selection.lua",{config=config})
            elseif automatic=="sorting" then
                exercise("tests/sort_controls.lua")
            elseif automatic=="shortcuts" then
                exercise("tests/shortcuts.lua")
            elseif automatic=="pickups" then
                local fast=module("ish_fast_transfer")
                fast.key_state=function() return fast.shift and 1 or 0 end
                fast.CreateTimeEvent=function(_,_,_,fn) fast.batch=fn end
                execute(upstream("G.A.M.M.A. Fast Transfer fix","scripts/ish_fast_transfer.script"),fast,"GAMMA Fast Transfer")
                local original=C.On_Hover
                fast.on_game_start()
                fire("actor_on_first_update")
                exercise("tests/pickups.lua")
                C.On_Hover,E.ish_fast_transfer=original,nil
            else
                exercise("tests/distribution.lua")
            end
            src.GetObj,gui.Picker_Ownership=get,ownership
            return
        end
        loot(stash)
        drag(807);aim(800);drop(0)
        local held=drag(804)
        aim(800)
        local prior=world.server[held].parent_id
        world.server[held].parent_id=body:id()
        drop(0)
        world.server[held].parent_id=prior
        gui.npc_is_companion=true
        drag(804);aim(800);drop(0)
        gui.npc_is_companion=false
        hidden=804
        drag(804,true);hidden=nil;aim(800);drop(0)
        drag(804);aim(800);key(12,true);key(12,false);key(1,false)
        assert(not tx.busy() and not s.loot and not src.hold.idx and not next(world.queue))
        cfg.from_stashes=false
        drag(804);aim(800);drop(0)
        cfg.from_stashes=true
        drag(804,true)
        assert(#s.loot.stack==3)
        hidden=s.loot.stack[2]
        aim(800);drop(0)
        hidden=nil
        drag(804,true)
        veto=s.loot.stack[3]
        aim(800);drop(0)
        veto=nil
        assert(not store.record(800))
        local id=drag(804)
        aim(800);drop(1)
        assert(world:deliver():id()==id)
        fire("actor_on_update")
        assert(tx.busy() and #world.queue==0 and not notifications[id] and objs[id]:parent()==actor)
        refresh()
        assert(notifications[id]==1 and #world.queue==1)
        settle()
        assert(store.record(800).items[id] and store.count(800)==1 and not lookup(id))
        loot(stash)
        drag(id==804 and 805 or 804,true);aim(800);drop(2)
        world:deliver(2)
        refresh()
        assert(#world.queue==1 and tx.busy() and world.queue[1].from==stash)
        world:deliver()
        refresh();settle()
        for n=804,806 do
            assert(notifications[n]==1 and store.record(800).items[n] and not lookup(n))
        end
        print("PASS stash native mouse pickup, filter, hidden member, veto, single and out-of-order Ctrl stack, delayed refresh")
        hide()
        open()
        local function put(o,id,x)
            local v=popup(o)
            assert(storage.transfer(a,s,v,assert(lookup(id)),true,x,1,false,false))
            settle()
            E.inventory_tetris_window.close(s)
        end
        put(armor,802,1)
        put(satchel,801,1)
        put(satchel,800,8)
        hide()
        reload_state();intact()
        local function inside()
            local v=popup(satchel)
            assert(storage.enter(v,v.board.cells[1][1]))
            frame()
            assert(storage.enter(v,v.board.cells[1][1]))
            frame()
            return v
        end
        loot(body)
        local v=popup(satchel)
        cfg.nested_containers=false
        drag(808);point(8,1);drop(0)
        cfg.nested_containers=true
        cfg.closed_containers=false
        drag(808);point(8,1);drop(0)
        cfg.closed_containers=true
        cfg.from_corpses=false
        drag(808);point(8,1);drop(0)
        cfg.from_corpses=true
        drag(808);point(8,1);drop(1)
        hide()
        reload_state()
        frame()
        assert(#world.queue==1 and tx.busy() and world:deliver()==aid)
        settle()
        assert(store.record(800).items[808] and store.count(800)==4)
        reload_state();intact()
        loot(stash)
        inside()
        cfg.open_containers=false
        drag(807);point(3,2);drop(0)
        cfg.open_containers=true
        drag(807);point(3,2);drop(1)
        assert(world:deliver()==tool)
        refresh()
        assert(notifications[807]==1 and #world.queue==1)
        hide()
        assert(world:deliver()==tool)
        reload_state();settle()
        assert(tool:parent()==actor and store.count(802)==0 and tx.hold_drops())
        intact()
        open()
        hide()
        actor:transfer_item(tool,stash);world:flush()
        loot(stash)
        inside()
        local policy=E.inventory_tetris_profiles.case("it_case_armor")
        local limit=policy.max_weight
        policy.max_weight=store.record(801).weight+.30
        drag(807);point(3,2);drop(1)
        assert(world:deliver()==tool)
        tool:set_weight(.4)
        refresh();settle()
        assert(tool:parent()==actor and store.count(802)==0 and tx.hold_drops())
        tool:set_weight(.25)
        policy.max_weight=limit
        hide()
        reload_state();intact()
        actor:transfer_item(tool,stash);world:flush()
        loot(stash)
        inside()
        drag(807);point(3,2);drop(1)
        world:flush()
        hide()
        reload_state();settle()
        local pos=assert(store.record(802).items[807])
        assert(pos.x==3 and pos.y==2 and world.boxes[store.record(802).box].children[807]==tool)
        reload_state();intact()
        print("PASS body to closed nested case, stash to open Smersh inside armor inside pack, reload before and after pickup and during private storage")
        loot(body)
        inside()
        drag(810,true);point(4,1);drop(2)
        local received=world:deliver()
        local missed=table.remove(world.queue).item
        refresh()
        hide()
        reload_state()
        frame(cfg.pickup_timeout_ms+200)
        assert(not tx.busy() and tx.hold_drops() and received:parent()==actor and missed:parent()==body)
        assert(#world.queue==0 and store.count(802)==1)
        reload_state();intact()
        assert(tx.hold_drops())
        loot(body)
        inside()
        drag(missed:id());point(4,1);drop(1)
        world:flush();refresh();settle()
        assert(store.count(802)==2 and not notifications[missed:id()])
        hide()
        reload_state();intact()
        print("PASS lost native stack event, no replay or private partial deposit, saved hold, retry by ID")
        loot(body)
        local prior_data=clip_data
        clip_data=nil
        drag(813);aim(812);drop(0)
        clip_data=prior_data
        drag(813);aim(812);drop(1)
        world.queue={}
        frame(cfg.pickup_timeout_ms+200)
        assert(not tx.busy() and clip:parent()==body and not store.record(812))
        loot(body)
        drag(813);aim(812);drop(1)
        world:flush()
        carried[813]=clip_data
        refresh();settle()
        assert(clip:parent()==actor and carried[813]==clip_data and not store.record(812))
        carried[813]=nil
        hide()
        actor:transfer_item(clip,body)
        world:flush()
        loot(body)
        drag(813);aim(812);drop(1)
        world:flush();refresh();settle()
        assert(store.record(812).items[813] and not carried[813])
        hide()
        reload_state();intact()
        print("PASS unbound magazine, lost pickup, empty locker retirement, auto-carried refusal and exact magazine retry")
        body:transfer_item(food,actor)
        world:flush()
        open()
        hide()
        fire("actor_on_item_use",qr)
        settle()
        local qr_id=assert(marker)
        local public=world.boxes[qr_id]
        assert(satchel:parent()==actor and public.children[809]==food and not public.children[802])
        for n,o in pairs(public.children) do
            if n~=809 then public:transfer_item(o,actor) end
        end
        world:flush()
        frame(500)
        reload_state()
        assert(marker==qr_id and not slots[13])
        loot(public)
        inside()
        cfg.from_quick_release=false
        drag(809);point(6,1);drop(0)
        cfg.from_quick_release=true
        drag(809);point(6,1);drop(1)
        world:flush()
        tick=tick+550
        fire("actor_on_update")
        assert(marker==qr_id and not slots[13] and tx.busy() and not next(world.queue))
        refresh()
        frame(500)
        assert(marker==qr_id and not slots[13] and tx.busy() and notifications[809]==1)
        assert(#world.queue==1 and world.queue[1].item==food)
        world:flush()
        frame(500)
        assert(store.record(802).items[809] and marker==qr_id and not slots[13])
        hide()
        reload_state()
        frame(500);settle()
        assert(slots[13]==pack and not marker and not world.boxes[qr_id] and not store.record(qr_id))
        assert(not data.player_created_stashes[qr_id] and notifications[809]==1)
        reload_state();intact()
        assert(math.abs(mass()-initial)<.0001)
        print("PASS Quick Release last pickup waits for nested storage, one callback, exact saved pack, marker cleanup and total weight")
        open()
        hide()
        fire("actor_on_item_use",qr)
        settle()
        public=world.boxes[assert(marker)]
        assert(public.children[812]==spare_rig and not public.children[813])
        for n,o in pairs(public.children) do
            if n~=812 then public:transfer_item(o,actor) end
        end
        world:flush()
        frame(500)
        loot(public)
        popup(satchel)
        -- Move the window clear of the actual loot icon before grabbing it.
        mouse_x,mouse_y=s.window.x+80,s.window.y+10
        key(1,true)
        mouse_x,mouse_y=850,90
        frame()
        key(1,false)
        drag(812,false,.15,.1);point(14,3);key(19,true);key(19,false)
        assert(s.loot.dx==2 and s.loot.dy==0 and s.loot.last.x==12 and s.loot.last.y==3)
        assert(s.loot.rotated and not s.loot.snap) -- Crosses the Combat divider after column 13.
        point(13,3)
        assert(s.loot.rotated and s.loot.snap and s.window.ui.ghost:IsShown())
        assert(s.window.ui.ghost:GetHeading()~=0 and not src.hold.ico:IsShown())
        drop(1)
        assert(world:deliver()==spare_rig)
        hide()
        reload_state()
        frame(500)
        assert(tx.busy() and not slots[13] and marker and #world.queue==1)
        world:flush();frame(500);frame(500);settle()
        assert(not marker and slots[13]==pack)
        reload_state();intact()
        local stowed=assert(store.record(803).items[812])
        assert(stowed.x==11 and stowed.y==3 and stowed.rotated)
        assert(store.record(812).items[813] and clip:parent()==world.boxes[store.record(812).box])
        assert(table.concat(mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo" and not carried[813])
        assert(math.abs(mass()-initial)<.0001)
        print("PASS loaded Quick Release Smersh to rotated open pack cell across pickup save, magazine ownership and pack return")
        exercise("tests/external.lua")
    end
    local function case_tests()
        local storage=E.inventory_tetris_containers
        local case=obj(430,"test_case",1)
        local second=obj(431,"medkit",.1)
        local extra=obj(432,"equ_military_pack",2)
        ruck={case,med,second,sm,ammo,quest,extra,bandage,loose}
        fire("load_state",{inventory_tetris={version=4}})
        world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
        world.online=true
        fire("actor_on_first_update")
        a.stack=true
        gui.mode="loot"
        gui.npc_id=887
        local tex=E.utils_xml.get_icons_texture
        E.utils_xml.get_icons_texture=function(sec) return "ui_test_icons" end
        a:Reinit(ruck)
        show()
        frame()
        local function popup(o)
            gui:InitProperties(o,"actor_bag")
            menu.clicked=assert(menu.entries.st_it_open)
            U.UICellProperties.OnListItemDbClicked(menu)
            frame()
            return assert(s.window).view
        end
        local initial=mass()
        for _,o in ipairs({sm,extra,case,loose}) do
            local rows=right_click(o)
            assert((rows.st_it_open~=nil)==(o~=loose))
            menu:OnHide()
        end
        menu.test_loot_menu(extra,sm,loose,frame,tx)
        local v=popup(case)
        assert(gui.npc_id==887 and v.board.capacity==5 and not store.record(430))
        assert(storage.accepts_item(v,lookup(414)) and storage.accepts_item(v,lookup(417)))
        for _,id in ipairs({415,416,418,430,432,412}) do
            assert(not storage.accepts_item(v,lookup(id)))
            assert(not storage.transfer(a,s,v,lookup(id),true,1,1,false,false))
        end
        assert(not tx.busy() and not store.record(430))
        local function deposit(id,x,y)
            assert(storage.transfer(a,s,v,lookup(id),true,x,y,false,false))
            frame()
        end
        assert(#lookup(414).ids==2)
        deposit(414,3,2)
        assert(#world.queue==2)
        world:deliver()
        world.queue={}
        frame(6100)
        settle()
        assert(med:parent()==actor and second:parent()==actor and store.count(430)==0)
        assert(math.abs(mass()-initial)<.0001)
        deposit(414,3,2)
        settle()
        assert(store.count(430)==2 and not lookup(414) and not lookup(431))
        assert(#v.board.items==1 and #v.board.items[1].ids==2 and v.board.used==1)
        assert(math.abs(case:weight()-1.2)<.0001 and not access.accessible(med))
        assert(s.window.ui.pools.icon.n==1 and s.window.ui.pools.icon[1].shown)
        assert(s.window.ui.pools.liner.n>0 and s.window.ui.pools.liner[1].texrect.y1>=768)
        E.inventory_tetris_window.close(s)
        v=popup(extra)
        assert(not store.record(432))
        deposit(430,3,1)
        settle()
        assert(v.board.items[1].container and store.count(432)==1)
        assert(storage.enter(v,v.board.items[1]))
        frame()
        assert(v.board.capacity==5 and #v.board.items[1].ids==2)
        assert(not storage.accepts_item(v,lookup(412)))
        assert(math.abs(extra:weight()-3.2)<.0001)
        hide()
        reload_state()
        open()
        v=popup(extra)
        assert(storage.enter(v,v.board.items[1]))
        frame()
        -- Every prefix of either order, plus a preflight save. The
        -- unprocessed queue is deliberately absent from the new timeline.
        local function interrupt_stack(index)
            local stack=v.board.cells[2][3]
            assert(#stack.ids==2)
            assert(storage.transfer(a,s,v,stack,false,9,2,false,false))
            if index>=0 then
                frame()
                assert(#world.queue==2)
                if index==3 then world:deliver(2);world:deliver()
                elseif index==4 then world:flush()
                elseif index>0 then world:deliver(index) end
            end
            world.queue={}
            hide()
            local save=reload_state()
            local j=save.inventory_tetris_storage.job
            assert(j.kind=="cargo" and j.phase==(index<0 and "prepare" or "retrieve"))
            settle()
            local box=world.boxes[store.record(430).box]
            assert(box.children[414]==med and box.children[431]==second)
            assert(not E.inventory_tetris_inventory.loose(med) and not E.inventory_tetris_inventory.loose(second))
            assert(store.count(430)==2 and store.count(432)==1)
            assert(math.abs(mass()-initial)<.0001 and math.abs(extra:weight()-3.2)<.0001)
            local lines,issues=E.inventory_tetris_diagnostics.report()
            assert(issues==0,table.concat(lines,"\n"))
            open();v=popup(extra)
            assert(storage.enter(v,v.board.items[1]))
            frame()
        end
        for i=-1,4 do interrupt_stack(i) end
        print("PASS six nested stack save points including both partial and complete delivery orders")
        local it=v.board.cells[2][3]
        assert(#it.ids==2)
        assert(storage.transfer(a,s,v,it,false,9,2,false,false))
        frame()
        world:deliver(2)
        frame()
        assert(tx.busy() and #world.queue==1)
        settle()
        assert(not store.record(430) and store.count(432)==1 and v.board.used==0)
        assert(math.abs(extra:weight()-3)<.0001 and math.abs(mass()-initial)<.0001)
        assert(lookup(414).x==9 and #lookup(414).ids==2 and lookup(414)==lookup(431))
        deposit(417,1,1)
        settle()
        assert(store.count(430)==1 and math.abs(extra:weight()-3.25)<.0001)
        assert(storage.back(v))
        frame()
        assert(storage.transfer(a,s,v,v.board.items[1],false,11,2,false,false))
        settle()
        assert(not store.record(432) and store.count(430)==1 and lookup(430) and not lookup(417))
        assert(math.abs(mass()-initial)<.0001 and #world.queue==0)
        hide()
        gui.mode,gui.npc_id="inventory",nil
        print("PASS loot-side LTX case, kind and section filters, denied overrides, first deposit, split stack rollback, nested empty and refill, loaded case withdrawal")
        local function magazine_tests()
            local old_data,old_carried,old_reader=mb.mags_storage,carried,mb.get_data
            mb.mags_storage,mb.carried_mags={},{}
            carried=mb.carried_mags
            local trial=obj(450,"it_case_magazine",2.2)
            local mag_b=obj(451,"mag",.25)
            local fieldrig=obj(452,"it_rig_smersh",2.1)
            local param=E.SYS_GetParam
            E.SYS_GetParam=function(t,sec,k,def)
                if sec=="mag" and k=="max_mag_size" then return 30 end
                if sec=="mag" and k=="inv_grid_height" then return 2 end
                return param(t,sec,k,def)
            end
            execute(method(binderSource,"get_data")..method(binderSource,"save_state")..method(binderSource,"load_state"),mb,"Priler persistence")
            mb.mags_storage[22]={section="mag",loaded={"ammo","other_ammo","ammo"},mark="ap",is_weapon=false}
            mb.mags_storage[451]={section="mag",loaded={},mark="fmj",is_weapon=false}
            for id in pairs(carried) do carried[id]=nil end
            carried[22]=mb.mags_storage[22]
            local reserve=obj(453,"it_rig_smersh",2.1)
            ruck={trial,mag,ammo,mag_b,fieldrig,reserve}
            for i=1,9 do
                local id=460+i
                local rec={section="mag",loaded={},mark="hp"}
                for j=1,i+5 do rec.loaded[j]=j%2==0 and "ap" or "fmj" end
                mb.mags_storage[id]=rec
                ruck[#ruck+1]=obj(id,"mag",.25+.01*#rec.loaded)
            end
            fire("load_state",{inventory_tetris={version=4,cols=18,rig_rows=3,worn={id=452,sec=fieldrig:section()},items={
                [22]=pos(mag,2,1,true,1,2)
            }}})
            world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
            world.online=true
            fire("actor_on_first_update")
            open()
            local baseline=mass()
            local v=popup(trial)
            assert(storage.accepts_item(v,lookup(22)) and not storage.accepts_item(v,lookup(415)))
            assert(not storage.transfer(a,s,v,lookup(415),true,1,1,false,false))
            playing=true
            assert(not storage.transfer(a,s,v,lookup(22),true,1,1,false,false))
            playing=false
            assert(not store.record(450) and access.ready_mag(mag))
            local original=mb.mags_storage[22]
            mb.mags_storage[22]={is_weapon=true,section="mag",loaded={}}
            assert(not storage.transfer(a,s,v,lookup(22),true,1,1,false,false))
            mb.mags_storage[22]=original
            assert(storage.transfer(a,s,v,lookup(22),true,1,1,false,false))
            assert(not mags.begin_mag_load(mag,ammo))
            playing=true
            frame()
            playing=false
            settle()
            assert(not tx.busy() and store.count(450)==0 and lookup(22).rig and mb.is_carried_mag(22))
            assert(storage.transfer(a,s,v,lookup(22),true,1,1,false,false))
            settle()
            assert(not lookup(22) and not mb.is_carried_mag(22) and not access.ready_mag(mag))
            for _,id in ipairs({451,461,462,463,464,465,466,467,468,469}) do
                assert(storage.transfer(a,s,v,lookup(id),true,2,1,false,false))
                settle()
            end
            local function groups()
                local left,right=v.board.cells[1][1],v.board.cells[1][2]
                assert(#left.ids==10 and #right.ids==1 and v.board.used==4)
            end
            groups()
            hide()
            local data={}
            mb.save_state(data)
            local function clone(t)
                if type(t)~="table" then return t end
                local r={}
                for k,v in pairs(t) do r[k]=clone(v) end
                return r
            end
            mb.load_state(clone(data))
            carried=mb.carried_mags
            reload_state()
            open()
            do
                local case=assert(lookup(450))
                hover(case.x,case.y,layout.location(case))
                frame(E.inventory_tetris_profiles.tooltip_config().delay_ms+1)
                local preview=assert(s.tip and s.tip.data)
                assert(preview.used==4 and #preview.rows==11 and not preview.mounts)
                assert(preview.rows[1].quantity=="3/30 mixed" and preview.rows[2].quantity=="0/30")
                assert(preview.rows[3].quantity=="6/30 mixed" and store.count(450)==11)
                assert(not mb.is_carried_mag(22) and not mb.is_carried_mag(451))
                print("PASS Priler binder hover after reload, 11 distinct magazine loads in two physical stacks")
            end
            v=popup(trial)
            local item=v.board.cells[1][1]
            groups()
            assert(storage.transfer(a,s,v,item,false,2,1,false,true))
            frame()
            assert(#world.queue==1 and world.queue[1].item:id()==468)
            world.queue={}
            frame(6100);settle()
            assert(store.count(450)==11 and not lookup(468) and not mb.is_carried_mag(468))
            local function refused(after_send)
                local left=v.board.cells[1][1]
                assert(storage.transfer(a,s,v,left,false,2,1,false,true))
                if after_send then frame() end
                room=false
                settle()
                room=true
                assert(store.count(450)==11 and not lookup(468) and not mb.is_carried_mag(468))
                assert(math.abs(mass()-baseline)<.0001)
                groups()
            end
            refused(false)
            refused(true)
            local toggle=mb.toggle_carried_mag
            mb.toggle_carried_mag=noop
            assert(storage.transfer(a,s,v,v.board.cells[1][1],false,2,1,false,true))
            settle()
            mb.toggle_carried_mag=toggle
            assert(not lookup(468) and store.count(450)==11)
            item=v.board.cells[1][1]
            room=false
            assert(not storage.transfer(a,s,v,item,false,2,1,false,true))
            room=true
            assert(storage.transfer(a,s,v,item,false,2,1,false,true))
            settle()
            assert(lookup(468) and lookup(468).rig and access.ready_mag(objs[468]) and not lookup(469))
            assert(mb.get_data(468).mark=="hp" and #mb.get_data(468).loaded==13)
            local x,y=layout.vacancy(s.board,v.board.cells[1][1],false,false)
            assert(storage.transfer(a,s,v,v.board.cells[1][1],false,x,y,false,false,true))
            settle()
            assert(lookup(451) and not mb.is_carried_mag(451) and #mb.get_data(451).loaded==0 and math.abs(mass()-baseline)<.0001)
            assert(store.count(450)==9)
            assert(storage.transfer(a,s,v,lookup(468),true,1,1,false,false))
            frame()
            assert(not mb.is_carried_mag(468))
            world.queue={}
            frame(6100);settle()
            assert(lookup(468).rig and access.ready_mag(objs[468]) and store.count(450)==9)

            local w=s.window
            local function click(x,y,button)
                mouse_x,mouse_y=w.x+x,w.y+y
                key(button,true);key(button,false)
                frame()
            end
            click(w.left+w.dx/2,w.top+w.dy/2,2)
            assert(w.list and w.list.rows[1].id==467 and w.list.rows[1].mixed)
            assert(w.list.rows[1].badge=="12/30" and w.list.rows[1].mark=="hp")
            click(w.width-30,199,1)
            assert(w.list.first==6)
            click(40,70,1)
            assert(not w.list and w.pick==462)
            mouse_x,mouse_y=w.x+w.left+w.dx/2,w.y+w.top+w.dy/2
            key(1,true)
            assert(w.drag and w.drag.pick==462)
            local x,y=layout.vacancy(s.board,w.drag.item,false,false)
            hover(x,y,false)
            key(1,false)
            settle()
            assert(not w.pick and store.count(450)==8 and lookup(462) and not mb.is_carried_mag(462))
            assert(table.concat(mb.get_data(22).loaded,",")=="ammo,other_ammo,ammo")
            assert(mb.get_data(22).mark=="ap")
            local function direct_mag(allowed)
                local it=v.board.cells[1][1]
                local d={item=it,chosen=22,rotated=it.rotated}
                w.drag=d
                local handled,ok=storage.direct(a,s,d,lookup(453),false,true)
                w.drag=nil
                assert(handled and ok==allowed)
            end
            playing=true
            direct_mag(false)
            playing=false
            assert(not store.record(453))
            direct_mag(true)
            playing=true
            frame()
            playing=false
            assert(not tx.busy() and not next(world.queue) and store.count(450)==8)
            -- Choose the almost-empty mixed magazine by ID on the last page
            -- and drag it to the second column of an open spare rig.
            popup(reserve)
            local other=s.window
            mouse_x,mouse_y=other.x+80,other.y+11
            key(1,true)
            mouse_x,mouse_y=800,121
            frame();key(1,false)
            click(w.left+w.dx/2,w.top+w.dy/2,2)
            assert(w.list and w.list.rows[1].id~=22)
            click(w.width-30,199,1)
            for i=w.list.first,#w.list.rows do
                if w.list.rows[i].id==22 then click(40,70+(i-w.list.first)*25,1) break end
            end
            assert(w.pick==22 and not w.list)
            mouse_x,mouse_y=w.x+w.left+w.dx/2,w.y+w.top+w.dy/2
            key(1,true)
            assert(w.drag and w.drag.chosen==22)
            mouse_x,mouse_y=other.x+other.left+1.5*other.dx,other.y+other.top+other.dy/2
            frame()
            assert(other.mark.shown and other.mark.rgb[2]==98)
            key(1,false)
            frame()
            assert(#world.queue==1 and world.queue[1].item:id()==22)
            settle()
            assert(store.count(450)==7 and store.record(453).items[22].ready and not mb.is_carried_mag(22))
            assert(other.board.cells[1][2].ids[1]==22 and not w.pick)
            E.inventory_tetris_window.close(s)
            local carried_item,box=lookup(468),lookup(450)
            start(carried_item.x,carried_item.y,true)
            release(box.x,box.y,true,false)
            settle()
            assert(store.count(450)==8 and not mb.is_carried_mag(468))
            hide()
            reload_state()
            assert(table.concat(mb.get_data(22).loaded,",")=="ammo,other_ammo,ammo")
            assert(mb.get_data(22).mark=="ap" and store.record(453).items[22].ready)
            assert(store.record(453).items[22].x==2 and store.record(453).items[22].y==1)
            -- Merge back into the existing case stack and repeat the
            -- original closed-target handover with the same magazine.
            open()
            v=popup(trial)
            w=s.window
            popup(reserve)
            other=s.window
            mouse_x,mouse_y=other.x+80,other.y+11
            key(1,true)
            mouse_x,mouse_y=800,121
            frame();key(1,false)
            mouse_x,mouse_y=other.x+other.left+1.5*other.dx,other.y+other.top+other.dy/2
            key(1,true)
            assert(other.drag and other.drag.chosen==22)
            mouse_x,mouse_y=w.x+w.left+w.dx/2,w.y+w.top+w.dy/2
            frame();key(1,false);settle()
            assert(store.count(450)==9 and not store.record(453) and not mb.is_carried_mag(22))
            mouse_x,mouse_y=other.x+other.width-15,other.y+11
            key(1,true);key(1,false);frame()
            assert(s.window==w and #s.windows==1)
            direct_mag(true)
            frame()
            assert(#world.queue==1 and world.queue[1].item:id()==22)
            settle()
            assert(store.count(450)==8 and store.record(453).items[22].ready and not mb.is_carried_mag(22))
            hide()
            assert(math.abs(mass()-baseline)<.0001)
            print("PASS closed magazine case, picker to open Smersh rig, exact cell, binder state and busy checks")
            E.SYS_GetParam=param
            mb.mags_storage,mb.carried_mags,mb.get_data=old_data,old_carried,old_reader
            carried=old_carried
            print("PASS Priler magazine box, private stacking, busy loader, ordered rounds, marks, save, pouch refusal and receipt rollback")
        end
        magazine_tests()
        local function specialist_tests()
            local parts,hip,pistol=obj(470,"it_case_parts",2.4),obj(471,"it_case_hip",.4),obj(472,"it_case_pistol",2)
            local gun=obj(473,"sidearm",1)
            local old=E.SYS_GetParam
            E.SYS_GetParam=function(t,sec,k,def)
                if sec=="sidearm" then
                    if k=="class" then return "WP_PM" end
                    if k=="inv_grid_width" then return 2 end
                end
                if sec=="part" and k=="dont_stack" then return true end
                return old(t,sec,k,def)
            end
            ruck={parts,hip,pistol,gun,mag,ammo,quest}
            for i,c in ipairs({.27,.83,.5,.13}) do
                local o=obj(473+i,"part",.2)
                o.condition=function()return c end
                ruck[#ruck+1]=o
            end
            fire("load_state",{inventory_tetris={version=4}})
            world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
            world.online=true
            fire("actor_on_first_update")
            a.stack=false
            open()
            local baseline=mass()
            local v=popup(parts)
            for i=1,4 do
                assert(storage.transfer(a,s,v,lookup(473+i),true,i,1,false,false))
                settle()
            end
            local stack=v.board.cells[1][1]
            assert(#stack.ids==4 and v.board.used==1)
            assert(storage.move(v,stack,2,1,false,true))
            frame()
            assert(v.board.cells[1][2].ids[1]==477)
            assert(storage.move(v,v.board.cells[1][2],1,1,false))
            frame()
            hide(); reload_state(); open()
            v=popup(parts)
            local function drag_out(shift,id)
                local w=s.window
                mouse_x,mouse_y=w.x+w.left+w.dx/2,w.y+w.top+w.dy/2
                gui.holding_shift=shift
                key(1,true)
                gui.holding_shift=false
                local x,y=layout.vacancy(s.board,w.drag.item,false,false)
                hover(x,y,false)
                key(1,false)
                settle()
                assert(lookup(id) and lookup(id).ids[1]==id)
            end
            drag_out(false,475)
            drag_out(true,477)
            assert(store.count(470)==2 and objs[475]:condition()==.83 and objs[477]:condition()==.13)
            E.inventory_tetris_window.close(s)
            v=popup(hip)
            assert(not storage.accepts_item(v,lookup(470)) and not storage.accepts_item(v,lookup(418)))
            assert(not storage.transfer(a,s,v,lookup(473),true,2,1,false,false))
            playing=true
            assert(not storage.transfer(a,s,v,lookup(22),true,1,1,false,false))
            playing=false
            assert(not storage.transfer(a,s,v,lookup(22),true,1,1,false,false))
            assert(not storage.accepts_item(v,lookup(22)) and store.count(471)==0)
            E.inventory_tetris_window.close(s)
            v=popup(pistol)
            assert(not storage.accepts_item(v,lookup(415)))
            assert(not storage.transfer(a,s,v,lookup(473),true,2,1,false,false))
            assert(storage.transfer(a,s,v,lookup(473),true,1,1,false,false))
            settle()
            assert(store.count(472)==1 and v.board.used==2 and math.abs(mass()-baseline)<.0001)
            hide()
            a.stack=true
            E.SYS_GetParam=old
            print("PASS parts save, split, merge, best and worst drags, hip pouch magazine rejection and pistol seams")
        end
        specialist_tests()
        local function shipped()
            local clinical=obj(433,"it_case_medical",1.6)
            local tin=obj(434,"test_tin",.5)
            local third,fourth,fifth=obj(435,"medkit",.1),obj(436,"medkit",.1),obj(437,"medkit",.1)
            local small,large=obj(438,"it_case_ammo",2.4),obj(439,"it_case_ammo_large",3.8)
            local gun,rifle=obj(440,"it_case_weapon",3.2),obj(441,"rifle",4.4)
            local bottle=obj(442,"water",.6)
            kinds.water="i_drink"
            local previous=E.SYS_GetParam
            E.SYS_GetParam=function(t,sec,k,default)
                if sec=="water" and k=="inv_grid_height" then return 2 end
                return previous(t,sec,k,default)
            end
            local food=obj(443,"it_case_food_small",.8)
            local spare_food=obj(444,"it_case_food",2)
            local long=obj(445,"it_case_weapon_large",5.5)
            ruck={clinical,tin,med,second,third,fourth,fifth,bandage,small,large,ammo,gun,rifle,
                bottle,food,spare_food,long,mag}
            fire("load_state",{inventory_tetris={version=4}})
            world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
            world.online=true
            fire("actor_on_first_update")
            open()
            local baseline=mass()
            for _,o in ipairs({clinical,small,large,gun,food,spare_food,long,rifle}) do
                local rows=right_click(o)
                assert((rows.st_it_open~=nil)==(o~=rifle))
                menu:OnHide()
            end
            print("PASS inventory and loot mouse-release menus for cases, rigs, backpacks and ordinary items")
            menu.test_case_menu(clinical,rifle,frame,store,tx)
            assert(mass()==baseline)
            local function close() E.inventory_tetris_window.close(s) end
            local function meds()
                for _,item in ipairs(s.board.items) do
                    if item.sec=="medkit" then return item.ids[1] end
                end
                error("no loose medkits")
            end
            local function put(id,x,y,one,rot)
                assert(storage.transfer(a,s,v,lookup(id),true,x,y,rot or false,false,one))
                settle()
            end
            local function take(it,one)
                local x,y=layout.vacancy(s.board,it,it.rotated,false)
                assert(storage.transfer(a,s,v,it,false,x,y,it.rotated,false,one))
                settle()
            end
            local function point(x,y)
                local w=s.window
                mouse_x=w.x+w.left+(x-.5)*w.dx
                mouse_y=w.y+w.top+(y-.5)*w.dy
                a:Update()
            end
            gui.mode="loot"
            v=popup(tin)
            assert(#lookup(414).ids==5)
            assert(not storage.transfer(a,s,v,lookup(414),true,1,1,false,false))
            assert(not tx.busy() and not store.record(434))
            -- Deposit a single medkit, then the remaining stack into a
            -- different case. Leave four and test a two-cell split.
            -- Move the window clear of the test inventory and use native
            -- Shift + mouse capture, releasing Shift before mouse-up.
            local popup_window=s.window
            mouse_x,mouse_y=popup_window.x+80,popup_window.y+10
            key(1,true)
            mouse_x,mouse_y=850,90
            frame();key(1,false)
            local picked=lookup(414)
            -- Cancelling an actor drag must consume the release. Repeat
            -- with the target disappearing while the button is down.
            start(picked.x,picked.y)
            point(1,1)
            key(12,true);key(12,false)
            assert(s.window==popup_window and not s.drag and not a.hold.idx)
            key(1,false);frame()
            start(picked.x,picked.y)
            point(1,1)
            storage.close(v)
            frame()
            assert(not s.window and not s.drag and not a.hold.idx)
            key(1,false);frame()
            assert(not tx.busy() and not store.record(434) and #lookup(414).ids==5)
            v=popup(tin)
            print("PASS actor drag cancellation and vanished destination without click-through")
            key(9,true);start(picked.x,picked.y);key(9,false)
            assert(s.drag.shift and not gui.holding_shift)
            point(1,1);key(1,false);settle()
            assert(store.count(434)==1 and #v.board.items==1)
            local first=v.board.items[1].ids[1]
            close()
            gui.mode="inventory"
            v=popup(clinical)
            assert(v.board.capacity==20 and lookup(433).w==2 and lookup(433).h==2)
            put(meds(),1,1,true)
            put(meds(),3,1)
            assert(v.board.used==1 and #v.board.cells[1][1].ids==4)
            assert(s.window.kg.text=="0.40 / 10 kg")
            assert(not storage.accepts_item(v,lookup(415)))
            point(1,1)
            key(9,true);key(1,true);key(9,false)
            assert(s.window.drag.one)
            point(3,1);key(1,false);frame()
            assert(#v.board.cells[1][1].ids==3 and #v.board.cells[1][3].ids==1)
            assert(#world.queue==0 and math.abs(mass()-baseline)<.0001)
            point(3,1);key(1,true);point(1,1);key(1,false);frame()
            assert(v.board.used==1 and #v.board.cells[1][1].ids==4)
            hide();reload_state();open()
            v=popup(clinical)
            assert(v.board.used==1 and #v.board.cells[1][1].ids==4)
            -- A condition change during the locker wake must cancel
            -- the whole withdrawal before the first engine request.
            local group=v.board.cells[1][1]
            local changing=objs[group.ids[2]]
            local condition=changing.condition
            local x,y=layout.vacancy(s.board,group,false,false)
            assert(storage.transfer(a,s,v,group,false,x,y,false,false))
            changing.condition=function()return .5 end
            settle()
            assert(store.count(433)==4 and v.board.used==2 and #world.queue==0)
            changing.condition=condition
            frame(300)
            assert(v.board.used==1 and #v.board.cells[1][1].ids==4)
            take(v.board.cells[1][1],true)
            assert(store.count(433)==3 and v.board.used==1)
            take(v.board.cells[1][1])
            assert(not store.record(433) and store.count(434)==1)
            close()
            v=popup(tin)
            take(v.board.cells[1][1])
            -- Each manual withdrawal is a separate destination. Preserve
            -- the group of three, even when GetCell_SEC finds a single.
            assert(lookup(first) and #lookup(first).ids==1)
            local stacks={}
            for _,item in ipairs(s.board.items) do
                if item.sec=="medkit" then stacks[#stacks+1]=#item.ids end
            end
            table.sort(stacks)
            assert(table.concat(stacks,",")=="1,1,3",table.concat(stacks,","))
            close()
            v=popup(clinical)
            for i=1,3 do put(meds(),1,1) end
            assert(store.count(433)==5)
            take(v.board.cells[1][1])
            assert(#lookup(414).ids==5)
            put(414,1,1,true)
            close()
            v=popup(tin)
            local remaining=lookup(meds())
            assert(#remaining.ids==4)
            put(meds(),2,1)
            assert(store.count(434)==4 and v.board.used==2)
            assert(#v.board.cells[1][1].ids==2 and #v.board.cells[1][2].ids==2)
            assert(not storage.transfer(a,s,v,lookup(416),true,1,1,false,false))
            assert(not tx.busy() and not next(world.queue))
            hide();reload_state();open()
            v=popup(tin)
            assert(#v.board.cells[1][1].ids==2 and #v.board.cells[1][2].ids==2)
            -- Simulate a user reducing the cap and changing filters in
            -- LTX between sessions. All four IDs must remain retrievable.
            local policy=v.board.policy
            local old_filter=policy.accepts
            policy.stack_limit,policy.max_weight,policy.accepts=1,.05,function()return false end
            hide();reload_state();open()
            v=popup(tin)
            assert(v.board.used==2 and #v.board.excess==2 and store.count(434)==4)
            assert(not storage.accepts_item(v,lookup(416)))
            for n=4,1,-1 do
                local it=v.board.excess[1] or v.board.items[1]
                assert(#it.ids==1)
                local id=it.ids[1]
                take(it)
                assert(lookup(id) and store.count(434)==n-1)
            end
            assert(math.abs(mass()-baseline)<.0001)
            policy.stack_limit,policy.max_weight,policy.accepts=2,.5,old_filter
            close()
            print("PASS reduced stack and weight limits plus stricter filter still allow every saved ID out")
            print("PASS shipped medical case, single deposit, Shift-drag, top-up, manual merge, split, caps and reload")

            v=popup(small)
            assert(storage.accepts_item(v,lookup(415)) and not storage.accepts_item(v,lookup(22)))
            ammo:set_weight(10.1)
            local ok,reason=storage.transfer(a,s,v,lookup(415),true,1,1,false,false)
            assert(not ok and reason:find("Weight") and not tx.busy() and not store.record(438))
            ammo:set_weight(10)
            assert(storage.transfer(a,s,v,lookup(415),true,1,1,false,false))
            ammo:set_weight(11)
            settle()
            assert(store.count(438)==0 and lookup(415) and not next(world.queue))
            close()
            v=popup(large)
            put(415,6,4)
            assert(store.count(439)==1 and math.abs(large:weight()-14.8)<.0001)
            take(v.board.cells[4][6])
            ammo:set_weight(.3)
            close()
            v=popup(gun)
            assert(lookup(441).w==5 and lookup(441).h==2 and storage.accepts_item(v,lookup(441)))
            assert(not storage.accepts_item(v,lookup(22)))
            assert(not E.inventory_tetris_crafting.eligible(440,gun:section(),actor:id()))
            put(441,2,3)
            assert(v.board.used==10 and rifle:parent()~=actor)
            assert(not E.item_parts.menu_disassembly(gun))
            close()
            assert(not E.inventory_tetris_crafting.eligible(440,gun:section(),actor:id()))
            hide();reload_state();open()
            assert(not E.inventory_tetris_crafting.eligible(440,gun:section(),actor:id()))
            assert(not E.item_parts.menu_disassembly(gun) and not E.item_parts.disassembly_item(gun))
            v=popup(gun)
            take(v.board.cells[3][2])
            assert(lookup(441) and objs[441]==rifle)
            close()
            assert(E.inventory_tetris_crafting.eligible(440,gun:section(),actor:id()))
            assert(E.item_parts.menu_disassembly(gun))
            print("PASS weapon case unavailable while open, loaded and reloaded, usable after final withdrawal")
            v=popup(long)
            assert(v.board.capacity==32 and lookup(445).w==5)
            close()
            v=popup(spare_food)
            assert(v.board.capacity==24 and not storage.accepts_item(v,lookup(441)))
            close()
            print("PASS live weight change at handover, ammo limits, magazine exclusion, rifle ID and seven context menus")

            v=popup(food)
            assert(lookup(442).h==2)
            assert(not storage.transfer(a,s,v,lookup(442),true,2,1,true,false))
            put(442,1,1)
            local w=s.window
            point(1,1);key(1,true);key(19,true);key(19,false);point(5,2)
            assert(w.mark.shown and w.drag.rotated)
            local ghost=w.ui.ghost
            assert(math.abs(ghost.x+ghost.w/2-(w.x+w.mark.x+w.dx))<.001)
            assert(math.abs(ghost.y+ghost.h/2-(w.y+w.mark.y+w.dy/2))<.001)
            key(1,false);frame()
            local water=v.board.cells[2][4]
            assert(water.rotated and water==v.board.cells[2][5])
            local art=w.icons[water]
            assert(math.abs(art.x+art.w/2-(w.left+4*w.dx))<.001)
            assert(math.abs(art.y+art.h/2-(w.top+1.5*w.dy))<.001)
            mouse_x,mouse_y=w.x+80,w.y+11
            key(1,true)
            mouse_x,mouse_y=846,108
            frame();key(1,false)
            point(5,2);key(1,true)
            local col,row=layout.vacancy(s.board,water,true,false)
            hover(col+1,row,false)
            local pane=s.panes[false]
            assert(s.last_preview.ok and ghost.shown)
            assert(math.abs(ghost.x+ghost.w/2-(a.st.ox+pane.left+col*pane.dx))<.001)
            assert(math.abs(ghost.y+ghost.h/2-(a.st.oy+pane.top+(row-.5)*pane.dy))<.001)
            key(1,false);settle()
            assert(lookup(442).rotated and math.abs(mass()-baseline)<.0001)
            hide()
            E.SYS_GetParam=previous
            print("PASS rotated 1x2 bottle in the last two cells, footprint highlight, placement and return")
        end
        shipped()
        local function field_cases()
            local function setup(legacy)
                fire("load_state",legacy and {inventory_tetris={version=4}} or {})
                world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
                world.online=true
                fire("actor_on_first_update")
                open()
                return mass()
            end
            local function put(id,x,y)
                assert(storage.transfer(a,s,v,lookup(id),true,x,y,false,false))
                settle()
            end
            local function close() E.inventory_tetris_window.close(s) end
            local armor=obj(510,"it_case_armor",3)
            local extra_rig=obj(511,"it_rig_smersh",2.1)
            local mask=obj(512,"gas_mask",.5)
            mask.upgrades={liner=true}
            kinds.gas_mask="o_helmet"
            ruck={armor,extra,sm,extra_rig,case,med,ammo,mag,mask,qr}
            local baseline=setup()
            v=popup(sm)
            put(414,2,3)
            put(22,4,3)
            close()
            v=popup(case)
            assert(not storage.accepts_item(v,lookup(412)))
            close()
            v=popup(armor)
            assert(v.board.capacity==24 and not storage.accepts_item(v,lookup(430)))
            assert(not storage.accepts_item(v,lookup(432)) and not storage.accepts_item(v,lookup(415)))
            put(412,1,1)
            put(511,3,1)
            put(512,1,4)
            assert(v.board.used==13 and store.count(510)==3 and store.count(412)==2)
            close()
            v=popup(extra)
            put(510,1,1)
            assert(math.abs(mass()-baseline)<.0001)
            local function enter_leaf()
                v=popup(extra)
                assert(storage.enter(v,v.board.cells[1][1]))
                frame()
                assert(storage.enter(v,v.board.cells[1][1]))
                frame()
                assert(#v.path==3 and v.board.cells[3][2].ids[1]==414)
            end
            hide();reload_state();open()
            enter_leaf()
            local function audit()
                local lines,issues=E.inventory_tetris_diagnostics.report()
                assert(issues==0,table.concat(lines,"\n"))
                assert(math.abs(mass()-baseline)<.0001)
                local seen={}
                local function owned(o,parent)
                    local id=o:id()
                    assert(not seen[id] and world.server[id].parent_id==parent:id() and o:parent()==parent)
                    seen[id]=true
                end
                if slots[13] then owned(slots[13],actor) end
                for _,o in ipairs(ruck) do owned(o,actor) end
                for _,box in pairs(world.boxes) do
                    for _,o in pairs(box.children) do owned(o,box) end
                end
                for id in pairs(world.server) do assert(seen[id] or world.boxes[id],"missing ID "..id) end
            end
            audit()
            local function multi_windows()
                close()
                local opts=E.inventory_tetris_profiles.windows_config()
                local transfer=E.inventory_tetris_profiles.transfers_config()
                assert(opts.max_open==4 and opts.open_nested_separately and transfer.enabled)
                local bagwin,armorwin,left,right
                local function point(w,x,y)
                    mouse_x,mouse_y=w.x+w.left+(x-.5)*w.dx,w.y+w.top+(y-.5)*w.dy
                    a:Update()
                end
                local function move(w,x,y)
                    mouse_x,mouse_y=w.x+90,w.y+11
                    key(1,true)
                    assert(s.window==w and w.moving)
                    mouse_x,mouse_y=x+90,y+11
                    frame()
                    key(1,false)
                    assert(w.x==x and w.y==y and not w.moving)
                end
                local function nested(w,x,y,id)
                    point(w,x,y)
                    key(2,true);key(2,false);frame()
                    local child=s.window
                    assert(child.view.path[#child.view.path].id==id and storage.find(id)==child.view)
                    return child
                end
                local function four()
                    popup(extra)
                    bagwin=s.window
                    move(bagwin,6,6)
                    armorwin=nested(bagwin,1,1,510)
                    move(armorwin,470,6)
                    left=nested(armorwin,1,1,412)
                    move(left,470,400)
                    right=nested(armorwin,3,1,511)
                    move(right,748,400)
                    assert(#s.windows==4 and left~=right and left.ui~=right.ui)
                    assert(left.ui.ghost==right.ui.ghost and #left.view.path==3 and #right.view.path==3)
                end
                local function drag(from,x,y,to,c,r,valid)
                    point(from,x,y);key(1,true)
                    assert(s.window==from and from.drag)
                    point(to,c,r)
                    assert(to.mark.shown==transfer.highlight_destinations)
                    if to.mark.shown then assert(to.mark.rgb[2]==(valid and 98 or 222)) end
                    key(1,false)
                    assert(not from.drag and not from.ui.ghost.shown and tx.busy()==valid)
                    frame()
                    assert(#world.queue==(valid and 1 or 0))
                    if valid then
                        local e=world.queue[1]
                        assert(e.from:id()==from.view.path[#from.view.path].box)
                        assert(e.to:id()==to.view.path[#to.view.path].box)
                    end
                end
                local function exit(w)
                    mouse_x,mouse_y=w.x+w.width-15,w.y+11
                    key(1,true);key(1,false);frame()
                end
                four()
                assert(not storage.open(430,case:section()) and #s.windows==4)
                assert(nested(armorwin,1,1,412)==left and #s.windows==4 and s.windows[4]==left)
                assert(popup(extra)==bagwin.view and #s.windows==4 and s.window==bagwin)
                -- Overlapping windows must agree about the front item.
                move(right,470,400)
                point(right,2,3);key(1,true)
                assert(not left.drag and not right.drag and s.window==right)
                key(1,false)
                move(right,748,400)
                point(armorwin,1,1);key(1,true)
                assert(not armorwin.drag and not tx.busy())
                key(1,false)
                transfer.enabled=false
                drag(left,2,3,right,6,3,false)
                transfer.enabled=true
                transfer.allow_siblings=false
                drag(left,2,3,right,6,3,false)
                transfer.allow_siblings=true
                drag(left,2,3,right,3,3,false)
                assert(not store.record(511))
                local armor_policy=E.inventory_tetris_profiles.case(armor:section())
                local limit=armor_policy.max_weight
                armor_policy.max_weight=store.record(510).weight
                -- A game save can include an unrelated open locker. Load
                -- with only the job alive, keeping its two paths online.
                local function interrupted_parent()
                    for _,id in ipairs({432,510,412}) do
                        local r=store.record(id)
                        r.pinned=true
                        world.boxes[r.box].pinned=true
                    end
                    drag(armorwin,1,4,right,1,1,true)
                    world:deliver()
                    local state={}
                    fire("save_state",state)
                    assert(state.inventory_tetris_storage.records[412].pinned)
                    hide()
                    fire("load_state",state)
                    world.boxes[store.record(412).box].pinned=true
                    fire("actor_on_first_update")
                    assert(not store.record(412).pinned and not world.boxes[store.record(412).box].pinned)
                    assert(store.record(432).pinned and store.record(510).pinned)
                    settle();audit()
                    assert(not store.record(432).pinned and not store.record(510).pinned)
                    assert(store.count(510)==3 and store.count(511)==0 and mask:parent()==world.boxes[store.record(510).box])
                    open();four()
                    print("PASS save with four live windows, parent-to-child recovery and release of unrelated locker")
                end
                interrupted_parent()
                -- A helmet moved into the rig was already weighed by
                -- the outer case. Return it without charging it twice.
                drag(armorwin,1,4,right,1,1,true)
                settle();audit()
                drag(right,1,1,armorwin,1,4,true)
                settle();audit()
                assert(store.count(510)==3 and not store.record(511) and mask.upgrades.liner)
                transfer.highlight_destinations=false
                drag(left,2,3,right,6,3,true)
                transfer.highlight_destinations=true
                world:deliver()
                hide()
                local journal=reload_state().inventory_tetris_storage
                assert(journal.version==4 and #journal.job.context.path==3 and #journal.job.context.from_path==3)
                assert(journal.job.context.request.x==6 and not journal.job.context.request.automatic)
                frame()
                assert(#world.queue==1 and world.queue[1].item==med)
                assert(world.queue[1].to:id()==store.record(412).box)
                world:flush()
                assert(reload_state().inventory_tetris_storage.job.phase=="rollback")
                settle();audit()
                assert(store.count(412)==2 and store.count(511)==0 and not storage.opened())
                open();four()
                drag(left,2,3,right,6,3,true)
                settle();audit()
                assert(right.board.cells[3][6].ids[1]==414 and not lookup(414) and store.count(412)==1)
                assert(math.abs(armor_policy.max_weight-store.record(510).weight)<.0001)
                -- A valid preview must not override a stale identity.
                point(right,6,3);key(1,true);point(left,6,3)
                assert(left.mark.shown and left.mark.rgb[2]==98)
                local link=store.record(412)
                world.tags[link.box]=link.key+10
                key(1,false)
                assert(not tx.busy() and #world.queue==0)
                world.tags[link.box]=link.key
                frame();audit()
                hide();reload_state();open();four()
                assert(right.board.cells[3][6].ids[1]==414 and left.board.cells[3][4].ids[1]==22)
                transfer.allow_nested=false
                drag(right,6,3,bagwin,11,3,false)
                transfer.allow_nested=true
                drag(right,6,3,bagwin,11,3,true)
                settle();audit()
                assert(not store.record(511) and right.board.used==0 and right.view.path[3].key==nil)
                assert(bagwin.board.cells[3][11].ids[1]==414 and #s.windows==4)
                drag(bagwin,11,3,right,2,3,true)
                settle();audit()
                assert(store.count(511)==1 and right.board.cells[3][2].ids[1]==414)
                local parent=store.record(432)
                parent.pinned=true
                world.boxes[parent.box].pinned=true
                exit(bagwin);exit(armorwin)
                assert(#s.windows==2 and storage.locked(432) and storage.locked(510) and parent.pinned)
                assert(E.inventory_tetris_release.use() and not tx.busy() and not marker)
                drag(right,2,3,left,2,3,true)
                settle();audit()
                assert(not store.record(511) and store.count(412)==2 and parent.pinned)
                assert(left.board.cells[3][2].ids[1]==414)
                armor_policy.max_weight=limit
                key(12,true);key(12,false)
                assert(#s.windows==1 and s.window==left and parent.pinned)
                key(12,true);key(12,false)
                assert(not s.window and not storage.opened() and not parent.pinned)
                assert(popup(extra) and s.window.x==6 and s.window.y==6)
                bagwin=s.window
                armorwin=nested(bagwin,1,1,510)
                assert(bagwin.number~=armorwin.number and armorwin.x==470)
                -- Move the whole loaded subtree after closing its own
                -- window. Only the shell should change owners.
                local locker,token=store.record(412).box,store.record(412).key
                drag(armorwin,1,1,bagwin,11,1,true)
                settle();audit()
                assert(store.count(510)==2 and store.count(432)==2 and not lookup(412))
                hide();reload_state();open()
                popup(extra)
                bagwin=s.window
                assert(bagwin.board.cells[1][11].ids[1]==412)
                move(bagwin,6,6)
                armorwin=nested(bagwin,1,1,510)
                move(armorwin,470,6)
                opts.focus_on_click=false
                drag(bagwin,11,1,armorwin,1,1,true)
                assert(s.windows[2]==armorwin)
                opts.focus_on_click=true
                settle();audit()
                assert(armorwin.board.cells[1][1].ids[1]==412 and store.count(432)==1)
                assert(store.record(412).key==token and store.record(412).box==locker)
                assert(med:parent()==world.boxes[locker] and mag:parent()==world.boxes[locker])
                opts.close_focused_on_escape=false
                key(12,true);key(12,false)
                assert(not storage.opened() and not s.window)
                opts.close_focused_on_escape=true
                print("PASS loaded rig moved between open ancestors, saved and restored with the same locker, magazine and medicine")
                opts.open_nested_separately,opts.remember_positions=false,false
                popup(extra)
                bagwin=s.window
                assert(bagwin.x==25 and bagwin.y==122)
                move(bagwin,6,6)
                assert(nested(bagwin,1,1,510)==bagwin and #s.windows==1)
                popup(extra)
                local reopened=s.window
                move(reopened,470,6)
                mouse_x,mouse_y=bagwin.x+24,bagwin.y+10
                key(1,true);key(1,false);frame()
                assert(s.window==reopened and #s.windows==1 and not storage.locked(510))
                assert(nested(reopened,1,1,510)==reopened)
                key(12,true);key(12,false);frame()
                assert(s.window==reopened and storage.find(432)==reopened.view and #s.windows==1)
                opts.open_nested_separately,opts.remember_positions=true,true
                print("PASS in-place navigation, position memory off and Back to an already open parent")
                close();hide();reload_state();open();enter_leaf();audit()
                print("PASS four overlapping windows, two nested Smersh rigs, save and reversal, parent roundtrip, release lock, shared pins")
            end
            multi_windows()
            gui.holding_ctrl,gui.holding_shift=true,true
            local start_log=#messages
            key(32,true);key(32,true);key(32,false)
            gui.holding_ctrl,gui.holding_shift=false,false
            local logs=0
            for i=start_log+1,#messages do
                if messages[i]:find("[Inventory Tetris audit] BEGIN",1,true) then logs=logs+1 end
            end
            assert(logs==1 and #world.queue==0 and v.board)
            local function check_audit()
                local r=store.record(412)
                local outer=store.record(510)
                local real=objs[r.box]
                local key=world.tags[r.box]
                local queue=#world.queue
                local weight=extra:weight()
                objs[r.box]=nil
                local rows,n=E.inventory_tetris_diagnostics.report()
                assert(n==0 and table.concat(rows," "):find("offline=1",1,true))
                -- The open leaf owns this pin. Auditing a missing client
                -- must neither wake the locker nor release the window.
                assert(not objs[r.box] and real.pinned and r.pinned)
                objs[r.box]=real
                outer.items[414]=r.items[414]
                world.server[414].parent_id=65535
                world.tags[r.box]=key+1
                rows,n=E.inventory_tetris_diagnostics.report()
                local text=table.concat(rows," ")
                assert(n>=3 and text:find("duplicate #414",1,true) and text:find("identity #412",1,true)
                    and text:find("server owner mismatch #414",1,true))
                assert(outer.items[414] and world.tags[r.box]==key+1 and #world.queue==queue and extra:weight()==weight)
                world.tags[r.box]=key
                world.server[414].parent_id=r.box
                outer.items[414]=nil
                audit()
            end
            check_audit()
            print("PASS read-only audit, held shortcut, offline box, conflicting ID, duplicate and ownership drift")
            -- Restore a save with no live locker objects, as on a map change.
            -- The leaf has already delivered the item. Compensation must
            -- wait for every parent, and may only move this ID once.
            assert(storage.transfer(a,s,v,v.board.cells[3][2],false,7,3,false,false))
            frame();world:flush();hide()
            local chain={store.record(432).box,store.record(510).box,store.record(412).box}
            for _,id in ipairs(chain) do objs[id]=nil end
            world.online=false
            local snapshot=reload_state()
            assert(snapshot.inventory_tetris_storage.job.phase=="retrieve")
            for _,id in ipairs(chain) do
                frame(1050)
                assert(tx.busy() and #world.queue==0 and med:parent()==actor)
                objs[id]=world.boxes[id]
            end
            world.online=true
            frame()
            assert(#world.queue==1 and world.queue[1].item==med)
            local request=world.queue[1]
            assert(reload_state().inventory_tetris_storage.job.compensation[414])
            frame()
            assert(tx.status():find("reverse_sent=414") and #world.queue==1 and world.queue[1]==request)
            world:flush()
            assert(reload_state().inventory_tetris_storage.job.phase=="rollback")
            settle()
            for _,id in ipairs(chain) do assert(not world.boxes[id].pinned) end
            assert(med:parent()==world.boxes[chain[3]] and snapshot.inventory_tetris_storage.job.phase=="retrieve")
            audit()
            open();enter_leaf()
            print("PASS three-level withdrawal, delayed parent streaming, save in rollback, exact ownership and mass")
            local kg=extra:weight()
            local function delayed_withdrawal(offline)
                assert(storage.transfer(a,s,v,v.board.cells[3][2],false,7,3,false,false))
                frame()
                assert(#world.queue==1)
                local late=table.remove(world.queue)
                if offline then
                    hide()
                    world.online=false
                    objs[chain[3]]=nil
                    frame(6100);frame(6100)
                    assert(not tx.busy() and tx.hold_drops())
                    reload_state()
                    world.online=true
                    objs[chain[3]]=world.boxes[chain[3]]
                else
                    frame(6100);settle()
                    hide();reload_state()
                end
                assert(store.record(412).awaiting[414])
                local rows=E.inventory_tetris_diagnostics.report()
                assert(table.concat(rows," "):find("awaiting actor receipt #414",1,true))
                world.queue={late}
                world:deliver()
                frame(1100)
                assert(store.count(412)==1 and not store.record(412).awaiting)
                assert(math.abs(extra:weight()-kg+.1)<.0001)
                audit()
                open();v=popup(extra)
                for i=1,2 do assert(storage.enter(v,v.board.cells[1][1]));frame() end
                assert(lookup(414) and not v.board.cells[3][2])
                -- Save after a deposit has landed, but before its acknowledgement.
                local x,y=lookup(414).x,lookup(414).y
                assert(storage.transfer(a,s,v,lookup(414),true,2,3,false,false))
                frame();world:flush();hide()
                assert(reload_state().inventory_tetris_storage.job.phase=="store")
                settle();audit()
                assert(med:parent()==actor and store.count(412)==1)
                open()
                assert(lookup(414).x==x and lookup(414).y==y)
                v=popup(extra)
                for i=1,2 do assert(storage.enter(v,v.board.cells[1][1]));frame() end
                put(414,2,3)
                audit()
            end
            delayed_withdrawal(false)
            delayed_withdrawal(true)
            print("PASS late child after closed UI and reload updates both ancestors, interrupted deposit restores position")
            local function nested_release()
                close()
                equip(extra)
                hide()
                assert(slots[13]==extra and armor:parent()==actor and sm:parent()==world.boxes[chain[2]])
                local previous=world.server[22].parent_id
                world.server[22].parent_id=65535
                fire("actor_on_item_use",qr)
                assert(not tx.busy() and not marker and #world.queue==0)
                world.server[22].parent_id=previous
                fire("actor_on_item_use",qr)
                settle()
                local public=assert(world.boxes[marker])
                local stash_id=marker
                local r=store.record(marker)
                assert(r.pack==432 and public.children[510]==armor and not public.children[412])
                assert(not public.children[22] and not public.children[414] and store.count(510)==3)
                assert(reload_state().inventory_tetris_storage.records[marker].pack_key==r.key)
                -- Add a different item AFTER Quick Release. Lose just its
                -- client projection while the last original item is taken.
                actor:transfer_item(spare,public)
                public:transfer_item(armor,actor)
                world:flush()
                public.children[411]=nil
                reload_state()
                frame(600);frame()
                local report,issues=E.inventory_tetris_diagnostics.report()
                assert(issues==1 and table.concat(report," "):find("public stash",1,true))
                assert(marker==stash_id and not tx.busy() and not slots[13] and #world.queue==0)
                public.children[411]=spare
                public:transfer_item(spare,actor)
                world:flush()
                local token=world.tags[432]
                world.tags[432]=token+99
                frame(600)
                assert(marker==stash_id and not tx.busy() and #world.queue==0)
                world.tags[432]=token
                frame(600);frame()
                assert(#world.queue==1 and world.queue[1].item==extra)
                local delayed=table.remove(world.queue)
                frame(6100);settle()
                assert(marker==stash_id and store.record(marker).return_pending)
                reload_state()
                world.queue={delayed}
                gui.npc_id=stash_id
                for i=1,2 do
                    gui:LMode_TakeAll()
                    E.ui_hud_dotmarks.pick_up_backpack(stash_id)
                    E.inventory_tetris_release.request(stash_id)
                    frame(6100);frame()
                    assert(not tx.busy() and #world.queue==1 and world.queue[1]==delayed)
                    assert(store.record(stash_id).return_pending and not store.record(stash_id).request)
                    reload_state()
                end
                gui.npc_id=nil
                world:deliver()
                frame(600);settle()
                assert(slots[13]==extra and not marker and not world.boxes[stash_id] and not world.boxes[r.box])
                assert(not data.player_created_stashes[stash_id] and #world.queue==0)
                assert(armor:parent()==actor and sm:parent()==world.boxes[chain[2]] and med:parent()==world.boxes[chain[3]])
                audit()
                open();equip(spare);hide()
                reload_state();audit()
                open();enter_leaf()
            end
            nested_release()
            print("PASS nested Quick Release, server-only later deposit, wrong pack token, late return after save, same loaded Smersh")
            -- Same-section siblings in the same outer case. Relay through
            -- the player as in the actual one-window UI and reload between legs.
            local function relay()
                assert(storage.transfer(a,s,v,v.board.cells[3][2],false,7,3,false,false))
                settle();audit()
                assert(storage.back(v));frame()
                assert(storage.enter(v,v.board.cells[1][3]));frame()
                assert(v.path[3].id==511 and not store.record(511))
                put(414,6,3)
                assert(store.count(412)==1 and store.count(511)==1 and not lookup(414))
                hide();reload_state();audit();open()
                v=popup(extra)
                assert(storage.enter(v,v.board.cells[1][1]));frame()
                assert(storage.enter(v,v.board.cells[1][3]));frame()
                assert(v.board.cells[3][6].ids[1]==414)
                assert(storage.transfer(a,s,v,v.board.cells[3][6],false,7,3,false,false))
                settle();audit()
                assert(not store.record(511) and store.record(412).items[22])
                assert(storage.back(v));frame()
                assert(storage.enter(v,v.board.cells[1][1]));frame()
                put(414,2,3)
                assert(store.count(412)==2 and not lookup(414))
                audit()
            end
            relay()
            print("PASS same-section nested rig relay through player, reload, empty sibling retirement and ID conservation")
            local policy=E.inventory_tetris_profiles.case("it_case_armor")
            policy.max_weight=store.record(510).weight-.05
            assert(storage.transfer(a,s,v,v.board.cells[3][2],false,7,3,false,false))
            settle()
            assert(lookup(414) and store.count(412)==1 and math.abs(mass()-baseline)<.0001)
            assert(math.abs(extra:weight()-kg+.1)<.0001)
            assert(not storage.preview(v,lookup(414),2,3,false,true))
            local ok,why=storage.transfer(a,s,v,lookup(414),true,2,3,false,false)
            assert(not ok and why=="Outer case weight limit exceeded." and lookup(414))
            policy.max_weight=0
            assert(storage.transfer(a,s,v,lookup(414),true,2,3,false,false))
            policy.max_weight=store.record(510).weight+.05
            settle()
            assert(lookup(414) and store.count(412)==1 and math.abs(mass()-baseline)<.0001)
            policy.max_weight=0
            put(414,2,3)
            assert(math.abs(mass()-baseline)<.0001 and store.count(412)==2)
            assert(storage.back(v));frame()
            assert(storage.transfer(a,s,v,v.board.cells[4][1],false,7,3,false,false))
            settle()
            assert(lookup(512) and mask.upgrades.liner and math.abs(mass()-baseline)<.0001)
            local cx,cy=layout.vacancy(s.board,v.board.cells[1][1],false,false)
            assert(storage.transfer(a,s,v,v.board.cells[1][1],false,cx,cy,false,false))
            settle()
            assert(lookup(412) and store.count(412)==2 and store.count(510)==1 and math.abs(mass()-baseline)<.0001)
            hide()
            print("PASS armor case in spare pack, loaded Smersh, same-section rig, ID, upgrades and recursive weight")

            local box=obj(513,"it_case_docs",.6)
            local special=obj(514,"soulslike_rescuers_radio_frequency_note",.01)
            local folder=obj(515,"wide_paper",.015)
            local old=E.SYS_GetParam
            E.SYS_GetParam=function(t,k,f,d)
                if k=="wide_paper" and f=="inv_grid_width" then return 2 end
                if (k:match("^letter_") or k=="quest" or k==special:section() or k=="wide_paper") and f=="kind" then return "i_letter" end
                return old(t,k,f,d)
            end
            local satchel=obj(516,"equ_military_pack",2)
            ruck={box,special,quest,ammo,folder,satchel}
            for i=1,21 do ruck[#ruck+1]=obj(520+i,"letter_rf_tip_controller",.01) end
            for i=1,22 do ruck[#ruck+1]=obj(550+i,"letter_test_"..i,.01) end
            baseline=setup(true) -- legacy documents stack and split
            v=popup(box)
            assert(s.window.files and v.board.capacity==24 and not storage.accepts_item(v,lookup(514)))
            assert(not storage.accepts_item(v,lookup(418)) and not storage.accepts_item(v,lookup(415)))
            assert(#lookup(521).ids==21)
            put(521,1,1)
            assert(#v.board.cells[1][1].ids==20 and #v.board.cells[2][1].ids==1)
            for i=1,21 do put(550+i,1,i+2) end
            assert(lookup(515).w==2)
            local w=s.window
            mouse_x,mouse_y=w.x+80,w.y+11
            key(1,true)
            mouse_x,mouse_y=860,100
            frame();key(1,false)
            local paper=lookup(515)
            start(paper.x+1,paper.y)
            mouse_x,mouse_y=w.x+w.left+12,w.y+w.top+23.5*w.dy
            frame()
            assert(w.mark.shown and w.mark.w==w.dx and not w.ui.ghost.shown)
            key(1,false);settle()
            assert(store.count(513)==43 and v.board.used==24 and v.board.cells[24][1].w==1)
            assert(not storage.transfer(a,s,v,lookup(572),true,1,25,false,false))
            hide();reload_state();open()
            v=popup(box)
            local top=v.board.cells[1][1]
            assert(#top.ids==20 and store.count(513)==43 and v.board.used==24)
            local one=top.ids[1]
            local col,row=layout.vacancy(s.board,top,false,false)
            assert(storage.transfer(a,s,v,top,false,col,row,false,false,true))
            settle()
            assert(lookup(one) and #v.board.cells[1][1].ids==19 and store.count(513)==42)
            local wide=v.board.cells[24][1]
            assert(not storage.transfer(a,s,v,wide,false,s.board.cols,1,false,false))
            assert(not storage.transfer(a,s,v,wide,false,1,1,false,"pocket"))
            w=s.window
            mouse_x,mouse_y=w.x+80,w.y+11
            key(1,true);mouse_x,mouse_y=860,100;frame();key(1,false)
            local function papers()
                popup(satchel)
                local other=s.window
                local function point(w,x,y)
                    mouse_x,mouse_y=w.x+w.left+(x-.5)*w.dx,w.y+w.top+(y-.5)*w.dy
                    frame()
                end
                point(w,1,24);key(1,true)
                assert(w.drag.physical.w==2)
                key(19,true);key(19,false)
                point(other,18,other.board.rows-1)
                assert(other.mark.shown and other.mark.h==other.dy*2)
                assert(w.ui.ghost.shown and w.ui.ghost.angle_enabled)
                key(1,false);settle();audit()
                local p=store.record(516).items[515]
                assert(p.x==18 and p.y==other.board.rows-1 and p.rotated and p.w==2 and p.h==1 and not lookup(515))
                point(other,18,other.board.rows);key(1,true)
                point(w,1,24)
                assert(w.mark.shown and w.mark.h==w.dy and not w.ui.ghost.shown)
                key(1,false);settle();audit()
                assert(not store.record(516) and w.board.cells[24][1].ids[1]==515)
                mouse_x,mouse_y=other.x+other.width-15,other.y+11
                key(1,true);key(1,false);frame()
                assert(s.window==w and #s.windows==1)
                print("PASS document row to rotated last-column placement across windows and back")
            end
            papers()
            mouse_x,mouse_y=w.x+w.left+20,w.y+w.top+23.5*w.dy
            frame();key(1,true)
            assert(w.drag.physical.w==2)
            key(19,true);key(19,false)
            col,row=layout.vacancy(s.board,w.drag.physical,true,false)
            hover(col,row)
            assert(s.last_preview.ok and w.ui.ghost.shown)
            key(1,false);settle()
            assert(lookup(515).w==2 and lookup(515).rotated and store.count(513)==41)
            assert(math.abs(mass()-baseline)<.0001)
            hide()
            E.SYS_GetParam=old
            print("PASS 24 files, 20 per stack, Shift split, protected notes, full list, 2x1 paper drag, reload and rotation")
        end
        field_cases()
        local function wrist_tests()
            assert(not E.inventory_tetris_wrist.config())
            local stop=dofile("tests/wearable_devices.lua")(root,E,actor,objs)
            if not stop then print("SKIP Wearable Devices is not installed");return end
            local prior=E.SYS_GetParam
            E.SYS_GetParam=function(t,sec,k,d)
                if (sec=="wd_bracer" or sec=="wd_promin") and k=="inv_grid_width" then return 2 end
                return prior(t,sec,k,d)
            end
            local b,p,p2,watch,vektor=obj(600,"wd_bracer"),obj(601,"wd_promin"),obj(602,"wd_promin"),
                obj(603,"wd_metro_watch"),obj(604,"wd_vektor")
            local glow,blue,spare=obj(606,"device_glowstick"),obj(607,"device_glowstick_blue"),obj(608,"device_glowstick_blue")
            blue.condition=function() return .37 end
            ruck={b,p,p2,watch,vektor,glow,blue,spare}
            a.stack=true
            config["inventory_tetris/kit/loadout"]=true
            fire("load_state",{})
            world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
            world.online=true
            fire("actor_on_first_update")
            open()
            local baseline=mass()
            local wrist=E.inventory_tetris_wrist
            assert(s.kit and s.panes.wrist and not s.incomplete and #s.board.items==8)
            assert(lookup(607)~=lookup(608) and s.slot_pool.wrist_bar.count.text=="0 / 4")
            assert(not s.targets.side.icon.shown and not wrist.accepts("side",glow))
            local side,watch_slot=s.targets.side,s.targets.wrist
            assert(side.w==watch_slot.w and side.h==watch_slot.h and side.fill.texrect.x1==watch_slot.fill.texrect.x1)
            assert(side.bg.text=="Glow" and side.bg.x+side.bg.w<=watch_slot.bg.x+.001)
            assert(lookup(601)~=lookup(602))
            local q=s.panes
            assert(q.wrist.dy==q.pocket.dy and q.pocket.dy==q[false].dy and q[true].dy==q.pocket.dy)
            assert(q[true].slot.w==q[false].slot.w and q[true].slot.h==q[false].slot.h)
            assert(q.hip.y>q.pocket.bottom or (q.hip.y==q.pocket.y and q.hip.x>=q.pocket.x+q.pocket.width-.001))
            assert(q.wrist.y>q.hip.bottom or (q.wrist.y==q.hip.y and q.wrist.x>=q.hip.x+q.hip.width-.001))
            assert(q[false].y>math.max(q.hip.bottom,q.wrist.bottom))
            assert(not s.targets.bracer.icon.shown and not s.targets.wrist.icon.shown)
            assert(not s.targets.rig.icon.shown and not s.targets.rig.object)
            local function point(k)
                local t=s.targets[k]
                a:Scroll_SetPos(math.max(0,t.y-30),true)
                active_bag=a
                mouse_x,mouse_y=a.st.ox+t.x+t.w/2,a.st.oy+t.y+t.h/2
                frame()
                assert(E.inventory_tetris_slots.target(a,s)==k)
            end
            point("side")
            for _,x in ipairs({side.x+.01,side.x+side.w-.01}) do
                mouse_x=a.st.ox+x
                assert(E.inventory_tetris_slots.target(a,s)=="side")
            end
            mouse_x=a.st.ox+(side.x+side.w+watch_slot.x)/2
            assert(not E.inventory_tetris_slots.target(a,s),"Glow caption expanded the drop target")
            local function change(k,id)
                if id then
                    local it=assert(lookup(id))
                    start(it.x,it.y,layout.location(it))
                end
                point(k)
                if id then key(1,false) else key(2,true);key(2,false) end
                frame()
                assert(s.live and not s.incomplete and not s.dirty)
            end
            change("forearm",601)
            assert(lookup(601) and not wrist.worn(601))
            change("side",606)
            assert(lookup(606) and not wrist.worn(606))
            local prior_texture=E.utils_xml.get_icons_texture
            E.utils_xml.get_icons_texture=function(sec) return "item_"..sec end
            change("wrist",603)
            assert(wrist.worn(603) and not lookup(603))
            assert(s.targets.wrist.icon.shown and s.targets.wrist.icon.texture=="item_wd_metro_watch")
            local spec=E.wd_slots.get_mounted("wrist")
            local original=spec.get_section
            spec.get_section=function() return "wd_vektor" end
            assert(not wrist.worn(603) and E.inventory_tetris_inventory.loose(watch))
            spec.get_section=original
            local fetch=actor.object_id
            actor.object_id=function() return nil end
            assert(wrist.worn(603) and not E.inventory_tetris_inventory.loose(watch))
            actor.object_id=fetch
            change("bracer",600)
            change("forearm",601)
            assert(wrist.worn(601) and wrist.worn(600) and #s.board.items==5)
            change("side",602)
            assert(lookup(602) and not s.targets.side.object and not wrist.accepts("wrist",glow))
            local iterate=actor.iterate_inventory
            actor.iterate_inventory=function() error("glowstick hover rescanned inventory") end
            assert(E.inventory_tetris_slots.accepts(a,"side",glow))
            actor.iterate_inventory=iterate
            change("side",606)
            assert(wrist.worn(606) and not lookup(606) and s.slot_pool.wrist_bar.count.text=="4 / 4")
            change("side",607)
            assert(lookup(606) and lookup(608) and not lookup(607) and wrist.object("side")==blue)
            assert(s.targets.side.icon.shown and s.targets.side.icon.texture=="item_device_glowstick_blue")
            change("forearm",602)
            assert(wrist.worn(602) and lookup(601) and not lookup(602))
            local cargo=assert(E.inventory_tetris_packs.contents(s))
            assert(not cargo[607] and cargo[608] and not E.inventory_tetris_inventory.loose(blue))
            assert(cargo[601] and cargo[604] and not cargo[600] and not cargo[602] and not cargo[603])
            assert(not E.inventory_tetris_inventory.loose(p2) and not E.inventory_tetris_packs.cargo_allowed(b))
            local flags={ret_value=true}
            fire("ActorMenu_on_item_before_move",flags,nil,b,"trade")
            assert(flags.ret_value==false)
            change("bracer")
            assert(wrist.worn(603) and lookup(602) and lookup(600))
            assert(lookup(607) and not s.targets.side.icon.shown and s.slot_pool.wrist_bar.count.text=="1 / 4")
            local data={}
            E.wd_slots.save_state(data)
            E.wd_slots.load_state(data)
            change("bracer",600)
            assert(wrist.worn(602) and not wrist.worn(601))
            assert(wrist.object("side")==blue and lookup(608) and blue:condition()==.37)
            E.wd_slots.unmount("side")
            frame()
            assert(lookup(607) and not s.targets.side.object and not s.targets.side.icon.shown)
            change("side",607)
            point("side");key(1,true)
            local gx,gy=layout.vacancy(s.board,{w=1,h=1},false,false)
            hover(gx,gy,false);key(1,false);frame()
            assert(lookup(607).x==gx and lookup(607).y==gy and not wrist.worn(607))
            change("wrist",604)
            assert(wrist.worn(604) and lookup(603) and math.abs(mass()-baseline)<.0001)
            E.wd_slots.unmount("wrist")
            frame()
            assert(lookup(604) and not s.targets.wrist.object)
            assert(not s.targets.wrist.icon.shown)
            E.utils_xml.get_icons_texture=prior_texture
            change("wrist",603)
            point("wrist");key(1,true)
            local x,y=layout.vacancy(s.board,{w=1,h=1},false,false)
            hover(x,y,false);key(1,false);frame()
            assert(lookup(603).x==x and lookup(603).y==y and not wrist.worn(603))
            hide()
            -- WD keeps mounted devices in the native ruck. They are deliberately
            -- absent from the loose snapshot used to authorize an ammo merge.
            do
                local sec="ammo_9x19_fmj"
                local params={class="AMMO_S",kind="w_ammo",box_size=15,inv_grid_width=1,inv_grid_height=1}
                local get=E.SYS_GetParam
                E.SYS_GetParam=function(t,s,k,d) if s==sec and params[k] then return params[k] end return get(t,s,k,d) end
                local left,right=obj(15411,sec),obj(15399,sec)
                left.ammo_get_count=function() return 15 end
                right.ammo_get_count=left.ammo_get_count
                ruck={b,p2,left,right}
                local function pos(x) return {sec=sec,w=1,h=1,x=x,y=1,manual=true} end
                fire("load_state",{inventory_tetris={version=4,cols=18,items={[15411]=pos(4),[15399]=pos(8)}}})
                world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
                world.online=true
                fire("actor_on_first_update")
                open()
                assert(wrist.worn(600) and wrist.worn(602) and a.indx_id[600] and a.indx_id[602])
                assert(not lookup(600) and not lookup(602) and lookup(15399).x==8 and lookup(15411).x==4)
                start(8,1,false)
                hover(4,1,false)
                assert(s.last_preview.merge==15411)
                release(4,1,true,false)
                settle()
                assert(lookup(15411)==lookup(15399),"cyan FMJ merge cancelled with a worn bracer")
                assert(lookup(15411).x==4 and E.inventory_tetris_cases.rounds(lookup(15411),objs)==30)
                assert(a.indx_id[600] and a.indx_id[602] and wrist.worn(600) and wrist.worn(602))
                -- Either packet can represent the same 20-round stack.
                -- Change the counts relative to the current native head.
                for _,full_head in ipairs({false,true}) do
                    local ids=lookup(15411).ids
                    local full,partial=ids[full_head and 1 or 2],ids[full_head and 2 or 1]
                    objs[full].ammo_get_count=function() return 15 end
                    objs[partial].ammo_get_count=function() return 5 end
                    key(9,true)
                    start(4,1,false)
                    release(8,1,true,false)
                    key(9,false)
                    settle()
                    assert(lookup(full).x==8 and lookup(partial).x==4,"Shift-drag must move the 15-round FMJ packet")
                    assert(E.inventory_tetris_cases.rounds(lookup(full),objs)==15 and E.inventory_tetris_cases.rounds(lookup(partial),objs)==5)
                    start(8,1,false)
                    release(4,1,true,false)
                    settle()
                    assert(lookup(full)==lookup(partial) and E.inventory_tetris_cases.rounds(lookup(full),objs)==20)
                end
                print("PASS 9x19 FMJ Shift-drag moves 15 and leaves 5 with either packet at the head")
                hide()
                E.SYS_GetParam=get
                print("PASS 9x19 FMJ merge with worn bracer and Promin in the native ruck")
            end
            -- Four cells fit the bracer and Promin but not the glowstick too.
            local old=slots[13]
            slots[13]=obj(605,"custom_pack")
            ruck={b,p2,blue}
            assert(E.wd_slots.mount(blue,true))
            for i=1,14 do ruck[#ruck+1]=obj(610+i,"tool") end
            a.stack=false
            fire("load_state",{})
            world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
            world.online=true
            fire("actor_on_first_update")
            open()
            assert(s.board.capacity==18 and s.board.used==14 and wrist.worn(607))
            change("bracer")
            assert(wrist.worn(600) and wrist.worn(602) and wrist.worn(607) and not s.review)
            change("side")
            assert(lookup(607) and s.board.used==15 and not wrist.worn(607))
            change("bracer")
            assert(wrist.worn(600) and wrist.worn(602) and not s.review)
            hide()
            slots[13]=old
            stop()
            a.stack=true
            E.SYS_GetParam=prior
            config["inventory_tetris/kit/loadout"]=false
            print("PASS WD bracer, Promin, glowstick and watch, exact ID swaps and remounts, Quick Release exclusion, full-pack refusal")
        end
        wrist_tests()
        local function direct_tests()
            local clinical=obj(712,"it_case_medical",1)
            local tin=obj(713,"test_tin",.5)
            local m1,m2,m3=obj(714,"medkit",.1),obj(715,"medkit",.1),obj(716,"medkit",.1)
            local rig=obj(717,"it_rig_smersh",2)
            local pack=obj(718,"equ_military_pack",1.5)
            local armor=obj(719,"it_case_armor",1)
            local tool=obj(720,"tool",.1)
            local spare=obj(721,"it_case_hip",1)
            local supply=obj(722,"bandage",.15)
            local food=obj(723,"water",.4)
            ruck={clinical,tin,m1,m2,m3,rig,pack,armor,tool,spare,supply,food}
            fire("load_state",{inventory_tetris={version=4}})
            world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,fire,slots)
            world.online=true
            fire("actor_on_first_update")
            a.stack=true
            open()
            local initial=mass()
            local function intact()
                assert(math.abs(mass()-initial)<.0001)
                local lines,issues=E.inventory_tetris_diagnostics.report()
                assert(issues==0,table.concat(lines,"\n"))
                for id,r in store.records() do assert(store.intact(r),id) end
            end
            local function drag(id,to,ok,shift)
                local it,hit=assert(lookup(id)),assert(lookup(to))
                if shift then key(9,true) end
                start(it.x,it.y,layout.location(it))
                if shift then key(9,false) end
                local w,h=layout.size(hit,hit.rotated)
                release(hit.x+w-1,hit.y+h-1,ok,layout.location(hit))
                assert(tx.busy()==ok)
            end
            local function browse(o)
                local v=popup(o)
                local w=s.window
                mouse_x,mouse_y=w.x+80,w.y+10
                key(1,true)
                mouse_x,mouse_y=850,90
                frame()
                key(1,false)
                return v
            end
            local function point(it)
                local w=s.window
                mouse_x=w.x+w.left+(it.x-.5)*w.dx
                mouse_y=w.y+w.top+(it.y-.5)*w.dy
                a:Update()
            end
            local function cross(v,id,to)
                local it
                for _,p in ipairs(v.board.items) do
                    for _,n in ipairs(p.ids) do if n==id then it=p end end
                end
                point(assert(it))
                key(1,true)
                assert(s.window.drag)
                local hit=assert(lookup(to))
                hover(hit.x,hit.y,layout.location(hit))
                assert(s.last_preview.direct and s.last_preview.ok)
                key(1,false)
                assert(tx.busy())
            end
            drag(720,713,false)
            assert(not store.record(713) and lookup(720) and not next(world.queue))
            drag(714,713,true,true)
            frame()
            assert(#world.queue==1 and world:deliver():id()==lookup(714).ids[1])
            settle()
            assert(store.count(713)==1 and #lookup(715).ids==2)
            local function cold_hover()
                local dest=store.record(713)
                local box=world.boxes[dest.box]
                objs[dest.box]=nil
                world.online=false
                local it,hit=lookup(715),lookup(713)
                start(it.x,it.y,layout.location(it))
                hover(hit.x,hit.y,layout.location(hit))
                assert(s.last_preview.pending and box.pinned and not tx.busy())
                key(1,false)
                assert(not tx.busy() and not box.pinned and #world.queue==0)
                world.online=true
                start(it.x,it.y,layout.location(it))
                hover(hit.x,hit.y,layout.location(hit))
                assert(s.last_preview.pending)
                frame(200)
                assert(s.last_preview.ok and s.last_preview.direct)
                world.tags[dest.box]=dest.key+1
                key(1,false)
                assert(not tx.busy() and store.count(713)==1 and #world.queue==0)
                world.tags[dest.box]=dest.key
                store.unpin(dest)
                assert(not box.pinned)
                print("PASS cold target waits for verified contents, cancels and rechecks identity on release")
            end
            cold_hover()
            drag(715,712,true)
            settle()
            assert(store.count(712)==2 and not lookup(715) and not lookup(714))
            assert(store.record(712).items[715].x==store.record(712).items[714].x)
            intact()
            print("PASS closed shell gesture, last-cell targeting, refusal without allocation, Shift one and whole stack")
            local function interrupt(order,both,keep)
                local v=browse(clinical)
                if both then
                    local source=s.window
                    popup(tin)
                    local dest=s.window
                    local function here(w,x,y)
                        mouse_x,mouse_y=w.x+w.left+(x-.5)*w.dx,w.y+w.top+(y-.5)*w.dy
                        a:Update()
                    end
                    here(source,1,1);key(1,true)
                    here(dest,2,1);key(1,false)
                    assert(tx.busy() and #s.windows==2)
                else cross(v,715,713) end
                if order then
                    frame()
                    assert(#world.queue==2)
                    for _,index in ipairs(order) do
                        local e=world.queue[index]
                        assert(e.from:id()==store.record(712).box and e.to:id()==store.record(713).box)
                        world:deliver(index)
                    end
                end
                world.queue={}
                hide()
                local saved=reload_state().inventory_tetris_storage
                assert(saved.version==4 and saved.job.context.from_path and saved.job.context.request.automatic==not both)
                if order and #order>0 then
                    frame()
                    assert(#world.queue==#order)
                    world:deliver()
                    local pending=world.queue[1]
                    if not keep then world.queue={} end
                    assert(reload_state().inventory_tetris_storage.job.phase=="rollback")
                    if pending then
                        local n=keep and 1 or 0
                        frame(5900)
                        assert(#world.queue==n and tx.busy(),"private recovery did not wait for receipts")
                        frame(200)
                        assert(not tx.busy() and tx.hold_drops() and #world.queue==n,"private compensation replayed")
                        reload_state()
                        frame(6100)
                        assert(#world.queue==n and (not keep or world.queue[1]==pending))
                        assert(store.count(712)==1 and store.count(713)==2)
                        assert(store.record(713).items[pending.item:id()] and not store.record(712).items[pending.item:id()])
                        intact()
                        -- The confirmed split survives a second save even
                        -- if the game never delivers the outstanding ID.
                        -- Now present the original event, without a retry.
                        if not keep then world.queue={pending} end
                        world:flush()
                        store.refresh(true)
                        assert(store.record(712).items[714].x==store.record(712).items[715].x)
                    end
                end
                settle()
                open()
                local box=world.boxes[store.record(712).box]
                assert(box.children[715]==m2 and box.children[714]==m1 and store.count(712)==2)
                assert(store.count(713)==1 and not lookup(715) and not lookup(714))
                intact()
            end
            interrupt()
            for _,order in ipairs({{},{1},{2},{1,1},{2,1}}) do interrupt(order) end
            interrupt(nil,true)
            interrupt({2,1},true,true)
            for _,order in ipairs({{},{1},{2},{1,1},{2,1}}) do interrupt(order,true) end
            print("PASS two open cases at six interruption points, split owners and no replay after recovery timeout")
            local v=browse(clinical)
            cross(v,715,713)
            settle()
            assert(store.count(713)==3 and not store.record(712) and v.board.used==0)
            assert(store.record(713).items[715].x~=store.record(713).items[714].x)
            E.inventory_tetris_window.close(s)
            hide();reload_state();open()
            intact()
            print("PASS locker-to-locker delivery and six interruption points, repeated recovery saves and exact IDs")
            -- A refused delivery can still arrive after the source has
            -- been restored and another save has been loaded.
            v=browse(tin)
            cross(v,715,712)
            frame()
            local late=table.remove(world.queue)
            assert(late and #world.queue<=1)
            local late_id=late.item:id()
            world.queue={}
            frame(6100)
            frame()
            assert(not tx.busy() and store.count(713)==3 and store.count(712)==0)
            hide();reload_state()
            local r,dest=store.record(713),store.record(712)
            assert(r.forward[late_id] and dest.arrivals[late_id] and not dest.items[late_id])
            local expected=dest.arrivals[late_id]
            world.queue={late}
            world:flush()
            local original=world.tags[dest.box]
            world.tags[dest.box]=original+100
            store.refresh(true)
            assert(r.items[late_id] and store.count(713)==3)
            world.tags[dest.box]=original
            store.refresh(true)
            assert(not r.items[late_id] and store.count(713)==2 and store.count(712)==1)
            local hint=dest.items[late_id]
            assert(hint.x==expected.x and hint.y==expected.y and hint.rotated==expected.rotated)
            reload_state();open()
            intact()
            print("PASS late locker handover after timeout and reload retains placement, recycled destination rejected")
            -- One delivery succeeds, the other is refused. A stalled
            -- reversal must leave the arrived object in ONE manifest.
            v=browse(tin)
            cross(v,714,712)
            frame()
            assert(#world.queue==2)
            local moved=world:deliver():id()
            world.queue={}
            frame(6100)
            local reverse=assert(table.remove(world.queue))
            assert(reverse.item:id()==moved)
            frame(6100)
            assert(not tx.busy() and tx.hold_drops())
            hide();reload_state()
            assert(store.count(713)==1 and store.count(712)==2 and store.record(712).items[moved])
            intact()
            world.queue={reverse}
            world:flush()
            store.refresh(true)
            assert(store.count(713)==2 and store.count(712)==1 and store.record(713).items[moved])
            intact()
            open();hide();open()
            print("PASS partial private delivery, refused compensation, late reverse receipt and ownership after load")
            drag(720,717,true);settle()
            drag(717,719,true);settle()
            drag(719,718,true);settle()
            hide();reload_state();open()
            intact()
            assert(store.count(717)==1 and store.count(719)==1 and store.count(718)==1)
            assert(math.abs(pack:weight()-4.6)<.0001)
            v=browse(pack)
            assert(storage.enter(v,v.board.items[1]))
            frame()
            assert(storage.enter(v,v.board.items[1]))
            frame()
            cross(v,720,721)
            settle()
            assert(not store.record(717) and store.count(721)==1)
            assert(math.abs(pack:weight()-4.5)<.0001)
            intact()
            E.inventory_tetris_window.close(s)
            -- First from a player cell into a closed nested target,
            -- then from that very parent into its child without a bounce.
            drag(722,718,true);settle()
            drag(713,718,true);settle()
            v=browse(pack)
            local function in_view(id)
                for _,it in ipairs(v.board.items) do
                    if it.ids[1]==id then return it end
                end
                error("missing child #"..id)
            end
            local water=lookup(723)
            start(water.x,water.y,layout.location(water))
            point(in_view(713))
            assert(s.window.mark.shown)
            key(1,false)
            assert(not tx.busy() and lookup(723))
            point(in_view(722));key(1,true)
            point(in_view(713));key(1,false)
            assert(tx.busy())
            frame()
            assert(#world.queue==1 and world.queue[1].from:id()==store.record(718).box)
            assert(world.queue[1].to:id()==store.record(713).box)
            settle()
            assert(store.count(718)==2 and store.count(713)==3)
            intact()
            local case=lookup(712)
            start(case.x,case.y,layout.location(case))
            point(in_view(719));key(1,false)
            assert(not tx.busy() and lookup(712))
            E.inventory_tetris_window.close(s)
            drag(721,718,true);settle()
            v=browse(pack)
            water=lookup(723)
            start(water.x,water.y,layout.location(water))
            point(in_view(721));key(1,false)
            assert(tx.busy())
            settle()
            assert(store.count(721)==2 and not lookup(723))
            intact()
            hide()
            reload_state();intact()
            print("PASS closed Smersh to armor to pack, nested withdrawal, parent-to-child deposit and exact tree weight")
            open()
            equip(pack)
            hide()
            fire("actor_on_item_use",qr)
            settle()
            local public=world.boxes[assert(marker)]
            assert(public.children[719]==armor and public.children[713]==tin and public.children[721]==spare)
            assert(not public.children[717] and not public.children[720] and not public.children[723])
            reload_state()
            public:transfer_item(armor,actor)
            public:transfer_item(spare,actor)
            world:flush()
            frame(600)
            assert(marker and not slots[13] and store.count(721)==2)
            public:transfer_item(tin,actor)
            world:flush()
            frame(600);settle()
            assert(not marker and slots[13]==pack and store.count(713)==3)
            assert(store.record(721).items[720] and store.record(721).items[723])
            reload_state();intact()
            print("PASS Quick Release after direct deposits, saved public stash and original pack return on final pickup")
        end
        direct_tests()
        config["inventory_tetris/kit/loadout"]=true
        loot_tests(popup,"slot_drags")
        loot_tests(popup,"pack_mounts",nil,"it_pack_freighter")
        loot_tests(popup,"pouches")
        for _,sample in ipairs({
            -- Shell, packed footprint, magazine footprint and target, optional attachment.
            {"cutaway",2,2,1,2,2,1}, {"marsh",1,3,1,3,2,1},
            {"issue",2,2,1,2,3,1}, {"hunter",2,2,1,2,3,1,true},
            {"drum",2,3,2,2,3,2}, {"patrol",2,3,2,2,3,1},
            {"type56",2,3,1,3,4,1}, {"scout",2,3,1,3,7,1,false,"tall","left"},
            {"field_mk2",2,3,1,3,5,1,true,"utility","left"},
            {"gunner",2,3,1,3,10,1,false,"advanced","left"},
            {"smersh",2,3,2,2,11,1,false,"large","right"},
            {"assault_mk2",3,3,1,2,14,1,false,"medium","right"},
        }) do
            loot_tests(popup,"roster",sample)
        end
        loot_tests(popup,"balance")
        loot_tests(popup,"actions")
        loot_tests(popup,"labels")
        loot_tests(popup,"loot_fit")
        loot_tests(popup,"stacking")
        loot_tests(popup,"hips")
        loot_tests(popup,"field_cycle")
        loot_tests(popup,"shortcuts")
        loot_tests(popup,"recovery")
        if arg[4]=="backpacks" then
            dofile("tests/backpack_cycles.lua")(E,slots,obj,loot_tests,popup)
        end
        loot_tests(popup,"endurance")
        loot_tests(popup,"selection")
        loot_tests(popup,"groups")
        loot_tests(popup,"bulk")
        loot_tests(popup,"sorting")
        loot_tests(popup,"tooltips")
        loot_tests(popup,"sizes")
        loot_tests(popup,"pickups")
        loot_tests(popup,"lockers")
        config["inventory_tetris/kit/loadout"]=false
        loot_tests(popup,true)
        loot_tests(popup)
        E.utils_xml.get_icons_texture=tex
    end
    case_tests()
    gui.On_Item_Update=nil
    ruck=original_ruck
    carried[22]=nil
end
backpack_tests()

local function binder_tests()
    ruck={objs[230]}
    callbacks.load_state({})
    mb.loadout_slots,mb.loadout_bonus_providers={},{}
    mb.get_loadout_slots=function() return 7,7,7 end
    function actor:iterate_belt(fn) fn(self,objs[231]) end
    execute(method(binderSource,"register_loadout_bonus")..method(binderSource,"update_loadout_slots")
        ..method(binderSource,"get_loadout_size"),mb,"Priler capacity")
    mb.register_loadout_bonus(function()
        local a,b,c=mb.get_loadout_slots("test_third_party_bonus")
        return {small=a,medium=b,large=c}
    end)
    local function totals(x,y,z)
        mb.update_loadout_slots()
        local r=mb.get_loadout_size()
        assert(r.small==x and r.medium==y and r.large==z)
        assert(mb.get_loadout_slots("test_third_party_bonus")==7)
    end
    callbacks.actor_on_first_update()
    callbacks.actor_on_first_update()
    totals(0,0,0)
    assert(gear.wear(objs[230]))
    totals(0,0,18)
    equipment(7,"skat_base")
    equipment(13,nil)
    totals(0,0,18)
    gear.options({enabled=true,reloads=false})
    totals(0,0,18)
    gear.options({enabled=false})
    totals(28,28,28)
    gear.options({enabled=true,reloads=true})
    totals(0,0,18)
    callbacks.server_entity_on_unregister({id=230})
    totals(0,0,0)
    fit("it_rig_smersh")
    totals(0,0,19)
    local server,load=E.alife_object,E.se_load_var
    local left,right=obj(881,"it_pouch_advanced"),obj(882,"it_pouch_medium")
    local tokens={[881]=5,[882]=7}
    E.alife_object=function(id)
        if tokens[id] then return {parent_id=actor:id(),section_name=function()return objs[id]:section()end} end
        if server then return server(id) end
    end
    E.se_load_var=function(id,_,k)
        if k=="inventory_tetris_mount_key" then return tokens[id] end
        if load then return load(id,nil,k) end
    end
    local worn=gear.saved()
    worn.mounts={left={id=881,sec=left:section(),key=5},right={id=882,sec=right:section(),key=7}}
    gear.load(worn)
    totals(0,0,29)
    tokens[881]=6
    totals(0,0,23)
    tokens[882]=8
    totals(0,0,19)
    gear.load(nil)
    totals(0,0,0)
    E.alife_object,E.se_load_var=server,load
    print("PASS Priler runtime capacity both expansion mounts, stale ID rejection, full removal")
    print("PASS independent Mags capacity, belt, backpack and outfit exclusions, disable and unregister")
end
binder_tests()
dofile("tests/reloads.lua")(method,execute,binderSource,magSource)

-- Execute GAMMA's actual two-pass loot opening. In particular run the
-- player CC update BETWEEN the empty reset and the real list, and save
-- then. Direct Reinit tests alone cannot exercise this ordering.
local function stash_tests()
    execute(method(inv,"UIInventory:ParseInventory"),I,"native loot inventory")
    local npc={id=function() return 909 end,name=function()return "stash" end}
    local gift=obj(520,"tool")
    gift.parent=function()return npc end
    function npc:iterate_inventory_box(fn) fn(self,gift) end
    I.IsInvbox=function(o)return o==npc end
    I.IsStalker=function()return false end
    I.get_object_by_id=function(id)if id==909 then return npc end end
    I.SendScriptCallback=function(name,...) if callbacks[name] then callbacks[name](...) end end
    gui.npc_id,gui.npc_is_box,gui.possible_kind=909,true,{s_all=true}
    gui.flags,gui.bag_id={}, {actor_bag=1,npc_bag=2}
    gui.Reset,gui.UpdateInfo,gui.LMode_TransferInfo=noop,noop,noop
    gui.box_init_update={state=false}
    function gui:IsInvOwner(o)return o==actor end
    function gui:GetPartner()return npc end
    local moved={}
    gui.On_Item_Update=noop
    function gui:On_Item_Exchange(from,to,o)
        assert(from==actor and to==npc and not moved[o:id()])
        moved[o:id()]=true
    end
    local stash=gui.CC.npc_bag
    stash.prof:Show(true)
    a.stack=true
    a.prof:Show(true)
    local rig,med,med2,ammo,spare=obj(501,"it_rig_smersh"),obj(502,"medkit"),obj(503,"medkit"),obj(504,"ammo"),obj(505,"medkit")
    local gun,belt,stored,dummy=obj(506,"rifle"),obj(507,"part"),obj(508,"bandage"),obj(509,"items_anm_dummy")
    local pack=obj(510,"equ_military_pack")
    slots[3],slots[13]=gun,pack
    equipment(7,"medium_trenchcoat_base")
    local ammo2=obj(511,"ammo")
    ruck={rig,med,med2,ammo,spare,stored,ammo2}
    local world=dofile("tests/storage_world.lua")(E,actor,objs,ruck,I.SendScriptCallback,slots)
    world.online=true
    local holder={id=function()return 513 end}
    stored.owner=holder
    world.server[508].parent_id=513
    table.remove(ruck,6)
    -- Native projections can contain equipped/belt/dummy entries, or
    -- an already stored item from a previous view.
    for _,o in ipairs({gun,belt,dummy,active_weapon}) do ruck[#ruck+1]=o end
    function actor:is_on_belt(o) return o==belt end
    local function pos(sec,x,y,where)
        return {x=x,y=y,w=1,h=1,manual=true,sec=sec,rig=where==true,pocket=where=="pocket"}
    end
    local initial={inventory_tetris={version=4,cols=18,rig_rows=3,worn={id=501,sec=rig:section()},items={
        [502]=pos("medkit",2,3,true),[503]=pos("medkit",2,3,true),
        [504]=pos("ammo",1,1,"pocket"),[511]=pos("ammo",1,1,"pocket"),
        [505]=pos("medkit",8,3,false),[506]=pos("rifle",1,1,false),[508]=pos("bandage",5,3,false),
    }}}
    callbacks.load_state(initial)
    callbacks.actor_on_first_update()
    local function saved()
        local d={}
        callbacks.save_state(d)
        local p=d.inventory_tetris.items
        assert(d.inventory_tetris.worn.id==501 and p[502].rig and p[503].rig and p[502].y==3)
        assert(p[504].pocket and p[511].pocket and p[505].x==8 and not p[505].rig)
        return d
    end
    local function exact()
        s=check()
        assert(not s.partial and not s.review and s.board.rig.used==1 and s.board.pockets.used==1)
        local counts={}
        for _,it in ipairs(s.board.items) do
            for _,id in ipairs(it.ids) do
                assert(not counts[id])
                counts[id]=layout.location(it)
            end
        end
        assert(counts[502] and counts[503] and counts[504]=="pocket" and counts[511]=="pocket" and counts[505]==false)
        for _,id in ipairs({501,506,507,508,509,510,active_weapon:id()}) do
            assert(counts[id]==nil and not lookup(id))
            if a.indx_id[id] then assert(a.cell[a.indx_id[id]].cell.x<0) end
        end
        local p=saved().inventory_tetris.items
        assert(not p[506] and not p[508])
        assert(access.in_rig(med2) and access.accessible(ammo) and not access.accessible(spare))
    end
    for i=1,3 do
        gui:LMode_Init(npc)
        show()
        assert(gui.box_init_update.state)
        a:Update()
        assert(not a.inventory_tetris_state.board and gui:LMode_PutAll()==false)
        saved()
        tick=tick+5
        gui:LMode_Init(npc)
        gui:LMode_RefreshInventories()
        a:AddItem(stored)
        a:Update()
        stash:Update()
        exact()
        assert(stash:GetCell_ID(520))
        assert(gui:Cond_Move(med,"actor_bag") and not gui:Cond_Move(gun,"actor_bag"))
        assert(not gui:Cond_Move(stored,"actor_bag") and not gui:Cond_Move(belt,"actor_bag"))
        assert(not gui:Cond_Move(rig,"actor_bag"))
        assert(gui:Action_Move(506,"actor_bag")==false and gui:Action_Move(rig,"actor_bag")==false)
        assert(gui:Action_Move(508,"actor_bag")==false and gui:Action_Move(pack,"actor_equ")==false)
        local before=#drops
        gui:Action_Drop(gun,"actor_bag")
        gui:Action_Drop_All(stored,"actor_bag")
        assert(#drops==before)
        moved={}
        gui:Action_Move(med,"actor_bag")
        assert(moved[502])
        moved={}
        gui:LMode_PutAll()
        assert(moved[505])
        for id in pairs(moved) do assert(id==505) end
        gui.update_info=false
        if i<3 then hide(); callbacks.load_state(saved()) end
    end
    print("PASS real two-stage GAMMA stash open, same-section rig stacks, pockets, slots, belt, stored items and Move All")
    -- Perform a real stow/retrieve through the transaction adapter
    -- with the loot window still open and native cells lagging.
    local function settle()
        for i=1,10 do
            tick=tick+50
            world:flush()
            callbacks.actor_on_update()
            a:Update()
            if not E.inventory_tetris_transfer.busy() then
                gui:LMode_RefreshInventories()
                a:Update()
                return
            end
        end
        error("stash handover stuck")
    end
    assert(E.inventory_tetris_rigs.change(a,s,nil))
    settle()
    local record=assert(E.inventory_tetris_storage.record(501))
    assert(record.count==2 and med:parent()==world.boxes[record.box] and med2:parent()==med:parent())
    assert(lookup(501) and not lookup(502) and not lookup(503) and lookup(505))
    hide()
    local stowed={}
    callbacks.save_state(stowed)
    callbacks.load_state(stowed)
    callbacks.actor_on_first_update()
    gui:LMode_Init(npc)
    show()
    a:Update()
    gui:LMode_Init(npc)
    a:AddItem(med) -- old native cells can still refer to the private box
    a:AddItem(med2)
    a:Update();a:Update()
    assert(lookup(501) and not lookup(502) and not lookup(503) and lookup(505))
    assert(not access.accessible(med) and access.accessible(ammo))
    moved={}
    gui:LMode_PutAll()
    assert(moved[501] and moved[505] and not moved[502] and not moved[503] and not moved[504])
    gui.update_info=false
    assert(E.inventory_tetris_rigs.change(a,s,rig))
    settle()
    exact()
    assert(med:parent()==actor and med2:parent()==actor and not E.inventory_tetris_storage.record(501))
    print("PASS loaded Smersh in a live loot view, save, stale box cells and exact stack restoration")
    -- Force an illegal cross-grid child in a pooled native stack.
    local ci=lookup(502).ci
    a:RemoveItem_byID(505)
    assert(ci:AddChild(spare))
    a:AddIndex(505,"medkit",ci.indx)
    assert(gui:Action_Drop_All(med,"actor_bag")==false and gui:Action_Move(505,"actor_bag")==false)
    a:Update()
    saved()
    a:Update()
    exact()
    assert(lookup(505)~=lookup(502))
    -- Refresh lag and a temporarily omitted item must not mutate
    -- membership, authorize a drop, or stow a partial backpack.
    local parse=gui.ParseInventory
    gui.ParseInventory=function(self,...)
        local list=parse(self,...)
        for i,v in pairs(list) do if v:id()==503 then list[i]=nil end end
        return list
    end
    a:RemoveItem_byID(503)
    a:Update();a:Update()
    assert(s.partial and s.incomplete and not E.inventory_tetris_packs.contents(s))
    assert(not E.inventory_tetris_rigs.change(a,s,nil) and not E.inventory_tetris_transfer.busy())
    saved()
    gui.ParseInventory=parse
    gui:LMode_RefreshInventories()
    a:Update()
    exact()
    world.server[502].parent_id=513
    s.dirty=true
    a:Update()
    assert(s.incomplete and not access.in_rig(med) and not E.inventory_tetris_packs.contents())
    assert(gui:LMode_PutAll()==false)
    saved()
    world.server[502].parent_id=0
    tick=tick+400
    a:Update()
    exact()
    print("PASS mixed stack repair, transient omissions, conflicting server ownership and recovery without overwriting positions")

    local previous=ruck
    ruck={}
    a:Reinit({})
    a:Update()
    assert(s.partial and s.incomplete and not E.inventory_tetris_packs.contents())
    saved()
    ruck=previous
    gui:LMode_RefreshInventories()
    a:Update()
    exact()
    local item=lookup(505)
    start(item.x,item.y,false)
    slots[1]=spare
    callbacks.actor_item_to_slot(spare)
    key(1,false)
    a:Update()
    assert(not s.drag and not lookup(505) and not access.in_rig(spare))
    assert(not next(E.inventory_tetris_packs.contents(s)))
    slots[1]=nil
    callbacks.actor_item_to_ruck(spare)
    a:Update()
    assert(lookup(505) and not lookup(505).rig)
    -- A new container in slot 13 with the very same section still
    -- invalidates a preview, even if a callback hasn't fired yet.
    local drops_before=#drops
    slots[13]=obj(515,"custom_pack")
    local big=obj(516,"rifle")
    ruck[#ruck+1]=big
    a:AddItem(big)
    a:Update() -- a stale native rifle stack may require one clean sorter pass
    a:Update()
    assert(s.review and #s.review.drop>0)
    slots[13]=obj(517,"custom_pack")
    hide()
    assert(#drops==drops_before)
    print("PASS equip during drag, field cargo exclusion and same-section equipment swap before ground commit")
end
stash_tests()
