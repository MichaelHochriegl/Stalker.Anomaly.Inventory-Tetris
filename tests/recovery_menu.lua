-- Invoke the installed MCM callback with its actual unpack/exec behavior.
return function(t)
    local src=t.upstream("109- MCM Mod Configuration Menu - RavenAscendant","scripts/ui_mcm.script")
    local m={UI_MCM={},cc=function(path,id) return path.."/"..id end,print_dbg=function() end,unpack=unpack}
    t.execute(t.method(src,"exec")..t.method(src,"UI_MCM:Callback_Button"),m,"MCM button")
    local options={}
    local menu={_Cap={}}
    local pages=t.E.inventory_tetris_mcm.on_mcm_load().gr
    local page=pages[#pages]
    assert(page.id=="support")
    for _,v in ipairs(page.gr) do
        if v.type=="button" then
            assert(v.functor_ui and not v.def and not v.val)
            options[v.id]=v
        end
    end
    local function press(id)
        local text
        local c={SetText=function(_,value) text=value end}
        menu._Cap["inventory_tetris_support_"..id]={TextControl=function() return c end}
        m.UI_MCM.Callback_Button(menu,nil,"inventory_tetris/support",id,assert(options[id]))
        return assert(text)
    end
    return function(id,defer)
        local result=press(id)
        if defer or not result:find("Queued") then return result end
        assert(press("status"):find("Queued"))
        t.frame()
        return press("status")
    end
end
