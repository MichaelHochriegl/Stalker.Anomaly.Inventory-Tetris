-- The same real layouts are exercised twice, as the worn shell and as
-- the nested armor case's outer backpack. No rectangle overrides here.
return function(E,slots,obj,loot_tests,popup)
    local gear=E.inventory_tetris_equipment
    local old=slots[13]
    local original_seed=arg[6]
    local ini=E.ini_file([[inventory_tetris\backpacks.ltx]])
    assert(ini:line_count("backpacks")==12)
    for i=0,11 do
        local ok,sec=ini:r_line("backpacks",i,"","")
        print("Backpack trial",sec)
        assert(ok and E.inventory_tetris_containers.kind(sec)=="pack")
        slots[13]=obj(1500+i,sec,E.SYS_GetParam(2,sec,"inv_weight",1))
        local p=select(5,gear.current())
        assert(p.map and p==gear.backpack(sec))
        loot_tests(popup,"roster",{"smersh",2,3,2,2,11,1,false,"large","right"})
        assert(slots[13]:id()==1500+i)
        slots[13]=old
        -- Vary both the rig pair and callback order. With 1705 the
        -- twelve trials collectively cover every pouch model.
        arg[6]=tostring((tonumber(original_seed) or 1705)+29*i)
        loot_tests(popup,"endurance",nil,sec)
        arg[6]=original_seed
        assert(slots[13]==old)
    end
end
