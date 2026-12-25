-- Validate the shipped contract without any GAMMA files.
local source="gamedata/scripts/zzzz_inventory_tetris_starting_rigs_mcm.script"
local ini=dofile("tests/ini.lua")
local defaults={stalker="hunter",ecolog="hunter",bandit="cutaway",greh="cutaway",
    csky="marsh",renegade="marsh",freedom="marsh",army="issue",dolg="issue",
    killer="issue",isg="issue",monolith="issue"}
local groups={zombied_loadout={},custom_loadout={}}
for f in pairs(defaults) do groups[f.."_loadout"]={} end
local function run(api)
    local env=setmetatable({},{__index=_G})
    env._G=env
    env.new_game_loadout_injector_mcm=api
    local function noop() end
    local menu={LoadLoadout=noop,On_CC_Mouse1=noop}
    env.ui_mm_faction_select={UINewGame=menu}
    env.utils_ui={UICellContainer={AddItem=noop,RemoveItem=noop,TransferItem=noop,Callback=noop}}
    env.ini_sys={section_exist=function(_,sec) return sec:match("^it_rig_") end}
    env.ini_file=function(path)
        if path==[[items\settings\new_game_loadouts.ltx]] then
            return {section_exist=function(_,k)return groups[k]~=nil end,line_count=function()return 0 end}
        end
        return ini(path)
    end
    env.printf=function(fmt,...) error(string.format(fmt,...)) end
    setfenv(assert(loadfile(source)),env)()
    assert(not env.on_game_start and not env.on_mcm_load())
    local hook=menu.On_CC_Trasfer
    assert(not env.on_mcm_load() and hook==menu.On_CC_Trasfer)
    assert(menu.LoadLoadout==noop and menu.On_CC_Mouse1==noop)
    return hook
end
assert(not run(nil) and not run({}))
local api={loadout_items={},loadout_removed_items={}}
local issued,offers={},{}
function api.add_item(item)
    local f=item.faction
    assert(defaults[f] and item.amount==1)
    if item.add_to_inventory then
        assert(not issued[f] and item.points==0 and item.section=="it_rig_"..defaults[f])
        issued[f]=true
    else
        assert(issued[f] and not offers[f] and item.points==75 and item.section=="it_rig_drum")
        offers[f]=true
    end
    assert(table.concat(item.economy,",")=="st_econ_1,st_econ_2,st_econ_3")
    item.faction={[f]=true}
    item.economy={st_econ_1=true,st_econ_2=true,st_econ_3=true}
    local bucket=api.loadout_items[item.section] or {}
    api.loadout_items[item.section]=bucket
    bucket[#bucket+1]=item
end
assert(run(api))
for f in pairs(defaults) do assert(issued[f] and offers[f]) end
assert(not run(api)) -- Even a new script namespace must respect existing registrations.
print("PASS all 12 starting rigs, sling price, missing injector and duplicate prevention")
