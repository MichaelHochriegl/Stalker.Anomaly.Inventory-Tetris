-- Build the real tree before the actor exists. All settings writes below
-- go to the simulated AXR table, never to the installed game.
local ini=dofile("tests/ini.lua")
local function setup(values,custom)
    local config={}
    function config:r_value(section,key,typ)
        assert(section=="mcm")
        return values[key]
    end
    function config:w_value(section,key,v)
        assert(section=="mcm" and key:match("^inventory_tetris/%w+/%w"))
        values[key]=v
    end
    local E=setmetatable({axr_main={config=config},ini_file=function(file)
        return ini(file,custom and custom[file:match("([%w_]+)%.ltx$")])
    end,ui_mcm={get=function() error("get during discovery") end}}, {__index=_G})
    E._G=E
    for _,mod in ipairs({"layout","inventory","profiles","controls","mcm"}) do
        local name="inventory_tetris_"..mod
        E[name]=setmetatable({},{__index=E})
        setfenv(assert(loadfile("gamedata/scripts/"..name..".script")),E[name])()
    end
    return E,E.inventory_tetris_mcm.on_mcm_load()
end

local pages={"kit","items","windows","loot","access","crafting","menus","keys","support"}
local labels={ui_mcm_menu_inventory_tetris=true}
local function inspect(menu,coords)
    local options={}
    assert(menu.id=="inventory_tetris" and not menu.sh and #menu.gr==#pages)
    local buttons=0
    for i,p in ipairs(menu.gr) do
        assert(p.id==pages[i] and p.sh and p.text)
        labels[p.text]=true
        local count,ids=0,{}
        for _,v in ipairs(p.gr) do
            assert(not ids[v.id] and not v.id:match("_override$"),v.id)
            ids[v.id]=true
            if v.text then
                labels[v.text]=true
            else
                local hint="ui_mcm_"..(v.hint or ("inventory_tetris_"..p.id.."_"..v.id))
                labels[hint],labels[hint.."_desc"]=true,true
                if v.type=="button" then
                    buttons=buttons+1
                    assert(not v.val and not v.def and p.id=="support" and v.functor_ui)
                else
                    assert(not options[v.id] and v.def~=nil and v.val,v.id)
                    options[v.id]=v
                    count=count+1
                    if v.content then
                        local match=false
                        for _,choice in ipairs(v.content) do
                            if choice[1]==v.def then match=true end
                            labels["ui_mcm_lst_"..choice[2]]=true
                        end
                        assert(match,v.id)
                    end
                end
            end
        end
        assert(count==({coords and 19 or 17,13,5,7,8,6,10,11,2})[i],p.id.." "..count)
    end
    assert(buttons==5)
    return options
end
local blank={}
local E,menu=setup(blank)
local stock=inspect(menu,false)
assert(stock.auto_sort_loot.def==true and stock.auto_sort_loot.type=="check")
assert(stock.stash_stacking.def==true and stock.stash_stacking.type=="check")
assert(stock.multi_select.def and stock.key_select.def==26)
assert(stock.selection_scroll.def==6 and stock.selection_delay.def==250)
assert(not next(blank) and stock.key_send.def==-1 and stock.require_mag_space.def)
assert(stock.max_open.def==4 and stock.delay_ms.def==400 and stock.window_scale.def==100)
assert(stock.kit_layout.def==1 and stock.kit_layout.type=="list" and stock.kit_layout.content[2][2]=="it_adaptive")
assert(stock.cell_target.def==1 and stock.cell_target.type=="list" and stock.target_pixels.def==40)
assert(stock.target_pixels.min==24 and stock.target_pixels.max==64)
assert(stock.gameplay_space.def==15 and stock.gameplay_space.min==0 and stock.gameplay_space.max==35)
local crafting={"nested_carried","nested_workbench","nested_nearby","nested_toolkits","prefer_stored","prefer_partial_materials"}
for _,id in ipairs(crafting) do assert(stock[id].def==true,id) end
local custom={
    backpacks={crafting={nested_carried="false",nested_nearby="false",prefer_partial_materials="false"}},
    interaction={preferences={auto_sort_loot="false",lines="false",strict_loose="true",logging="true"},
        stacking={stash_stacking="false"},
        windows={max_open="2",remember_positions="false",close_focused_on_escape="false"},
        smart_sort={auto_rotate="false",show_buttons="false"},
        automatic_distribution={from_ground="false",fast_transfer="false"},
        container_tooltips={enabled="false",delay_ms="357"}},
    shortcuts={controls={key_open="87",key_send="0",shortcut_hints="false"}},
    access={quick_wheel={quick_slots="false"},backpack_retrieval={enabled="false"}},
    field_kit={field_kit={kit_layout="2",storage_width="387",slot_cells="2",window_x="88",text_size="3",
        label_names="false",overlay_threshold="41",label_palette="2"}}
}
local values={}
for k,v in pairs({controls_override=true,layout_override=true,labels_override=false,overlays_override=true,
    key_open=-1,key_send=199,shortcut_button=false,window_x=710,window_y=540,storage_width=368,slot_cells=12,
    label_names=true,overlay_threshold=30,medicine=false,loadout=false,lines=true,logging=false,strict_loose=false}) do
    values["inventory_tetris/"..k]=v
end
values["inventory_tetris/kit/storage_width"]=357
values["inventory_tetris/kit/kit_layout"]=1
local env,tree=setup(values,custom)
local opts=inspect(tree,true)
assert(not opts.nested_carried.def and not opts.nested_nearby.def and not opts.prefer_partial_materials.def)
assert(opts.storage_width.def==387 and opts.text_size.def==3 and opts.label_palette.def==2)
assert(opts.slot_cells.def==2 and opts.window_x.def==88 and opts.overlay_threshold.def==41)
assert(opts.key_open.def==87 and opts.key_send.def==-1 and opts.shortcut_hints.def==false)
assert(opts.max_open.def==2 and opts.delay_ms.def==357 and opts.close_focused_on_escape.def==false)
for _,id in ipairs({"quick_slots","backpack_retrieval","from_ground","fast_transfer","remember_positions",
    "show_buttons","auto_rotate","auto_sort_loot","container_previews","label_names","lines"}) do assert(opts[id].def==false,id) end
assert(opts.strict_loose.def and opts.logging.def)
assert(values["inventory_tetris/keys/key_open"]==-1 and values["inventory_tetris/menus/shortcut_button"]==false)
assert(values["inventory_tetris/kit/storage_width"]==357 and values["inventory_tetris/kit/slot_cells"]==nil)
assert(values["inventory_tetris/items/label_names"]==nil and values["inventory_tetris/items/overlay_threshold"]==30)
assert(values["inventory_tetris/access/medicine"]==false and values["inventory_tetris/kit/lines"]==true)
assert(values["inventory_tetris/kit/window_x"]==710 and values["inventory_tetris/kit/window_y"]==540)
local disabled={["inventory_tetris/controls_override"]=false,["inventory_tetris/key_open"]=88,
    ["inventory_tetris/layout_override"]=false,["inventory_tetris/window_y"]=40}
local _,fresh=setup(disabled)
inspect(fresh,false)
assert(not disabled["inventory_tetris/keys/key_open"] and not disabled["inventory_tetris/kit/window_y"])
if arg[1]=="--labels" then
    for key in pairs(labels) do print(key) end
    return
end

local P=env.inventory_tetris_profiles
P.init()
env.ui_mcm=nil
local bare=env.inventory_tetris_mcm.settings()
assert(not bare.lines and bare.logging and bare.strict_loose and not bare.quick_slots)
assert(bare.auto_sort_loot==false and not bare.from_ground and not bare.fast_transfer and bare.stash_stacking==false)
local mock={get=function(path) return values[path] end}
env.ui_mcm=mock
values["inventory_tetris/loot/stash_stacking"]=true
assert(env.inventory_tetris_mcm.settings().stash_stacking and not opts.stash_stacking.def)
values["inventory_tetris/loot/auto_sort_loot"]=true
assert(env.inventory_tetris_mcm.settings().auto_sort_loot)
env.ui_mcm=nil
values["inventory_tetris/windows/max_open"]=1
values["inventory_tetris/windows/container_previews"]=true
values["inventory_tetris/windows/delay_ms"]=0
values["inventory_tetris/windows/remember_positions"]=true
values["inventory_tetris/windows/close_focused_on_escape"]=true
values["inventory_tetris/loot/show_buttons"]=true
values["inventory_tetris/loot/auto_rotate"]=true
local cp="inventory_tetris/crafting/"
local base=P.crafting_config()
assert(not base.nested_carried and not base.nested_nearby and base.nested_toolkits and base.prefer_stored)
for _,id in ipairs(crafting) do
    values[cp..id]=not base[id]
    local cfg=P.crafting_config(mock)
    for _,key in ipairs(crafting) do assert((cfg[key]~=base[key])==(id==key),key) end
    values[cp..id]=nil
end
values[cp.."nested_toolkits"]="false"
assert(P.crafting_config(mock).nested_toolkits)
values[cp.."nested_toolkits"]=false
P.begin_display(mock)
assert(P.windows_config().max_open==1 and P.windows_config().remember_positions and P.windows_config().close_focused_on_escape)
assert(P.tooltip_config().enabled and P.tooltip_config().delay_ms==0)
assert(P.sort_config().auto_rotate and P.sort_config().show_buttons and P.sort_config().priority)
assert(P.field().window_x==710 and P.field().storage_width==357 and P.field().overlay_threshold==30)
assert(opts.kit_layout.def==2 and P.field().kit_layout==1)
values["inventory_tetris/windows/max_open"]=4
assert(P.windows_config().max_open==1)
P.end_display()
assert(P.windows_config().max_open==2 and not P.tooltip_config().enabled and not P.sort_config().auto_rotate)
P.begin_display(mock)
assert(P.windows_config().max_open==4)
values["inventory_tetris/windows/max_open"]=0
values["inventory_tetris/windows/delay_ms"]=2501
P.begin_display(mock)
assert(P.windows_config().max_open==2 and P.tooltip_config().delay_ms==357)
P.end_display()
print("PASS nine MCM pages, 79 settings, legacy coordinates, five commands, LTX defaults and per-opening preferences")
if not arg[1] then return end

-- Run the installed indexer, value cache, Defaults, Reset, Discard and
-- Apply. Replace rendering and game callbacks only.
local f=assert(io.open(arg[1].."/mods/109- MCM Mod Configuration Menu - RavenAscendant/gamedata/scripts/ui_mcm.script","rb"))
local src=f:read("*a"):gsub("\r","")
f:close()
local function copy(t)
    if type(t)~="table" then return t end
    local dst={}
    for k,v in pairs(t) do dst[k]=copy(v) end
    return dst
end
local function noop() end
local m=setmetatable({UI_MCM={},options={{id="mcm",gr={{id="about",sh=true,gr={}},{id="kb",gr={{id="base",sh=true,gr={}},{id="all",sh=true,gr={}},{id="conflicts",sh=true,gr={}}}}}},tree},
    axr_main=env.axr_main,allowed_type={check=true,track=true,list=true,key_bind=true},
    opt_index={},opt_val={},opt_temp={},opt_backup={},key_by_path={},tr_index={},opt_section="mcm",_opt_="/",
    clamp=function(x,a,b) return math.max(a,math.min(x,b)) end,
    str_explode=function(s) local t={} for v in s:gmatch("[^/]+") do t[#t+1]=v end return t end,
    level={present=function() return false end},dup_table=copy,print_dbg=noop,s_gsub=string.gsub,s_find=string.find,
    SendScriptCallback=noop,is_not_empty=function(t) return next(t)~=nil end,
    empty_table=function(t) for k in pairs(t) do t[k]=nil end end},{__index=_G})
m.update_conflict=function(path,key) m.key_by_path[path]=key end
env.axr_main.config.save=noop
for _,name in ipairs({"cc","exec","get","set","init_opt_coder","get_opt_table","check_opt_table","str_opt_explode",
    "UI_MCM:GetDefaultValue","UI_MCM:GetOption","UI_MCM:GetCurrentValue","UI_MCM:GetValue","UI_MCM:CacheValue",
    "UI_MCM:OnButton_Default","UI_MCM:OnButton_Reset","UI_MCM:On_Discard","UI_MCM:On_Accept",
    "UI_MCM:GetContent","UI_MCM:Callback_List"}) do
    local pattern="function "..name.."%b()"
    local code=assert(src:match(pattern..(name=="cc" and ".- end\n" or ".-\nend\n")),name)
    setfenv(assert(loadstring(code,name)),m)()
end
local kb={all={},conflict={}}
m.init_opt_coder(kb)
assert(#kb.all==11 and m.key_by_path["inventory_tetris/keys/key_open"]==-1)
local gui=setmetatable({_Cap={},UpdatePending=noop,On_Cancel=noop},{__index=m.UI_MCM})
function gui:Reset_opt(page,path,flags)
    for _,v in ipairs(page.gr) do
        if v.val then
            local value=self:GetValue(path,v.id,v,flags)
            if flags and flags.def then assert(value==v.def,v.id) end
        end
    end
end
local function select_page(i)
    gui.last_curr_tree=tree.gr[i]
    gui.last_path="inventory_tetris/"..gui.last_curr_tree.id
    gui:Reset_opt(gui.last_curr_tree,gui.last_path)
end
select_page(1)
gui:OnButton_Default()
assert(m.opt_temp["inventory_tetris/kit/lines"]==false and m.opt_temp["inventory_tetris/kit/window_x"]==88)
select_page(2)
gui:OnButton_Default()
gui:OnButton_Reset()
assert(not m.opt_temp["inventory_tetris/items/overlay_threshold"] and m.opt_temp["inventory_tetris/kit/window_x"]==88)
gui:On_Discard()
assert(values["inventory_tetris/kit/window_x"]==710 and not next(m.opt_temp))
select_page(6)
assert(not P.crafting_config(m).nested_toolkits)
gui:OnButton_Default()
gui:On_Accept()
assert(P.crafting_config(m).nested_toolkits and not P.crafting_config(m).nested_nearby)
assert(values["inventory_tetris/kit/window_x"]==710)
for i=1,#pages do select_page(i);gui:OnButton_Default() end
gui:On_Accept()
for _,p in ipairs(tree.gr) do
    for _,v in ipairs(p.gr) do
        if v.val then
            local path="inventory_tetris/"..p.id.."/"..v.id
            assert(m.check_opt_table(path) and m.get(path)==v.def,path)
        end
    end
end
assert(m.key_by_path["inventory_tetris/keys/key_open"]==87 and values["inventory_tetris/key_open"]==-1)
env.ui_mcm=m
local cfg=env.inventory_tetris_mcm.settings()
assert(cfg.strict_loose and cfg.logging and cfg.medicine and not cfg.lines and cfg.stash_stacking==false and cfg.auto_sort_loot==false)
local keys=env.inventory_tetris_controls.snapshot(m)
assert(keys.key_open==87 and keys.key_send==0 and not keys.shortcut_hints)
P.begin_display(m)
assert(P.field().storage_width==387 and P.field().window_x==88 and P.field().overlay_threshold==41)
assert(P.field().kit_layout==2)
assert(P.windows_config().max_open==2 and P.tooltip_config().delay_ms==357 and not P.sort_config().show_buttons)
env.inventory_tetris_mcm.on_mcm_load()
assert(values["inventory_tetris/kit/window_x"]==88 and values["inventory_tetris/keys/key_open"]==87)
-- The native list uses a 1-based choice index even for a false value.
select_page(1)
for _,layout in ipairs({1,2}) do
    gui:Callback_List({CurrentID=function() return layout end},gui.last_path,"kit_layout",opts.kit_layout)
    gui:On_Accept()
    assert(m.get("inventory_tetris/kit/kit_layout")==layout)
end
select_page(3)
local esc=opts.close_focused_on_escape
gui:Callback_List({CurrentID=function() return 1 end},gui.last_path,esc.id,esc)
gui:On_Accept()
assert(m.get("inventory_tetris/windows/close_focused_on_escape")==true)
gui:Callback_List({CurrentID=function() return 2 end},gui.last_path,esc.id,esc)
gui:On_Accept()
assert(m.get("inventory_tetris/windows/close_focused_on_escape")==false)
-- A rebind through MCM's global list must affect the same session snapshot.
for _,v in ipairs(kb.all) do
    if v.kb_path=="inventory_tetris/keys/key_open" then
        assert(v.hint=="inventory_tetris_key_open")
        v.functor[1](v.functor[2],199)
    end
end
assert(env.inventory_tetris_controls.snapshot(m).key_open==199 and m.key_by_path["inventory_tetris/keys/key_open"]==199)
print("PASS GAMMA MCM indexing, bindings, per-page Defaults, Reset, Discard, Apply and rediscovery")
