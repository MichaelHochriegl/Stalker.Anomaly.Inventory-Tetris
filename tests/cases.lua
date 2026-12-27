-- Load the shipped definitions through the same reader as the add-on.
local ini=dofile("tests/ini.lua")
local info={
    medicine={kind="i_medical"}, injector={efth_item=true}, meal={kind="i_food"},
    drink={kind="i_drink",efth_item=true}, raw={kind="i_mutant_raw"}, steak={kind="i_mutant_cooked"},
    powder={kind="w_ammo",is_component=true}, mag={kind="w_ammo",class="AMMO",is_mag=true},
    ammo={class="AMMO_S"}, special={class="AMMO"}, rifle={class="WP_AK74"},
    coat={kind="o_light"}, helmet={kind="o_helmet"},it_rig_smersh={},paper={kind="i_letter"},
    soulslike_rescuers_radio_frequency_note={kind="i_letter"},vasgen_lekha_letter={kind="i_letter"},
    sight={class="WP_SCOPE"}, silencer={class="WP_SILEN"}, launcher={class="WP_GLAUN"},
    part={kind="i_part",dont_stack=true,use_condition=true}, battery={dont_stack=true}, drug={uses=3}, custom={use_condition=true}
}
local env=setmetatable({
    SYS_GetParam=function(_,sec,key,default) return (info[sec] or {})[key] or default end,
    IsItem=function(t,sec) if t=="multiuse" then return info[sec].uses end end,
    utils_item={has_upgrades=function(obj) return obj.upgraded end},
},{__index=_G})
env._G=env
local function module(name)
    local path="inventory_tetris_"..name
    local scope=setmetatable({},{__index=env})
    env[path]=scope
    setfenv(assert(loadfile("gamedata/scripts/"..path..".script")),scope)()
    return scope
end
module("inventory")
module("access")
module("persistence")
module("storage")
local L,C=module("layout"),module("cases")
local function profiles(extra,field,interaction,access)
    env.ini_file=function(k) return ini(k,k:match("containers") and extra or k:match("field_kit") and field
        or k:match("interaction") and interaction or k:match("access") and access or nil) end
    local p=module("profiles")
    p.init()
    return p
end
do
    local function retrieval(values)
        local p=profiles(nil,nil,nil,{quick_wheel={drink="ready_only"},wheel_sections={meal="native"},
            backpack_retrieval=values})
        local a=p.access_config()
        assert(a.drink=="ready_only" and a.sections.meal=="native")
        return a.retrieval
    end
    local cfg=retrieval({timing="fixed",enabled="false",cancel_on_sprint="false",cancel_on_fire="false",unavailable="block",
        base_ms="0",extra_cell_ms="1",other_stack_ms="2",max_search_ms="10000",animation_timeout_ms="60000",
        full_pack_ms="0",depth_ms="9999"})
    assert(cfg.animation_timeout_ms==60000 and not cfg.cancel_on_fire)
    assert(cfg.timing=="fixed" and not cfg.enabled and not cfg.cancel_on_sprint and cfg.unavailable=="block")
    assert(cfg.base_ms==0 and cfg.extra_cell_ms==1 and cfg.other_stack_ms==2 and cfg.max_search_ms==10000)
    assert(cfg.full_pack_ms==0 and cfg.depth_ms==9999)
    local off=profiles(nil,nil,nil,{quick_wheel={quick_slots="false",indicators="false"}}).access_config()
    assert(not off.quick_slots and not off.indicators and off.retrieval.depth_ms==800)
    assert(profiles().preserve_servings())
    assert(profiles().exact_manual_use() and off.retrieval.cancel_on_fire)
    assert(not profiles(nil,nil,{stacking={exact_manual_use="false"}}).exact_manual_use())
    assert(not profiles(nil,nil,{stacking={preserve_servings="false"}}).preserve_servings())
    for k,v in pairs({enabled="yes",timing="soon",extra_cell_ms="-1",base_ms="1.5",other_stack_ms="NaN",
        depth_ms="10001",full_pack_ms="-10",max_search_ms="10001",animation_timeout_ms="999",
        cancel_on_sprint="0",cancel_on_fire="1",unavailable="skip",typo="true"}) do
        local result=retrieval({[k]=v,base_ms=k=="base_ms" and v or "77"})
        assert(result.enabled and result.base_ms==1500 and result.timing=="dynamic" and result.unavailable=="immediate",k)
    end
    print("PASS retrieval LTX overrides and isolated fallback preserving ready-only and native access")
end
do
    local p=profiles(nil,nil,{stack_exceptions={matches="false",meal="true",mag="true",part="true"}})
    assert(p.individual("matches") and not p.individual("meal"))
    assert(p.individual("mag") and p.individual("part"))
    assert(p.split_ammo("ammo") and not p.split_ammo("mag"))
    local strict={}
    p.save_stacking(strict)
    p=profiles(nil,nil,{stacking={restrict_stacks="false"}})
    assert(not p.individual("part"))
    p.load_stacking(strict)
    assert(p.individual("part") and p.individual("matches") and not p.individual("meal"))
    p=profiles(nil,nil,{stacking={split_ammo_on_shift_drag="false"}})
    p.load_stacking(strict)
    assert(not p.split_ammo("ammo"))
    assert(not pcall(profiles,nil,nil,{stacking={split_ammo_on_shift_drag="maybe"}}))
    assert(not pcall(profiles,nil,nil,{stacking={restrict_stacks="maybe"}}))
    assert(not pcall(profiles,nil,nil,{stacking={stash_stacking="maybe"}}))
    assert(not pcall(profiles,nil,nil,{stacking={preserve_servings="maybe"}}))
    assert(not pcall(profiles,nil,nil,{stack_exceptions={matches="unsafe"}}))
    print("PASS stacking LTX overrides, invalid inputs, protected types and per-character rules")
end
do
    local patches={"army_patch","bandit_patch","csky_patch","dolg_patch","ecolog_patch","freedom_patch",
        "greh_patch","isg_patch","killer_patch","monolith_patch","renegade_patch","stalker_patch"}
    local p=profiles()
    local function check_patches()
        for _,sec in ipairs(patches) do
            assert(p.exception(sec) and not p.split_ammo(sec),sec)
        end
        assert(p.individual("wd_504th_patch") and p.individual("custom_patch"))
    end
    check_patches()
    local old={inventory_tetris_stacking={meal=true}}
    p.load_stacking(old)
    check_patches()
    assert(p.exception("meal") and p.individual("matches") and not old.inventory_tetris_stacking.army_patch)
    for _,flag in ipairs({"dont_stack","quest_item"}) do
        info.army_patch={[flag]=true}
        assert(p.individual("army_patch"))
    end
    info.army_patch=nil
    p=profiles(nil,nil,{stack_exceptions={army_patch="false",meal="true"}})
    p.load_stacking({inventory_tetris_stacking={matches=true,bandit_patch=true}})
    assert(p.individual("army_patch") and p.exception("bandit_patch") and p.individual("meal"))
    local saved={}
    p.save_stacking(saved)
    p=profiles()
    p.load_stacking(saved)
    assert(p.individual("army_patch") and p.exception("bandit_patch") and p.exception("matches"))
    p.load_stacking({inventory_tetris_stacking=false})
    assert(not p.exception("army_patch") and not p.individual("meal"))
    print("PASS twelve faction patches, saved exceptions, opt-outs, protected items and legacy stacking")
end
do
    local p=profiles({hip_equipment={enabled="false",compact="false",show_weight="false",allow_loaded_swaps="false"},
        hip_slot={it_hip_light="false"},rules={belt_cargo="*"}})
    local cfg=p.hip_config()
    assert(not cfg.enabled and not cfg.compact and not cfg.show_weight and not cfg.allow_loaded_swaps)
    assert(not p.hip("it_hip_light").wearable and p.hip("it_hip_trail").wearable)
    assert(p.hip("it_hip_trail").accepts("ammo") and not p.hip("it_hip_trail").accepts("mag"))
    assert(not pcall(profiles,{hip_slot={it_case_hip="maybe"}}))
    assert(not pcall(profiles,{hip_equipment={compact="sometimes"}}))
    assert(not pcall(profiles,{hip_slot={unknown="true"}}))
    print("PASS hip LTX, mandatory magazine exclusion, invalid settings and disabled models")
end
for _,k in ipairs({"prefer_vacated_cells","allow_rotation","drop_if_full"}) do
    assert(profiles().return_config()[k])
    assert(profiles(nil,nil,{magazine_return={[k]="false"}}).return_config()[k]==false)
    assert(not pcall(profiles,nil,nil,{magazine_return={[k]="sometimes"}}))
end
do
    local old={drop_at_feet="true",drop_speed_cm_s="50",drop_offset_cm="60"}
    local cfg=profiles(nil,nil,{magazine_return=old}).return_config()
    for key in pairs(old) do assert(cfg[key]==nil) end
    assert(cfg.drop_if_full and not pcall(profiles,nil,nil,{magazine_return={typo="true"}}))
end
print("PASS magazine return switches, ignored legacy drop settings and unknown key rejection")
for _,rule in ipairs({
    {"storage_safety","safety_config","pouch_retry_ms",35,1000},
    {"native_hover","hover_config","compatibility_icon_size",24,60},
    {"container_tooltips","tooltip_config","preview_gap",0,32}
}) do
    local group,get,key,min,max=unpack(rule)
    for _,value in ipairs({min,max}) do
        assert(profiles(nil,nil,{[group]={[key]=tostring(value)}})[get]()[key]==value)
    end
    for _,value in ipairs({min-1,max+1,math.pi}) do
        assert(not pcall(profiles,nil,nil,{[group]={[key]=tostring(value)}}))
    end
end
assert(not profiles(nil,nil,{storage_safety={audit_pouches="false"}}).safety_config().audit_pouches)
assert(not profiles(nil,nil,{native_hover={compatibility_icons="false"}}).hover_config().compatibility_icons)
assert(not profiles(nil,nil,{native_hover={details_icons="false"}}).hover_config().details_icons)
assert(not profiles(nil,nil,{loot_transfers={rig_slot_transfers="false"}}).loot_config().rig_slot_transfers)
print("PASS beta pouch safety, native icon and tooltip layout LTX bounds")
for _,option in ipairs({"enabled","show_contents","show_icons","equipped","external","nested"}) do
    assert(not profiles(nil,nil,{container_tooltips={[option]="false"}}).tooltip_config()[option])
    assert(not pcall(profiles,nil,nil,{container_tooltips={[option]="maybe"}}))
end
for _,bad in ipairs({{delay_ms="-1"},{max_rows="0"},{max_rows="13"},{refresh_ms="0"},{max_rows="2.5"}}) do
    assert(not pcall(profiles,nil,nil,{container_tooltips=bad}))
end
local tip=profiles(nil,nil,{container_tooltips={delay_ms="0",max_rows="12",refresh_ms="200"}}).tooltip_config()
assert(tip.delay_ms==0 and tip.max_rows==12 and tip.refresh_ms==200)
for _,option in ipairs({"enabled","shift_one","auto_rotate","show_rejection_reason","highlight_targets","from_container","nested_targets"}) do
    assert(not profiles(nil,nil,{deposits={[option]="false"}}).deposits_config()[option])
    assert(not pcall(profiles,nil,nil,{deposits={[option]="maybe"}}))
end
assert(not profiles(nil,nil,{deposits={targets="rig,case"}}).deposits_config().targets.pack)
for _,section in ipairs({"windows","window_transfers"}) do
    local get=section=="windows" and "windows_config" or "transfers_config"
    local keys=section=="windows" and {"open_nested_separately","focus_on_click","remember_positions","close_focused_on_escape"}
        or {"enabled","allow_nested","allow_siblings","highlight_destinations"}
    for _,k in ipairs(keys) do
        assert(profiles()[get]()[k])
        assert(not profiles(nil,nil,{[section]={[k]="false"}})[get]()[k])
        assert(not pcall(profiles,nil,nil,{[section]={[k]="typo"}}))
    end
    assert(not pcall(profiles,nil,nil,{[section]={unknown="true"}}))
end
for _,entry in ipairs({{max_open="0"},{max_open="5"},{max_open="2.5"},{cascade_offset="-1"},{cascade_offset="161"}}) do
    assert(not pcall(profiles,nil,nil,{windows=entry}))
end
local options=profiles(nil,nil,{windows={max_open="1",cascade_offset="0"}}).windows_config()
assert(options.max_open==1 and options.cascade_offset==0)
for _,k in ipairs({"enabled","from_stashes","from_corpses","from_quick_release","open_containers",
    "closed_containers","nested_containers","allow_rotation","auto_rotate","highlight_destinations","show_rejection_reason"}) do
    assert(profiles().loot_config()[k])
    assert(not profiles(nil,nil,{loot_transfers={[k]="false"}}).loot_config()[k])
    assert(not pcall(profiles,nil,nil,{loot_transfers={[k]="typo"}}))
end
for _,entry in ipairs({{default_quantity="two"},{ctrl_quantity="all"},{targets="stash"},{unknown="true"},
    {grid_wait_ms="-1"},{grid_wait_ms="1001"},{grid_wait_ms="50.5"},
    {pickup_timeout_ms="999"},{pickup_timeout_ms="30001"},{pickup_timeout_ms="5000.5"}}) do
    assert(not pcall(profiles,nil,nil,{loot_transfers=entry}))
end
for _,ms in ipairs({0,1000}) do
    assert(profiles(nil,nil,{loot_transfers={grid_wait_ms=tostring(ms)}}).loot_config().grid_wait_ms==ms)
end
local loot=profiles(nil,nil,{loot_transfers={default_quantity="stack",ctrl_quantity="one",targets="case",
    pickup_timeout_ms="1000"}}).loot_config()
assert(loot.default_quantity=="stack" and loot.ctrl_quantity=="one" and loot.targets.case and not loot.targets.pack
    and not loot.targets.rig and loot.pickup_timeout_ms==1000)
print("PASS direct loot LTX switches, categories, quantity and deadline bounds")
for _,k in ipairs({"enabled","allow_stashes","allow_corpses","allow_quick_release","allow_nested","allow_withdrawal",
    "allow_rearrangement","allow_stash_deposits","allow_corpse_deposits","allow_quick_release_deposits",
    "allow_direct_transfers","show_owner","respect_loot_search"}) do
    local default=k~="allow_corpse_deposits" and k~="allow_quick_release_deposits"
    assert(profiles().external_config()[k]==default)
    assert(profiles(nil,nil,{external_containers={[k]=tostring(not default)}}).external_config()[k]~=default)
    assert(not pcall(profiles,nil,nil,{external_containers={[k]="typo"}}))
end
assert(not pcall(profiles,nil,nil,{external_containers={unknown="true"}}))
print("PASS external storage permissions, independent source defaults and invalid LTX")
for _,k in ipairs({"enabled","allow_stashes","allow_corpses","allow_quick_release","loose_to_container",
    "container_to_loose","open_containers","closed_containers","nested_containers","allow_rotation",
    "auto_rotate","show_return_target","highlight_destinations","show_rejection_reason"}) do
    assert(profiles().same_source_config()[k])
    assert(not profiles(nil,nil,{same_source_transfers={[k]="false"}}).same_source_config()[k])
    assert(not pcall(profiles,nil,nil,{same_source_transfers={[k]="typo"}}))
end
for _,k in ipairs({"ctrl_quantity","default_quantity"}) do
    assert(not pcall(profiles,nil,nil,{same_source_transfers={[k]="all"}}))
    local value=k=="ctrl_quantity" and "one" or "stack"
    assert(profiles(nil,nil,{same_source_transfers={[k]=value}}).same_source_config()[k]==value)
end
assert(not pcall(profiles,nil,nil,{same_source_transfers={unknown="true"}}))
print("PASS same-source LTX switches, independent stack quantities and malformed values")
do
    -- Simulate a complete alpha.1 interaction override.
    env.ini_file=function(k)
        local f=ini(k)
        if k:match("interaction") then f.section_exist=function(_,key) return key=="deposits" end end
        return f
    end
    local old=module("profiles")
    old.init()
    assert(old.loot_config().enabled and old.loot_config().pickup_timeout_ms==6000)
    assert(old.loot_config().rig_slot_transfers and old.hover_config().details_icons)
    assert(old.external_config().enabled and not old.external_config().allow_corpse_deposits)
    assert(old.same_source_config().enabled and old.same_source_config().ctrl_quantity=="stack")
    assert(old.windows_config().max_open==4 and old.transfers_config().enabled and old.deposits_config().enabled)
end
print("PASS window limits, cascade bounds, transfer settings and malformed LTX")
for _,value in ipairs({"stash","case,,rig","case,invalid",""}) do
    assert(not pcall(profiles,nil,nil,{deposits={targets=value}}))
end
for _,bad in ipairs({"food,-1,2,auto","food,1,0,auto","food,2,2.1,auto","missing,3,1,auto",
    "food,5,10,typo","food,0,65536,auto","*,1,1,auto"}) do
    assert(not pcall(profiles,{policies={bad=bad}}),bad)
end
for _,bad in ipairs({"type:other","-kind:w_ammo","kind:","section:"}) do
    assert(not pcall(profiles,{rules={bad=bad}}))
end
assert(not pcall(profiles,{containers={bad="1x1,typo"}}))
do
    local p=profiles(nil,{field_kit={kit_layout="3",cell_target="0",target_pixels="65",storage_width="401",grid_scale="75",match_trade_size="false",
        grid_align="-1",window_scale="161",text_size="1.5",icon_scale="wrong"}})
    local f=p.field()
    assert(f.storage_width==401 and f.grid_scale==75 and not f.match_trade_size)
    assert(f.grid_align==50 and f.window_scale==100 and f.text_size==2 and f.icon_scale==100)
    assert(f.cell_target==1 and f.target_pixels==40)
    local prefs={kit_layout=1.5,cell_target=2,target_pixels=23,storage_width=360,slot_cells=6,grid_scale=0,
        icon_scale=72,match_loot_size=false,match_trade_size=true}
    local m={get=function(path) return prefs[path:match("/([^/]+)$")] end}
    p.begin_display(m)
    local current=p.field()
    assert(f.kit_layout==1 and current.kit_layout==1)
    assert(current.cell_target==2 and current.target_pixels==40)
    assert(current.storage_width==360 and current.icon_scale==72 and current.slot_cells==3)
    assert(current.grid_scale==75 and current.match_trade_size and not current.match_loot_size)
    prefs.icon_scale=90
    assert(current.icon_scale==72)
    p.end_display()
    assert(p.field()==f and f.icon_scale==100)
    p.begin_display({get=function() error("MCM unavailable") end})
    assert(p.field()==f)
    prefs.label_width,prefs.label_palette,prefs.labels_enabled=5,2,false
    p.begin_display(m)
    assert(p.field().label_width==5 and not p.field().labels_enabled and p.field().storage_width==360)
    prefs.storage_width=nil
    p.begin_display(m)
    assert(p.field().label_width==5 and p.field().label_palette==2 and not p.field().labels_enabled)
    assert(p.field().storage_width==401)
    local x=profiles(nil,{field_kit={labels_enabled="false",label_palette="42",label_width="-1",
        label_names="false",label_shortcut="broken",label_loot="false"}})
    assert(not x.field().labels_enabled and x.field().label_palette==1 and x.field().label_width==3)
    assert(not x.field().label_names and x.field().label_shortcut and not x.field().label_loot)
    print("PASS layout and independent label settings, per-setting LTX and MCM fallback, disabled MCM and gesture snapshot")
end
for _,bad in ipairs({{wrist={bracer="0"}},{wrist={side="5"}},{wrist={side_label=""}},
    {wrist={enabled="typo"}},{field_kit={equipment="no"}},
    {field_kit={compact_wrist="maybe"}},{field_kit={lining="1,2"}},{field_kit={plate="3,256,1"}},
    {field_kit={contrast="256"}},{field_kit={empty_opacity="-1"}},{field_kit={cell_size="0"}},{field_kit={rim="190,256,33"}}}) do
    assert(not pcall(profiles,nil,bad))
end
for _,spec in ipairs({"2x3","1x25","A/B"}) do
    assert(not pcall(profiles,{policies={bad="general,0,1,auto"},behavior_bad={view="files"},containers={bad=spec..",bad"}}))
end
for _,bad in ipairs({{stack_by="kind"},{display="weight"},{stack_by="section"},
    {allow_rigs="true"},{allow_rigs="no"},{view="cards"},{view="files",display="condition"},
    {stack_by="section",display="condition",withdraw="stack"},
    {display="condition",withdraw_shift="fullest"},{withdraw="unknown"},{withdraw_fast="one"}}) do
    assert(not pcall(profiles,{policies={bad="general,0,10,auto"},behavior_bad=bad}))
end
do
    local safety=profiles().safety_config()
    assert(safety.transfer_timeout_ms==6000 and safety.recovery_timeout_ms==6000 and safety.release_poll_ms==300)
    assert(safety.protect_loaded_overflow and safety.audit_on_load and safety.verify_nested_magazines)
    assert(safety.storage_refresh_ms==1000)
    local function override(k,v)
        return profiles(nil,nil,{storage_safety={[k]=tostring(v)}}).safety_config()[k]
    end
    for k,bounds in pairs({transfer_timeout_ms={1000,30000},recovery_timeout_ms={1000,60000},
        release_poll_ms={100,2000},storage_refresh_ms={250,5000}}) do
        assert(override(k,bounds[1])==bounds[1] and override(k,bounds[2])==bounds[2])
        assert(not pcall(override,k,bounds[1]-1) and not pcall(override,k,bounds[2]+1))
    end
    for _,k in ipairs({"protect_loaded_overflow","audit_on_load","verify_nested_magazines"}) do
        assert(override(k,false)==false and not pcall(override,k,"maybe"))
    end
    assert(not pcall(override,"invented",1))
    print("PASS storage safety configuration, timeout limits and protected overflow defaults")
    local cfg=profiles().recovery_config()
    local function option(k,v)
        return profiles(nil,nil,{recovery={[k]=tostring(v)}}).recovery_config()[k]
    end
    for _,k in ipairs({"refresh_storage","restore_markers","resume_empty_release","reconnect","log_after_action"}) do
        assert(cfg[k] and option(k,false)==false and not pcall(option,k,"maybe"))
    end
    assert(cfg.confirmation_ms==60000 and option("confirmation_ms",10000)==10000
        and option("confirmation_ms",300000)==300000)
    for _,v in ipairs({9999,300001,10000.25}) do assert(not pcall(option,"confirmation_ms",v)) end
    assert(not pcall(option,"resend_pending",true))
    print("PASS recovery settings, opt-outs, unknown keys and confirmation limits")
end
do
    local q,l=profiles().quick_config(),profiles().locks_config()
    assert(q.rig_modifier==1 and q.container_modifier==4 and l.lock_modifier==6)
    assert(q.player_quantity=="stack" and q.loot_quantity=="one" and l.quick_release=="release")
    for section,get in pairs({quick_transfers="quick_config",item_locks="locks_config"}) do
        for k,v in pairs(profiles()[get]()) do
            if type(v)=="boolean" then
                assert(profiles(nil,nil,{[section]={[k]=tostring(not v)}})[get]()[k]~=v,k)
            end
            assert(not pcall(profiles,nil,nil,{[section]={[k]="bad"}}),k)
        end
    end
    for _,v in ipairs({"alt","alt+ctrl","shift+shift","ctrl+","shift++alt","mouse1"}) do
        assert(not pcall(profiles,nil,nil,{quick_transfers={rig_modifier=v}}),v)
    end
    local custom=profiles(nil,nil,{quick_transfers={rig_modifier="off",container_modifier="CTRL+Shift"},
        item_locks={lock_modifier="alt",quick_release="keep"}})
    assert(custom.quick_config().rig_modifier==0 and custom.quick_config().container_modifier==3)
    assert(custom.locks_config().lock_modifier==4 and custom.locks_config().quick_release=="keep")
    print("PASS quick transfer and lock LTX defaults, overrides and conflicting or invalid chords")
end
do
    local auto=profiles().distribution_config()
    assert(auto.enabled and auto.take_all and auto.double_click and auto.fast_transfer and auto.from_ground and not auto.from_quick_release)
    for k,v in pairs(auto) do
        if type(v)=="boolean" then
            assert(profiles(nil,nil,{automatic_distribution={[k]=tostring(not v)}}).distribution_config()[k]~=v,k)
        end
        assert(not pcall(profiles,nil,nil,{automatic_distribution={[k]="bad"}}))
    end
    for _,v in ipairs({"-1","1.5","10001"}) do
        assert(not pcall(profiles,nil,nil,{automatic_distribution={target_wait_ms=v}}))
    end
    assert(not pcall(profiles,nil,nil,{automatic_distribution={typo="true"}}))
    for _,v in ipairs({"yes,100","true,1001","true,-1","true"}) do
        assert(not pcall(profiles,{distribution={it_case_ammo=v}}))
    end
    assert(not pcall(profiles,{distribution={missing="true,1"}}))
    assert(profiles({distribution={it_case_armor="true,0"}}).case("it_case_armor").priority==0)
    assert(not profiles().case("it_case_armor").priority)
    print("PASS automatic distribution LTX source, gesture, ranking, priority, eligibility and timeout settings")
end
local P=profiles({containers={alternate="3x2,alt",test="AA.B/AA.B,custom",manual="2x1,pick",legacy="3x2,mixed"},
    behavior_alt={stack_by="section",display="condition",withdraw="lowest_condition",withdraw_shift="highest_condition"},
    policies={alt="general,0,10,auto",custom="mixed,2.5,2,auto",pick="general,0,2,manual"},
    rules={mixed="*,-type:magazine,-section:steak"}})
local expected={
    medical={20,4,10,99,"medicine injector"},ammo={12,1,10,99,"ammo special"},
    ammo_large={24,1,18,99,"ammo special"}, food_small={10,3,10,99,"meal drink raw steak"},
    food={24,2,15,99,"meal drink raw steak"},weapon={24,1,0,1,"rifle"},
    weapon_large={32,1,0,1,"rifle"}, pistol={14,4,0,1,"rifle"},
    armor={24,1,0,1,"coat helmet it_rig_smersh"},docs={24,1,0,20,"paper"},
    magazine={18,3,15,10,"mag"}, parts={20,9,15,999,"part"}, hip={6,3,3,99,"*"}
}
for suffix,row in pairs(expected) do
    local policy=assert(P.case("it_case_"..suffix))
    local p=policy.profile
    assert(p.capacity==row[1] and #p.parts==row[2])
    assert(policy.max_weight==row[3] and policy.stack_limit==row[4] and policy.auto==(row[4]>1))
    for sec in pairs(info) do
        assert(row[5]=="*" and policy.accepts(sec)==(sec~="mag") or policy.accepts(sec)==((" "..row[5].." "):find(" "..sec.." ",1,true)~=nil),suffix.." "..sec)
    end
end
assert(P.case("legacy").accepts("ammo") and not P.case("legacy").accepts("mag"))
assert(not P.case("legacy").specialized and not P.case("it_case_hip").specialized and P.case("it_case_ammo").specialized)
assert(not P.case("test").accepts("steak"))
assert(P.case("it_case_armor").allow_rigs and P.case("it_case_docs").files)
assert(not P.case("it_case_hip").allow_rigs)
-- Geometry only. Exercise each exact footprint with the real placement
-- routine. A case limit is checked separately during a physical transfer.
for _,sample in ipairs({
    {"magazine",1,2,9},{"magazine",1,3,6},{"magazine",2,2,3},
    {"pistol",2,1,6},{"pistol",3,1,2},{"pistol",2,2,2},{"pistol",3,2,0},
}) do
    local name,w,h,n=unpack(sample)
    local profile=P.case("it_case_"..name).profile
    local list={}
    for id=1,n+1 do list[id]={w=w,h=h,index=id,ids={id},sec=name=="magazine" and "mag" or "rifle"} end
    local packed=L.plan(list,profile.cols,profile.rows,{},0,false,0,nil,profile)
    assert(packed.count==n and #packed.excess==1 and packed.used==n*w*h,name)
end
print("PASS magazine and pistol case capacities, rotation and compartment boundaries")
print("PASS base case profiles, all filter pairs, deny priority, legacy rules and malformed LTX")

local function obj(sec,weight,cond,count,uses)
    return {id=function()return 1 end,section=function()return sec end,weight=function()return weight end,
        condition=function()return cond or 1 end,ammo_get_count=function()return count or 30 end,
        get_remaining_uses=function()return uses end}
end
local function board(policy,entries,hints)
    local p=policy.profile
    return L.arrange(entries or {},p.cols,p.rows,hints or {},0,false,0,nil,p)
end
local function req(sec,n,x,y,w,h,turned)
    local ids={}
    for i=1,n do ids[i]=i end
    return {sec=sec,ids=ids,x=x,y=y,w=w or 1,h=h or 1,rotated=turned or false}
end
do
    local parts=P.case("it_case_parts")
    local items={obj("part",.2,.44),obj("part",.2,.92),obj("part",.2,.44)}
    assert(P.individual("mag") and P.individual("part") and P.individual("powder"))
    assert(not P.individual("ammo") and not P.individual("special"))
    for _,sec in ipairs({"part","mag","meal","medicine","paper"}) do
        assert(not C.stack_key(parts,obj(sec,.1)))
        assert(not C.stack_key(nil,obj(sec,.1)))
    end
    local slots=assert(C.plan(parts,board(parts),req("part",3,1,1),0,items))
    assert(slots[1].x==1 and slots[2].x==2 and slots[3].x==3)
    local no_space=board(P.case("manual"))
    assert(not C.plan(parts,no_space,req("part",3,1,1),0,items) and no_space.used==0)
    local saved={}
    P.save_stacking(saved)
    assert(saved.inventory_tetris_stacking.matches and saved.inventory_tetris_stacking.box_matches)
    P.load_stacking({inventory_tetris_storage={}})
    assert(not P.individual("part"))
    local legacy={}
    P.save_stacking(legacy)
    P.load_stacking(saved)
    assert(P.individual("part"))
    P.load_stacking(legacy)
    assert(not P.individual("part"))
    print("PASS fresh restricted stacking, exact duplicates, mixed parts, full-grid refusal and legacy rule retention")
end
do
    local items={}
    env.level={object_by_id=function(id) return items[id] end}
    local p,alternate=P.case("it_case_parts"),P.case("alternate")
    local it=req("part",4,1,1,1,1,false)
    for i,c in ipairs({.4,.95,.1,.95}) do items[i]=obj("part",.2,c) end
    assert(C.stack_key(p,items[1])==C.stack_key(p,items[2]))
    assert(not C.stack_key(P.case("it_case_hip"),items[1]))
    assert(C.withdrawal(p,it,false)[1]==2 and C.withdrawal(p,it,true)[1]==3)
    assert(C.withdrawal(alternate,it,true)[1]==2 and C.withdrawal(alternate,it,false)[1]==3)
    assert(C.withdrawal(p,it,false,4)[1]==4 and not C.withdrawal(p,it,false,5))
    assert(#C.withdrawal(P.case("legacy"),it,false)==4 and #C.withdrawal(P.case("legacy"),it,true)==1)
    local magazine=obj("mag",.25)
    magazine.id=function()return 9 end
    local box=P.case("it_case_magazine")
    assert(not C.stack_key(box,magazine))
    env.magazine_binder={get_data=function()return {section="other",loaded={}} end}
    assert(not C.stack_key(box,magazine) and not env.inventory_tetris_access.bound(9,"mag"))
    env.magazine_binder.get_data=function()return {section="mag",loaded={}} end
    assert(C.stack_key(box,magazine)=="mag" and not C.stack_key(P.case("it_case_hip"),magazine))
    env.magazine_binder=nil
    assert(not C.plan(P.case("it_case_hip"),board(P.case("it_case_hip")),req("part",1,2,1,2,1,false),0,items))
    print("PASS selectable withdrawals, alternate LTX priority, tie order, invalid choices and missing or stale magazine records")
end
local policy=P.case("test")
local objects={}
for i=1,16 do objects[i]=obj("meal",.125) end
local function plan(p,b,r,kg) return C.plan(p,b,r,kg or 0,objects) end
local b=board(policy)
local batch=assert(plan(policy,b,req("meal",5,4,2),1.875))
assert(batch[1].x==4 and batch[2].y==2 and batch[3].x==1 and batch[5].x==2 and batch[1]~=batch[2])
assert(not plan(policy,b,req("meal",5,4,2),1.876))
assert(not plan(policy,b,req("meal",1,3,1)))
assert(not plan(policy,b,req("meal",1,2,1,2,1)))
assert(not plan(policy,b,req("meal",13,1,1)))
local rotated=assert(plan(policy,b,req("meal",6,4,1,2,1,true)))
assert(rotated[2].rotated and rotated[3].x==1 and rotated[5].x==2)
assert(not plan(policy,b,req("meal",7,4,1,2,1,true)))
assert(not next(b.cells) and b.used==0)
local r=req("meal",2,1,1)
r.ids[2]=1
assert(not plan(policy,b,r))
local function entry(i)
    return {ids={i+10},index=i,sec="meal",w=1,h=1,stack_key=C.stack_key(policy,objects[i])}
end
local a,z=entry(1),entry(2)
b=board(policy,{a,z})
batch=assert(plan(policy,b,req("meal",3,4,1)))
assert(batch[1].x==1 and batch[2].x==2 and batch[3].x==4)
assert(#a.ids==1 and #z.ids==1 and b.used==2)
assert(C.merge(policy,b,a,2,1,false,1)==z)
assert(not C.merge(policy,b,a,2,1,false,2))
local manual=P.case("manual")
b=board(manual,{a})
batch=assert(plan(manual,b,req("meal",2,2,1)))
assert(batch[1].x==2 and batch[2].x==2)
batch=assert(plan(manual,b,req("meal",3,1,1)))
assert(batch[1].x==1 and batch[2].x==2 and batch[3].x==2)
assert(not plan(manual,b,req("meal",4,1,1)))
a.ids[2]=12
assert(not plan(manual,b,req("meal",1,1,1)))
print("PASS fractional weight boundary, seams, explicit and auto merges, rotated spillover and atomic rejection")

do
    local function auto(n,w,h)
        local r=req("meal",n,nil,nil,w,h)
        r.automatic=true
        return r
    end
    local other={accepts=manual.accepts,max_weight=0,stack_limit=2,auto=true,profile=manual.profile}
    local function stack(index)
        return {index=index,ids={10+index},sec="meal",w=1,h=1,stack_key=C.stack_key(other,objects[1])}
    end
    local full=board(other,{stack(1),stack(2)})
    local top=assert(plan(other,full,auto(2)))
    assert(top[1].x~=top[2].x and not plan(other,full,auto(3)) and not plan(manual,full,auto(1)))
    assert(#full.items[1].ids==1 and #full.items[2].ids==1 and full.used==2)
    local tall=auto(1,1,2)
    assert(plan(manual,board(manual),tall)[1].rotated)
    tall.auto_rotate=false
    assert(not plan(manual,board(manual),tall))
    print("PASS closed target full-grid top-ups, manual refusal, atomic capacity, rotation and LTX switches")
end

local ammo=P.case("it_case_ammo")
objects={obj("ammo",5),obj("ammo",4),obj("ammo",1,nil,12)}
batch=assert(plan(ammo,board(ammo),req("ammo",3,1,1)))
assert(batch[1].x==batch[2].x and batch[1].x==batch[3].x)
assert(C.rounds(req("ammo",3),objects)==72)
assert(not plan(ammo,board(ammo),req("ammo",3,1,1),.01))
local large=P.case("it_case_ammo_large")
assert(plan(large,board(large),req("ammo",3,1,1),8))
assert(not plan(large,board(large),req("ammo",3,1,1),8.001))
for sec,limit in pairs({it_case_food_small=10,it_case_food=15,it_hip_light=1.5,it_case_hip=3,
    it_hip_cartridge=3,it_hip_trail=3.5}) do
    local p=assert(P.case(sec))
    objects={obj("meal",.5)}
    assert(p.max_weight==limit and plan(p,board(p),req("meal",1,1,1),limit-.5),sec)
    assert(not plan(p,board(p),req("meal",1,1,1),limit-.499),sec)
end
local guns=P.case("it_case_weapon")
objects={obj("rifle",30),obj("rifle",20),obj("rifle",40)}
batch=assert(plan(guns,board(guns),req("rifle",2,1,1,6,2)))
assert(batch[1].y==1 and batch[2].y==3)
assert(not plan(guns,board(guns),req("rifle",3,1,1,6,2)))
assert(not C.stack_key(policy,obj("battery",1)))
assert(not C.stack_key(policy,obj("drug",1,nil,nil,2)))
assert(C.stack_key(policy,obj("drug",1,nil,nil,3)))
assert(C.stack_key(policy,obj("meal",1,.5))~=C.stack_key(policy,obj("meal",1,.6)))
local upgraded=obj("custom",1)
upgraded.upgraded=true
assert(not C.stack_key(policy,upgraded))
print("PASS ammo, food and hip payload boundaries, individual weapons, partial uses and condition guards")

do
    local packs={obj("ammo",.2,1,15),obj("ammo",.2,1,15),obj("ammo",.2,1,15),obj("ammo",.1,1,3)}
    local full=req("ammo",4,1,1,2,1)
    assert(C.rounds(full,packs)==48 and not C.rounds(req("mag",1),{obj("mag",.1)}))
    assert(not C.rounds(req("powder",1),{obj("powder",.1)}))
    assert(C.stack_key(ammo,packs[1])==C.stack_key(ammo,obj("ammo",.2,.9,15)))
    assert(C.stack_key(ammo,packs[1])~=C.stack_key(ammo,obj("special",.2,1,15)))
    assert(C.stack_key(nil,packs[1])==C.stack_key(nil,packs[4]))
    local batch=assert(C.plan(ammo,board(ammo),full,0,packs))
    for i=1,4 do assert(batch[i].x==1 and batch[i].y==1) end
    local key=C.stack_key(ammo,packs[1])
    local function stack(x,y,ids,turned)
        return {x=x,y=y,ids=ids,sec="ammo",w=2,h=1,rotated=turned,stack_key=key,
            rounds=C.rounds({ids=ids,sec="ammo"},packs)}
    end
    local old={items={stack(1,2,{1,2,3},false),stack(4,1,{4},true)},policy=ammo}
    local saved={{x=1,y=2},{x=1,y=2},{x=1,y=2},{x=4,y=1}}
    old.policy={auto=false,stack_limit=99,accepts=ammo.accepts}
    assert(not C.combine_ammo(old,saved) and saved[1].x==1)
    old.policy={auto=true,stack_limit=3,accepts=ammo.accepts}
    assert(C.combine_ammo(old,saved) and saved[1].x==4 and saved[1].rotated)
    assert(saved[2].x==4 and saved[3].x==1 and saved[4].x==4)
    assert(C.rounds(full,packs)==48 and packs[4]:ammo_get_count()==3)
    print("PASS 15+15+15+3 as x48, manual opt-out, first rotated position and physical pack limit")
end

do
    local function modular(extra,flags)
        env.ini_file=function(k)
            return ini(k,k:match("pouches") and extra or k:match("interaction") and {rig_expansions=flags} or nil)
        end
        local p=module("profiles")
        p.init()
        return p
    end
    for _,field in ipairs({"enabled","allow_loaded_attachment","allow_loaded_removal","allow_unequipped_open",
        "allow_quick_transfer","allow_auto_distribution","allow_smart_sort","protect_loaded_overflow","show_empty_mounts","highlight_mounts"}) do
        assert(not modular(nil,{[field]="false"}).expansion_config()[field])
        assert(not pcall(modular,nil,{[field]="sometimes"}))
    end
    env.ini_file=function(k)
        return ini(k,k:match("rigs") and {rigs={it_rig_smersh="3,5,3,ABBCCDDE/ABBCCDDE/.F.G.H.."}}
            or k:match("pouches") and {pouches={it_pouch_advanced="AB/AB/AB,magazine,0,0,2"}} or nil)
    end
    local legacy=module("profiles")
    legacy.init()
    local prior=legacy.expanded("it_rig_smersh",{left={sec="it_pouch_advanced"}})
    assert(prior.capacity==25 and prior.large==nil and prior.small==nil)
    print("PASS old rig and pouch LTX retain layouts without obsolete size quotas")
    local sec="it_rig_smersh"
    local left={sec="it_pouch_medium"}
    local right={sec="it_pouch_medical"}
    local p=modular()
    local field,assault,patrol="it_rig_field_mk2","it_rig_assault_mk2","it_rig_patrol"
    local all={"small","medium","large","tall","advanced","medical","utility"}
    for _,side in ipairs({"left","right"}) do
        for i,name in ipairs(all) do
            local item="it_pouch_"..name
            assert(p.mount_allowed(sec,side,item))
            assert(not p.mount_allowed(patrol,side,item))
            assert(p.mount_allowed(field,side,item)==(side=="left" and i>5))
            assert(p.mount_allowed(assault,side,item)==(i<=2 or side=="right" and i==6))
        end
    end
    assert(p.expanded(patrol).capacity==12 and not p.expanded(patrol).mounts)
    local field_grid=p.expanded(field,{left=right})
    assert(field_grid.capacity==22 and not field_grid.mounts.right and field_grid.map[1][8].side=="left")
    local attack=p.expanded(assault,{left=left,right=right})
    assert(attack.capacity==32 and attack.map[2][11].side=="left" and attack.map[2][13].side=="right")
    assert(not attack.map[3][11] and not attack.map[3][13] and attack.map[3][9])
    assert(p.expanded(assault).capacity==24 and p.expanded(field).capacity==18)
    print("PASS 56 default rig, side and pouch combinations, fixed Patrol and Mk II layouts")
    for _,suffix in ipairs({"s","m","l"}) do
        local retired="af_magpouch_"..suffix
        assert(not p.rig(retired) and not p.case(retired))
        for _,side in ipairs({"left","right"}) do assert(not p.mount_allowed(sec,side,retired)) end
    end
    local utility=p.expanded(sec,{left={sec="it_pouch_utility"},right=right})
    local kit={w=2,h=1,sec="medicine"}
    assert(L.inside(utility,kit,9,1,false) and not L.inside(utility,kit,9,2,false))
    assert(L.inside(utility,kit,11,1,false) and L.inside(utility,kit,11,2,false))
    assert(L.inside(utility,{w=1,h=1,sec="meal"},10,2,false))
    assert(not L.inside(utility,{w=1,h=1,sec="mag"},10,2,false))
    assert(p.pouch(left.sec).priority==50 and p.pouch("it_pouch_utility").priority==10)
    local g=p.expanded(sec,{left=left,right=right})
    assert(g.capacity==27 and g.medium==nil and p.rig(sec).capacity==19)
    assert(L.inside(g,{sec="mag",w=1,h=2},9,1,false))
    assert(not L.inside(g,{sec="mag",w=1,h=2},9,1,true))
    assert(not L.inside(g,{sec="mag",w=1,h=1},11,2,false))
    assert(L.inside(g,{sec="injector",w=1,h=1},11,2,false))
    assert(not L.inside(g,{sec="meal",w=1,h=1},11,2,false))
    assert(not L.inside(g,{sec="medicine",container=true,w=1,h=1},11,2,false))
    assert(not L.inside(g,{sec="mag",w=2,h=1},8,1,false))
    local only=p.expanded(sec,{right=right})
    assert(only.capacity==23 and not only.map[1][9] and only.map[2][11].side=="right")
    local off=modular(nil,{enabled="false",allow_auto_distribution="false"})
    assert(not off.mount_allowed(sec,"right",right.sec) and not off.pouch(right.sec).priority)
    assert(off.expanded(sec,{right=right}).capacity==23)
    local custom=modular({rig_mounts={it_rig_field_mk2="right"},mount_right={accepts="medical"},
        pouches={it_pouch_medical="AB,medical,0,0,0"},rules={medical="section:injector"}})
    assert(custom.mount_allowed("it_rig_field_mk2","right",right.sec) and not custom.mount_allowed(sec,"right",left.sec))
    assert(custom.pouch(right.sec).profile.capacity==2 and not custom.pouch(right.sec).accepts("medicine"))
    local restricted=modular({rig_mounts={[assault]="left",[patrol]="right"},
        mount_left={[field]="section:it_pouch_small,medical",[assault]="-section:it_pouch_medium,magazine"}})
    assert(restricted.mount_allowed(field,"left","it_pouch_small") and restricted.mount_allowed(field,"left",right.sec))
    assert(not restricted.mount_allowed(field,"left",left.sec) and not restricted.mount_allowed(field,"left","it_pouch_utility"))
    assert(restricted.mount_allowed(patrol,"right",left.sec) and restricted.mount_allowed(sec,"left",left.sec))
    assert(restricted.mount_allowed(assault,"left","it_pouch_advanced"))
    assert(not restricted.mount_allowed(assault,"left",left.sec) and not restricted.mount_allowed(assault,"right"))
    local function offers(rules,sec,side,other)
        local result=rules.compatible_mounts(sec) or {}
        for _,list in ipairs({result.both or {},result[side] or {}}) do
            for _,item in ipairs(list) do if item==other then return true end end
        end
        return false
    end
    for _,rules in ipairs({p,restricted,custom,off}) do
        for _,rig in ipairs({sec,field,assault,patrol}) do
            for _,side in ipairs({"left","right"}) do
                for _,suffix in ipairs(all) do
                    local item="it_pouch_"..suffix
                    local allowed=rules.mount_allowed(rig,side,item)
                    assert(offers(rules,rig,side,item)==allowed)
                    assert(offers(rules,item,side,rig)==allowed)
                end
            end
        end
    end
    local one=profiles(nil,nil,{native_hover={show_supported_pouches="false"}})
    assert(not one.compatible_mounts(sec) and one.compatible_mounts(left.sec))
    local two=profiles(nil,nil,{native_hover={show_compatible_rigs="false"},container_tooltips={enabled="false"}})
    assert(two.compatible_mounts(sec) and not two.compatible_mounts(left.sec))
    for _,key in ipairs({"show_rig_mounts","show_mount_contents","show_magazine_details","show_pouch_weight",
        "show_mixed_ammunition"}) do
        assert(p.tooltip_config()[key])
        assert(not profiles(nil,nil,{container_tooltips={[key]="false"}}).tooltip_config()[key])
        assert(not pcall(profiles,nil,nil,{container_tooltips={[key]="off"}}))
    end
    for _,n in ipairs({"0","1.5","7"}) do
        assert(not pcall(profiles,nil,nil,{container_tooltips={max_pouch_rows=n}}))
    end
    assert(profiles(nil,nil,{container_tooltips={max_pouch_rows="6"}}).tooltip_config().max_pouch_rows==6)
    assert(not pcall(profiles,nil,nil,{native_hover={show_supported_pouches="maybe"}}))
    print("PASS native hover matches all 224 default, restricted, custom and disabled mount checks in both directions")
    local old=restricted.expanded(assault,{left=left,right=right})
    assert(old.capacity==32 and old.map[1][11].side=="left" and old.map[1][13].side=="right")
    assert(not restricted.expanded(assault).mounts.right)
    for _,v in ipairs({"magazine,","magazine,magazine","section:unknown","section:it_rig_field_mk2",
        "medical,-medical","-medical","utility,-section:it_pouch_utility"}) do
        assert(not pcall(modular,{mount_left={[field]=v}}),v)
    end
    assert(not pcall(modular,{mount_right={it_rig_unknown="magazine"}}))
    print("PASS per-side family and exact pouch overrides, exclusions, defaults and retired occupied lanes")
    for _,v in ipairs({"3x1,medical,0,0,0","1x4,medical,0,0,0","1x1,missing,0,0,0","2x2,medical,invalid"}) do
        assert(not pcall(modular,{pouches={it_pouch_medical=v}}))
    end
    assert(not pcall(modular,{rig_mounts={it_rig_smersh="left,left"}}))
    assert(not pcall(modular,{mount_left={accepts="missing"}}))
    print("PASS expansion settings, side restrictions, layouts, immutable base, filters, disabled mounts and invalid LTX")
end
