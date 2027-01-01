-- Simulate Lua VM replacement independently of the serialized sale. X-Ray
-- retains character data and does not repeat the initialization callback.
return function(t)
    local parser=setmetatable({},{__index=_G})
    setfenv(assert(loadfile(arg[1].."/../Anomaly/gamedata/scripts/slaxml.script")),parser)()
    local xenotech="esc_smart_terrain_5_7_loner_mechanic_stalker"
    local loris="esc_main_base_trader_mlr"
    local function definitions(name)
        local path="configs/gameplay/"..name..".xml"
        return t.trade.I.trade_source(path,t.upstream("GFY Full Pack",path))
    end
    local files={
        npc_profile=definitions("npc_profile"),
        npc_profile_extra=[[<xml>
            <character id="alias"><specific_character>other_id</specific_character></character>
            <character id="ambiguous"><specific_character>other_id</specific_character></character>
            <character id="ambiguous"><specific_character>second</specific_character></character>
        </xml>]],
        character_desc_escape=definitions("character_desc_escape"),
        broken="<xml><specific_character id='incomplete'><money infinitive='1'/>",
        extra="\239\187\191"..[[<xml>
            <specific_character id="other_id"><money min="37" max="37" infinitive="1"/></specific_character>
            <specific_character id="finite"><money min="1000000" max="1000000" infinitive="0"/></specific_character>
            <specific_character id="no_flag"><money min="1000000" max="1000000"/></specific_character>
            <specific_character id="two"><money infinitive="0"/><money infinitive="1"/></specific_character>
            <specific_character id="dup"><money infinitive="1"/></specific_character>
            <!-- <specific_character id="comment"><money infinitive="1"/></specific_character> -->
        </xml>]],
        override=[[<xml><specific_character id="dup"><money infinitive="0"/></specific_character></xml>]]
    }
    local function restart()
        local reads,init=0,nil
        local env=setmetatable({
            SYS_GetParam=function(kind,sec,key)
                assert(kind==0 and sec=="profiles")
                if key=="files" then return "npc_profile, npc_profile_extra" end
                assert(key=="specific_characters_files")
                return "missing, broken, character_desc_escape, extra, override"
            end,
            getFS=function() return {update_path=function(_,root,path)
                assert(root=="$game_config$")
                return assert(path:match("^gameplay\\([%w_]+)%.xml$"))
            end} end,
            r_file_as_string=function(name)
                reads=reads+1
                return assert(files[name],"missing")
            end,
            slaxml=parser, inventory_tetris_access=t.E.inventory_tetris_access,
            CSpecificCharacterInit=function() end,
            RegisterScriptCallback=function(name,f)
                assert(name=="on_specific_character_init")
                init=f
            end
        },{__index=_G})
        env._G=env
        setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_traders.script")),env)()
        env.start()
        return env,init,function() return reads end
    end
    local env,init,reads=restart()
    init(xenotech,{money_infinitive=true})
    init(loris,{money_infinitive=false})
    assert(env.policy(xenotech)==true and env.policy(loris)==false and reads()==0)
    env,init,reads=restart()
    for _,id in ipairs({xenotech,loris,"esc_2_12_stalker_trader","army_south_mechan_mlr","alias"}) do
        local flag,source=env.policy(id)
        assert(flag==true and source=="xml",id.." "..source)
    end
    for _,id in ipairs({"dup","two","no_flag","comment","ambiguous","incomplete","finite","other","unknown",""}) do
        assert(not env.policy(id),id)
    end
    init("other_id",{money_infinitive=false})
    assert(env.policy("alias")==false and reads()==7)
    return restart,xenotech,loris
end
