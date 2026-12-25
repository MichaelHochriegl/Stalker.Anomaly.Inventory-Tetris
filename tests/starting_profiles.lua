-- Offline only. No global installation, engine calls or writes.
-- Run luajit tests/starting_profiles.lua /path/to/GAMMA
-- Use the profiles' winning scripts in private environments. Substitute only
-- UI drawing, grid space, system item metadata, RNG and engine services.
local shipped="gamedata/scripts/zzzz_inventory_tetris_starting_rigs_mcm.script"
local parse_ini=dofile("tests/ini.lua")
local root=assert(arg[1],"expected GAMMA path").."/"
local function read(path)
    local f=assert(io.open(path,"rb"))
    local s=f:read("*a"):gsub("\r","")
    f:close()
    return s
end
local function rows(text,sections,parents)
    local target
    for line in text:gmatch("[^\n]+") do
        line=line:gsub(";.*","")
        local k,p=line:match("^%s*!?%[([%w_]+)%]:?([%w_,]*)")
        if k then
            sections[k]=sections[k] or {}
            target=sections[k]
            if p~="" then parents[k]=p end
        else
            local del,key,v=line:match("^%s*(!?)([%w_%.]+)%s*=%s*(.-)%s*$")
            if key then
                if del=="!" then target[key]=nil else target[key]=v end
            end
        end
    end
end
local cfg={}
rows(read("gamedata/configs/inventory_tetris/starting_rigs.ltx"),cfg,{})
local alt,upgrade=cfg.settings.sling_section,assert(tonumber(cfg.settings.sling_points))
assert(upgrade>0 and upgrade==math.floor(upgrade))
local rigs={}
rows(read("gamedata/configs/inventory_tetris/rigs.ltx"),rigs,{})
assert(rigs.rigs[alt] and #alt>0)
for _,sec in pairs(cfg.factions) do assert(rigs.rigs[sec] and sec~=alt) end
local function csv(s)
    local out={}
    for v in s:gmatch("[^,%s]+") do out[#out+1]=v end
    return out
end
local function keys(t)
    local out={}
    for k in pairs(t) do out[#out+1]=k end
    table.sort(out)
    return out
end
local function clone(t)
    local out={}
    for k,v in pairs(t) do out[k]=v end
    return out
end
local function method(s,name)
    local start=assert(s:find("function "..name,1,true),name)
    local _,last=s:find("\nend%s*\n",start)
    return s:sub(start,assert(last))
end
local function run(profile)
    local enabled={}
    for mod in read(root.."profiles/"..profile.."/modlist.txt"):gmatch("[^\n]+") do
        if mod:sub(1,1)=="+" then enabled[#enabled+1]=mod:sub(2) end
    end
    local function file(name,optional)
        for _,mod in ipairs(enabled) do
            local path=root.."mods/"..mod.."/gamedata/"..name
            local f=io.open(path,"rb")
            if f then f:close();return read(path) end
        end
        assert(optional,name)
        return ""
    end
    local function script(name,optional) return file("scripts/"..name..".script",optional) end
    local prefix="configs/items/settings/"
    local base=file(prefix.."new_game_loadouts.ltx")
    local patches={}
    for _,suffix in ipairs({"udp9","mac10","western_goods_drinks","western_goods_tech","efth","fe","wd"}) do
        local s=file(prefix.."mod_new_game_loadouts_"..suffix..".ltx",true)
        if s~="" then patches[#patches+1]=s end
    end
    local menu,injector,ui=script("ui_mm_faction_select"),script("new_game_loadout_injector_mcm"),script("utils_ui")
    local gather=method(script("ui_mcm"),"gather_options")
    local others={}
    for _,mod in ipairs({"drx_da_main_loadout_mcm","wpn_thompson_mcm","filters_newgameloadouts_mcm"}) do
        local s=script(mod,true)
        if s~="" then others[#others+1]=s end
    end
    local function simulate(mode,settings,factions)
        local data,parents={},{}
        rows(base,data,parents)
        for _,s in ipairs(patches) do rows(s,data,parents) end
        if mode=="dltx" then
            for faction,rig in pairs(cfg.factions) do
                data[faction.."_loadout"][rig]="false,1,0"
            end
        end
        local function merged(k)
            local all={}
            for _,p in ipairs(csv(parents[k] or "")) do
                for a,b in pairs(merged(p)) do all[a]=b end
            end
            for a,b in pairs(data[k]) do all[a]=b end
            return all
        end
        local ini={section_exist=function(_,k) return data[k]~=nil end,line_count=function(self,k)
            self.map=merged(k);self.list=keys(self.map);return #self.list
        end,r_line=function(self,k,i)
            local sec=self.list[i+1];return true,sec,self.map[sec]
        end,r_float_ex=function(_,k,v) return tonumber(data[k][v]) end}
        local noop=function() end
        local function lookup(self,sec)
            for i,c in ipairs(self.cell) do if c.section==sec then return i end end
        end
        local CC={Print=noop,GetSortMethod=noop,On_Select=noop,Scroll_Reinit=noop,
            FindFreeCell=function() return {} end}
        function CC:AddItemInCell(obj,sec,i)
            self.cell[i]=self.cell[i] or {indx=i,flags={},
                IsShown=function(c) return c.section~=nil end,
                CountChilds=function() return 0 end,HasChild=function() return false end,
                Reset=function(c) c.section=nil;c.flags={} end,
                ResetToChild=function(c) c:Reset();return true end}
            self.cell[i].section=sec
            return true
        end
        local function panel(id)
            return setmetatable({ID=id,cell={},disable_callback={},showcase=true,disable_stack=true,
                indx_id={},indx_sec={},grid={},line={},hold={},db={},rKind={},hover={},pad={Show=noop}},{__index=CC})
        end
        local M,store={},{}
        local config={w_value=function(_,k,v,x) store[v]=x end,save=noop,
            r_value=function(_,k,v) return store[v] end}
        local seed
        local env={UINewGame=M,UICellContainer=CC,ini_itm=ini,ini_sys={section_exist=function(_,sec)
            return sec~="it_rig_missing" and (mode~="missing_section" or sec~=cfg.factions.bandit) end,
            r_string_ex=noop},axr_main={config=config},ui_mm_faction_select={UINewGame=M},
            is_empty=function(t)return next(t)==nil end,is_not_empty=function(t)return next(t)~=nil end,
            game={translate_string=tostring},str_explode=csv,dup_table=clone,printf=noop,db={actor={}},
            math=math,string=string,table=table,pairs=pairs,ipairs=ipairs,type=type,tonumber=tonumber,tostring=tostring,
            alife=noop,SYS_GetParam=function(_,sec)
                if sec:match("^wpn_") then return "WP_AK74" elseif sec:match("_outfit$") then return "EQU_STLK" end
            end,random_key_table=function(t)
                seed=seed*48271%2147483647
                local list=keys(t)
                return #list>0 and list[1+seed%#list]
            end}
        env._G=env
        env.rawget,env.rawequal,env.next,env.pcall=rawget,rawequal,next,pcall
        env.printf=function(fmt,...) assert(not fmt:find("registration failed",1,true),string.format(fmt,...)) end
        env.utils_ui={UICellContainer=CC}
        env.get_time=function()return 1000 end
        env.empty_table=function(t) for k in pairs(t) do t[k]=nil end end
        env.spairs=function(t)
            local list,i=keys(t),0
            return function() i=i+1;return list[i],t[list[i]] end
        end
        env.ini_file=function(path)
            if path==[[items\settings\new_game_loadouts.ltx]] then return ini end
            if path==[[inventory_tetris\starting_rigs.ltx]] then
                return parse_ini(path,{settings=settings or {},factions=factions or {}})
            end
            return parse_ini(path)
        end
        local function exec(s,tag,scope)
            return setfenv(assert(loadstring(s,tag)),scope or env)()
        end
        for _,name in ipairs({"LoadLoadout","On_CC_Mouse1","OnStartGame","OnCheckResetList"}) do
            exec(method(menu,"UINewGame:"..name),name)
        end
        for _,name in ipairs({"TransferItem","Callback","AddIndex","RemoveIndex","GetCell_ID","GetID",
            "FindSimilar","GetCell_SEC","AddItem","RemoveItem","Reset","Reinit","On_Mouse1","On_Mouse1_DB"}) do
            exec(method(ui,"UICellContainer:"..name.."("),name)
        end
        local api=setmetatable({},{__index=env})
        env.new_game_loadout_injector_mcm=api
        exec(injector,"injector",api)
        local addon=setmetatable({},{__index=env})
        local load,click,start=M.LoadLoadout,M.On_CC_Mouse1,M.OnStartGame
        function M:On_CC_Trasfer(from,to,source,dest,sec)
            self.transfers=(self.transfers or 0)+1
            self.last_transfer=sec
            return "external"
        end
        if mode=="early" then exec(read(shipped),shipped,addon) end
        if mode~="early" then for _,code in ipairs(others) do exec(code,"external injector consumer") end end
        if mode=="conflict" then
            data.bandit_loadout[cfg.factions.bandit]="false,1,0"
            api.add_item({section=alt,points=91,faction="army"})
            api.remove_existing_item(cfg.factions.stalker)
        elseif mode=="partial" then
            data.shared.it_rig_scout="false,1,0,1"
            api.add_item({section="it_rig_patrol",economy="st_econ_2",add_to_inventory=true})
        elseif mode=="remove_sling" then api.remove_existing_item(alt)
        elseif mode=="missing" then env.new_game_loadout_injector_mcm=nil
        elseif mode=="missing_menu" then env.ui_mm_faction_select=nil
        elseif mode=="unsupported" then env.utils_ui={UICellContainer={}}
        elseif mode=="veto" then
            local add=api.add_item
            api.add_item=function(entry)
                if entry.faction=="army" then return end
                if entry.faction=="bandit" and entry.section==alt then error("simulated veto") end
                return add(entry)
            end
        end
        if mode~="base" and mode~="dltx" then
            if mode~="early" then exec(read(shipped),shipped,addon) end
            local name=assert(shipped:match("/([^/]+mcm)%.script$"))
            env[name]=addon
            local file={NameShort=function() return name..".script" end,Size=function()return 1 end}
            env.FS,env.bit_or,env.options={},noop,{}
            env.getFS=function()
                return {file_list_open_ex=function()
                    return {Size=function()return 1 end,GetAt=function()return file end}
                end}
            end
            exec(gather,"MCM discovery")
            env.gather_options()
            if mode=="early" then
                for _,code in ipairs(others) do exec(code,"late injector consumer") end
                local previous=M.On_CC_Trasfer
                function M:On_CC_Trasfer(...)
                    self.external=(self.external or 0)+1
                    assert(previous(self,...)=="external")
                end
            end
            env.gather_options()
            assert(#env.options==0)
            assert(M.LoadLoadout==load and M.On_CC_Mouse1==click and M.OnStartGame==start)
        end
        local s=setmetatable({access=true,CC={loadout=panel("loadout"),inventory=panel("inventory")},
            text_points_used={SetText=noop},text_points_left={SetText=noop},selected_map="test",
            selected_timer={},selected_hardcore_regen={},selected_difficulty="st_diff_1",
            character_name={GetText=function() return "test" end},list_map={CurrentID=function()return 1 end},
            owner={StartGame=noop}},{__index=M})
        for _,p in pairs(s.CC) do p.owner=s end
        function s:open(f,e,random,roll)
            self.selected_faction=f;self.selected_economy="st_econ_"..e
            seed=roll or 23
            self:LoadLoadout(random)
        end
        function s:click(container,key)
            self.CC[container]:On_Mouse1(assert(lookup(self.CC[container],key),key))
        end
        function s:count(container,key)
            local n=0
            for _,c in ipairs(self.CC[container].cell) do if c.section==key then n=n+1 end end
            return n
        end
        function s:signature(surcharge)
            surcharge=surcharge or 0
            local tags={"left="..(self.points_left+surcharge),"used="..(self.points_used-surcharge)}
            for side,p in pairs(self.CC) do
                for _,c in ipairs(p.cell) do
                    if c:IsShown() and not c.section:match("^it_rig_") then
                        tags[#tags+1]=side.."/"..c.section.."/"..c.flags.value
                    end
                end
            end
            table.sort(tags)
            return table.concat(tags,",")
        end
        function s:check(expected,offer)
            local found,choices=0,0
            for side,p in pairs(self.CC) do
                for _,c in ipairs(p.cell) do
                    if c:IsShown() and c.section:match("^it_rig_") then
                        if side=="inventory" then
                            found=found+1
                            assert(c.section==expected and c.flags.value==(expected==alt and upgrade or 0))
                        else
                            choices=choices+1
                            assert(offer and c.section==alt and c.flags.value==upgrade)
                        end
                    end
                end
            end
            assert(found==(expected and 1 or 0) and choices==(offer and 1 or 0))
        end
        function s:spawn()
            self:OnStartGame()
            local counts,expected={},{}
            for _,c in ipairs(self.CC.inventory.cell) do if c:IsShown() then expected[c.section]=(expected[c.section] or 0)+1 end end
            env.alife_create_item=function(sec) counts[sec]=(counts[sec] or 0)+1 end
            local branch=assert(menu:match([[%-%- Loadout%s+(local sim = alife%(%)%s+local loadout = config.-config:w_value%("character_creation","new_game_loadout"%))]]))
            exec("local config=axr_main.config\n"..branch,"new character item loop")
            assert(not store.new_game_loadout)
            for k,n in pairs(expected) do assert(counts[k]==n,k) end
            for k,n in pairs(counts) do assert(expected[k]==n,k) end
            env.alife_create_item=function() error("duplicate delivery") end
            exec("local config=axr_main.config\n"..branch,"already consumed")
            return counts
        end
        return s
    end
    local base,late,early=simulate("base"),simulate("late"),simulate("early")
    local fixed,patch,conflict=simulate("fixed",{allow_sling="false"}),simulate("dltx"),simulate("conflict")
    local missing,disabled=simulate("missing"),simulate("disabled",{enabled="false"})
    conflict:open("bandit",1)
    conflict:check(cfg.factions.bandit,false)
    conflict:open("army",1)
    assert(conflict:count("inventory",cfg.factions.army)==0 and conflict:count("loadout",alt)==1)
    conflict:click("loadout",alt)
    assert(conflict.points_used==91)
    conflict:click("inventory",alt)
    assert(conflict:count("inventory",cfg.factions.army)==0)
    for _,f in ipairs({"stalker","ecolog"}) do conflict:open(f,1); conflict:check(nil,false) end
    local veto=simulate("veto")
    veto:open("army",1);veto:check(nil,false)
    veto:open("bandit",1);veto:check(cfg.factions.bandit,false)
    veto:open("dolg",1);veto:click("loadout",alt);veto:check(alt,false)
    -- A late mod may withdraw the free starter from the menu. A subsequent
    -- purchase and refund must not grant an item we never removed.
    local withdrawn=simulate("withdrawn")
    withdrawn:open("stalker",1)
    withdrawn.CC.inventory:RemoveItem(nil,cfg.factions.stalker)
    withdrawn:click("loadout",alt)
    withdrawn:check(alt,false)
    withdrawn:click("inventory",alt)
    withdrawn:check(nil,true)
    for _,mode in ipairs({"missing_section","missing_menu","unsupported","remove_sling"}) do
        local s=simulate(mode)
        s:open("bandit",1)
        s:check((mode=="unsupported" or mode=="remove_sling") and cfg.factions.bandit or nil,false)
    end
    local partial=simulate("partial")
    for e,sec in ipairs({"it_rig_scout","it_rig_patrol",cfg.factions.bandit}) do
        partial:open("bandit",e)
        partial:check(sec,e==3)
    end
    local custom=simulate("custom",{sling_points="113",sling_section="it_rig_assault_mk2"},
        {bandit="it_rig_scout",army="it_rig_missing",isg="wpn_ppsh41"})
    for _,f in ipairs({"isg","army"}) do custom:open(f,2);custom:check(nil,false) end
    custom:open("bandit",2)
    assert(custom:count("inventory","it_rig_scout")==1)
    custom:click("loadout","it_rig_assault_mk2")
    assert(custom:count("inventory","it_rig_scout")==0 and custom.points_used==113)
    custom:click("inventory","it_rig_assault_mk2")
    assert(custom:count("inventory","it_rig_scout")==1 and custom.points_used==0)
    for _,price in ipairs({"-1","0","2.5","bad"}) do
        local s=simulate("bad",{sling_points=price})
        s:open("army",1)
        s:check(cfg.factions.army,false)
    end
    local reject=simulate("reject")
    local free=cfg.factions.stalker
    reject:open("stalker",1)
    local inv=reject.CC.inventory
    local remove,add=inv.RemoveItem,inv.AddItem
    inv.RemoveItem=function(self,obj,sec)
        if sec~=free then return remove(self,obj,sec) end
    end
    reject:click("loadout",alt)
    reject:check(free,true)
    assert(reject.points_used==0)
    inv.RemoveItem=remove
    reject:click("loadout",alt)
    inv.AddItem=function(self,obj,sec,info)
        if sec~=free then return add(self,obj,sec,info) end
    end
    reject:click("inventory",alt)
    reject:check(alt,false)
    assert(reject.points_used==upgrade)
    inv.AddItem=add
    reject:click("inventory",alt)
    reject:check(free,true)
    assert(reject.points_used==0 and reject.last_transfer==alt)
    inv.RemoveItem=function(self,obj,sec)
        if sec==free then error("simulated starter removal failure") end
        return remove(self,obj,sec)
    end
    reject:click("loadout",alt)
    reject:check(free,true)
    assert(reject.points_used==0)
    inv.RemoveItem=remove
    reject:click("loadout",alt)
    inv.AddItem=function(self,obj,sec,info)
        if sec==free then error("simulated starter restoration failure") end
        return add(self,obj,sec,info)
    end
    reject:click("inventory",alt)
    reject:check(alt,false)
    assert(reject.points_used==upgrade)
    inv.AddItem=add
    local cases,ppsh=0,{}
    for _,f in ipairs(keys(cfg.factions)) do
        local sec=cfg.factions[f]
        for e=1,3 do
            cases=cases+1
            base:open(f,e)
            local baseline=base:signature()
            local total=base.points_left
            assert(total==({1700,1400,1100})[e])
            if base:count("loadout","wpn_ppsh41")==1 then ppsh[f]=1 end
            local other=ppsh[f] and "wpn_ppsh41" or "device_flashlight"
            base:click("loadout",other)
            local selected=base:signature()
            for _,s in ipairs({missing,disabled,fixed}) do
                s:open(f,e)
                s:check(s==fixed and sec or nil,false)
                assert(s:signature()==baseline)
            end
            for _,s in ipairs({late,early}) do
                s:open(f,e)
                s:check(sec,true)
                local before=s.transfers or 0
                s:click("inventory",sec)
                assert(s:signature()==baseline)
                local default=s:spawn()
                assert(default[sec]==1 and not default[alt])
                assert(default.itm_backpack==1 and default.itm_actor_backpack==1)
                if profile=="CUSTOM" then assert(default.wd_vektor==1 and default.device_pda_0==1 and not default.device_pda_1) end
                s:click("loadout",other)
                assert(s:signature()==selected)
                local left=s.points_left
                for i=1,3 do
                    s:click("loadout",alt)
                    s:check(alt,false)
                    assert(s.points_left==left-upgrade)
                    assert(s:signature(upgrade)==selected)
                    local grant=s:spawn()
                    assert(grant[other]==1 and grant[alt]==1 and not grant[sec])
                    assert(grant.itm_backpack==1 and grant.itm_actor_backpack==1)
                    s:click("inventory",alt)
                    s:check(sec,true)
                    assert(s:signature()==selected)
                    assert(s:spawn()[sec]==1)
                end
                s:click("inventory",other)
                assert(s:signature()==baseline and s.transfers==before+8)
                s.points_left=upgrade-1
                s:click("loadout",alt)
                s:check(sec,true)
                assert(s.points_left==upgrade-1 and s.transfers==before+8)
                s:OnCheckResetList()
                s:click("loadout",alt)
                s:OnCheckResetList()
                assert(s:signature()==baseline)
                s:check(sec,true)
                s:click("loadout",alt)
                local another=f=="bandit" and "dolg" or "bandit"
                s:open(another,e)
                s:check(cfg.factions[another],true)
                assert(s.points_left==total)
                s:click("loadout",alt)
                local economy=e%3+1
                s:open(f,economy)
                s:check(sec,true)
                assert(s.points_left==({1700,1400,1100})[economy])
                s:click("loadout",alt)
            end
            -- Compare randomization on freshly constructed menus. GAMMA's RNG
            -- includes hidden pooled cells left by previous runs of the menu.
            base.CC.loadout.cell={}
            base:open(f,e,true)
            for _,s in ipairs({late,early,fixed}) do
                s.CC.loadout.cell={}
                s:open(f,e,true)
                s:check(sec,s~=fixed)
                assert(s:signature()==base:signature())
                assert(s:spawn()[sec]==1)
            end
        end
    end
    assert(early.external==early.transfers)
    -- Exercise pooled, hidden menu cells. Different pool sizes can change
    -- which random pick is drawn, but should never change the budget or
    -- the total supply of each item on the two sides.
    local function combined(s)
        local t={}
        for _,panel in pairs(s.CC) do
            for _,c in pairs(panel.cell) do
                if c:IsShown() and not c.section:match("^it_rig_") then t[#t+1]=c.section end
            end
        end
        table.sort(t)
        return table.concat(t,",")
    end
    local pool=simulate("pool")
    for _,f in ipairs(keys(cfg.factions)) do
        for e=1,3 do
            base:open(f,e)
            local contents=combined(base)
            for i=1,5 do
                pool:open(f,e,true,17*i)
                pool:check(cfg.factions[f],true)
                assert(pool.points_left>=0 and pool.points_left+pool.points_used==base.points_left)
                assert(combined(pool)==contents)
                assert(pool:spawn()[cfg.factions[f]]==1)
            end
        end
    end
    for _,s in ipairs({early,late,fixed}) do
        s:open("zombied",1)
        s:check(nil,false)
    end
    patch:open("zombied",1)
    assert(patch:count("inventory",cfg.factions.stalker)==1)
    print(profile,cases.." combinations, "..#patches.." nonempty patches, "..#others.." injector consumers")
    print("PASS one free rig, paid swap and refund, unrelated purchases, callback chaining, insufficient points")
    print("PASS reset, random parity, handoff, consumed grant, disabled mode, earlier ownership, registration order")
    print("PASS MCM rediscovery, rejected swaps, partial overrides, 180 pooled random selections")
    print("PPSh in "..table.concat(keys(ppsh),", "))
    print("Control: inherited Loner DLTX entry also reaches zombied.")
end
for _,profile in ipairs({"CUSTOM","G.A.M.M.A"}) do
    local f=io.open(root.."profiles/"..profile.."/modlist.txt","r")
    if f then
        f:close()
        run(profile)
    else
        print("SKIP starting loadout comparison, no MO2 profile "..profile)
    end
end
