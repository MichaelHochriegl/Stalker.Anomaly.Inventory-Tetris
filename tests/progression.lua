-- Use both real GAMMA recipe readers, workshop selection, ingredient
-- selectors and release/discharge paths. Only engine objects and UI are fake.
return function(t)
    local E,W,src=t.E,t.W,t.src
    local function noop() end
    local function control()
        return {SetText=function(self,x)self.text=x end,Enable=function(self,v)self.enabled=v end,
            SetTextColor=noop,Show=noop}
    end
    local function widgets()
        return {control(),control(),control(),control()}
    end
    E.ini_file=dofile("tests/ini.lua")
    local profiles=t.module("inventory_tetris_profiles")
    profiles.init()
    t.real_crafting_config=profiles.crafting_config
    profiles.crafting_config=function()return t.cfg end
    E.inventory_tetris_profiles=profiles
    local get_param=E.SYS_GetParam
    E.SYS_GetParam=function(t,s,k,...)
        if k=="slot" and profiles.has_backpack(s) then return 12 end
        return get_param(t,s,k,...)
    end
    E.inventory_tetris_equipment.is_rig=profiles.rig
    E.inventory_tetris_containers.kind=t.module("inventory_tetris_containers").kind
    local function recipe_ini()
        local items={{"title","equipment"}}
        for line in io.lines("gamedata/configs/items/settings/mod_craft_inventory_tetris.ltx") do
            local k,v=line:match("^(x_it_%w[%w_]*)%s*=%s*(.*)")
            if k then items[#items+1]={k,v} end
        end
        assert(#items==45)
        return {section_exist=function(_,s)return s=="1" or s=="2" end,
            line_count=function(_,s)return s=="2" and #items or 0 end,
            r_line=function(_,s,i)assert(s=="2");return true,unpack(items[i+1]) end}
    end
    local achievement=false
    E.itms_manager={ini_craft=recipe_ini()}
    E.str_explode=function(line)
        local out={}
        for field in line:gmatch("[^,%s]+") do out[#out+1]=field end
        return out
    end
    E.ini_sys={section_exist=function(_,sec)return sec~="tle" end}
    E.game_achievements={has_achievement=function(s)assert(s=="artificer_eagerness");return achievement end}
    E.ui_workshop.list_element=noop
    E.workshop_toolkits={"basic","advanced","expert"}
    E.ui_workshop.workshop_toolkits=E.workshop_toolkits
    E.item_recipe={UIRecipe={}}
    E.utils_obj={play_sound=noop}
    E.UIWorkshopCraft=W
    t.module("auto",src("workshop_autoinject"))
    t.module("click",assert(src("ui_workshop"):match("function UIWorkshopCraft:On_CC_Mouse1%b().-\nend\n")))
    local ui=setmetatable({recipes={},recipes_type={},list_menu={AddExistingItem=noop},recipes_items={},
        toolkits_state={},last_type=2,CC={list={cell={}}},ShowComponents=noop,stashId=1,
        itm_line=widgets(),itm_line_c=widgets(),itm_b=widgets(),itm_num=widgets(),itm_name=widgets(),
        itm_ico=widgets(),itm_ico_temp=widgets(),btn_craft=control(),cap_components=control(),cap_r=control(),
        itm_b_r=control(),itm_name_r=control(),itm_num_r=control(),itm_ico_r=control(),itm_line_r1=control(),
        itm_line_r3=control(),itm_b_t=control(),itm_ico_t=control(),itm_ico_temp_t=control(),itm_name_t=control()},
        {__index=W})
    E.IsItem=function(k,sec,obj)
        if k=="ammo" and sec=="test_ammo" then return 10 end
        return k=="multiuse" and (sec or obj:section())=="sewing_thread"
    end
    E.utils_item.is_degradable=function()return true end -- force both GAMMA rescans
    E.utils_item.discharge=function(o)
        assert(o.uses>1 and not t.deleted[o:id()])
        o.uses=o.uses-1
    end
    local function add(id,owner,sec,units,cond)
        local obj=t.new(id,owner,sec,cond)
        obj.uses=units or 1
        function obj:get_remaining_uses()return self.uses end
        return obj
    end
    local function clear()
        for id in pairs(t.objects) do if id>10 then t.objects[id]=nil end end
        for _,list in ipairs({t.records,t.deleted,t.created,t.locks,t.opened,t.lost}) do
            for key in pairs(list) do list[key]=nil end
        end
    end
    local function click(i)
        ui.CC.list.cell[i]={flags={info=i}}
        ui:On_CC_Mouse1("list",i)
    end
    local function totals()
        local counts={}
        for id,o in pairs(t.objects) do
            if id>10 then counts[o:section()]=(counts[o:section()] or 0)+o.uses end
        end
        return counts
    end
    local function seed(r)
        clear()
        local id=100
        for _,pair in ipairs(r) do
            local sec,amount=unpack(pair)
            local container=E.inventory_tetris_containers.kind(sec)
            if container then
                -- Only this empty spare may be consumed. A cheaper,
                -- loaded copy appears in each of the three inventories.
                for j,owner in ipairs({t.actor,t.bench,t.near}) do
                    add(40+j,owner,sec,1,.02)
                    t.records[40+j]={id=40+j,box=500+j,items={[600+j]={sec="cargo"}}}
                end
            end
            for n=1,amount+1 do
                local owner=({t.actor,t.near,t.bench})[1+(n-1)%3]
                -- Force several full releases followed by a partial use.
                local units=sec=="sewing_thread" and n>=amount and 2 or 1
                if container then owner=t.near end
                add(id,owner,sec,units,.8)
                id=id+1
            end
        end
        ui.recipes_items[r.rsp]=true
    end
    local function test_recipe(i,r)
        seed(r)
        local before=totals()
        ui.toolkits_state={}
        click(i)
        assert(not ui.craft_allow_r and not ui.btn_craft.enabled)
        ui:Craft()
        assert(not next(t.deleted) and not next(t.created))
        ui.toolkits_state[r.tool]=true
        click(i)
        assert(ui.craft_allow_r and ui.btn_craft.enabled,r.sec)
        ui:Craft()
        ui:Craft()
        assert(#t.created==1 and t.created[1]==r.sec,r.sec)
        local after=totals()
        for _,pair in ipairs(r) do
            local sec,amount=unpack(pair)
            assert(before[sec]-(after[sec] or 0)==amount,r.sec.." wrong cost "..sec)
        end
        for locked in pairs(t.records) do assert(t.objects[locked]) end
    end
    if t.nested then
        ui:LoadRecipes()
        return dofile("tests/nested_crafting.lua")(t,ui,add,click)
    end
    local normal={}
    for _,discount in ipairs({false,true}) do
        achievement=discount
        ui:LoadRecipes()
        assert(#ui.recipes[2]==44)
        local notes={}
        for _,sec in ipairs({"recipe_basic_0","recipe_basic_1","recipe_advanced_1","recipe_expert_1"}) do
            local book={section=sec,recipes={}}
            E.item_recipe.UIRecipe.LoadRecipes(book)
            for _,r in ipairs(book.recipes) do notes[r.sec]=r end
        end
        for i,r in ipairs(ui.recipes[2]) do
            local book=assert(notes[r.sec])
            assert(#book==#r and E.inventory_tetris_containers.kind(r.sec),r.sec)
            if not discount then normal[r.sec]=r end
            for j,pair in ipairs(r) do
                local amount=normal[r.sec][j][2]
                if discount and amount>4 then amount=amount-1 end
                assert(book[j][1]==pair[1] and book[j][2]==amount and pair[2]==amount)
            end
            test_recipe(i,r)
        end
    end
    print("PASS",t.profile,"44 workshop and note recipes x 2 perk states, toolkit gates, split thread, exact spending and double click")
    local function preview(i,r)
        seed(r)
        ui.toolkits_state={[r.tool]=true}
        click(i)
        assert(ui.craft_allow_r)
    end
    local function cancel()
        local before=totals()
        ui:Craft()
        assert(not next(t.created) and not next(t.deleted) and not ui.craft_allow_r)
        local after=totals()
        for sec,n in pairs(before) do assert(n==after[sec]) end
    end
    local tested=0
    for i,r in ipairs(ui.recipes[2]) do
        local sec=r[1][1]
        if E.inventory_tetris_containers.kind(sec) then
            tested=tested+1
            -- Three cheaper loaded copies, two empty spares. Changing
            -- the chosen one must not release any other ingredient.
            preview(i,r)
            local id=assert(ui.craft_item[1][1])
            assert(id==100)
            t.records[id]={id=id,box=901,items={[902]={sec="it_case_ammo"}}}
            t.records[902]={id=902,box=903,items={[904]={sec="ammo"}}}
            cancel()
            assert(t.records[902].items[904] and t.objects[id] and t.objects[101])
            preview(i,r)
            t.opened[id]=true
            cancel()
            preview(i,r)
            t.locks[id]=true
            cancel()
            preview(i,r)
            t.locks[ui.craft_item[2][1]]=true
            cancel()
            preview(i,r)
            t.records[2]={stationary=true,kind="release",id=2,items={},box=901}
            cancel()
            preview(i,r)
            t.set_busy(true)
            cancel()
            t.set_busy(false)
            preview(i,r)
            t.callbacks.load_state()
            cancel()
            preview(i,r)
            t.missing(true)
            cancel()
            t.missing(false)
            preview(i,r)
            t.callbacks.server_entity_on_unregister({id=id})
            add(id,t.near,sec,1,.8)
            cancel()
            preview(i,r)
            ui.toolkits_state[r.tool]=false
            cancel()
            preview(i,r)
            ui.last_index=i+1
            cancel()
            preview(i,r)
            ui.recipes_items[r.rsp]=false
            cancel()
            preview(i,r)
            local amount=r[2][2]
            r[2][2]=amount+1
            cancel()
            r[2][2]=amount
            preview(i,r)
            -- A foreign selection cannot add an unchecked side release.
            ui.complexCraft={{id1=41,id2=42}}
            cancel()
            preview(i,r)
            ui.it_recipe=nil
            cancel()
            preview(i,r)
            t.records[790]={id=790,box=791,items={},arrivals={[id]={}}}
            cancel()
            preview(i,r)
            t.records[790]={id=790,box=791,items={},outbound={[id]={}}}
            cancel()
            preview(i,r)
            t.lost[7]={id=id,items={[812]={sec="cargo"}}}
            cancel()
            preview(i,r)
            t.cfg.allow_spare_substitution=true
            t.records[id]={id=id,box=901,items={[902]={sec="nested"}}}
            t.locks[101]=true
            cancel()
            t.cfg.allow_spare_substitution=false
            preview(i,r)
            t.cfg.allow_spare_substitution=true
            t.locks[id]=true
            ui:Craft()
            assert(t.objects[id] and t.deleted[101] and #t.created==1)
            t.cfg.allow_spare_substitution=false
            preview(i,r)
            t.cfg.allow_nearby_stashes=false
            click(i)
            assert(not ui.craft_allow_r and ui.itm_num[1].text=="0/1")
            t.cfg.allow_nearby_stashes=true
            if sec:match("^it_pouch_") then
                preview(i,r)
                E.inventory_tetris_equipment.saved=function()return {id=780,mounts={right={id=id}}} end
                cancel()
                E.inventory_tetris_equipment.saved=noop
            end
        end
        if r.sec=="it_rig_cutaway" then
            -- One partly used spool and one full. The full spool
            -- alone could cover the requirement after the first vanishes.
            preview(i,r)
            assert(ui.craft_item[1][1]==100 and ui.craft_item_remain[1].id==101)
            t.objects[100]=nil
            cancel()
            preview(i,r)
            t.objects[101].uses=1
            cancel()
            preview(i,r)
            t.cfg.prefer_partial_materials=false
            add(96,t.actor,"sewing_thread",2,.2)
            click(i)
            assert(ui.craft_item[1][1]==96 and not ui.craft_item_remain[1].id)
            t.cfg.prefer_partial_materials=true
            click(i)
            assert(ui.craft_item[1][1]==100 and ui.craft_item_remain[1].id==96)
        end
    end
    assert(tested==5)
    print("PASS",t.profile,"five upgrades, loaded twins, nested cargo, mounts, late locks, source loss, ID reuse and exact thread")
    -- Mixed third-party recipe. Two partly full boxes cannot stand in for
    -- two full boxes. Preserve GAMMA's partial-box field for its own Craft.
    clear()
    add(127,t.actor,"it_case_ammo")
    local function rounds(id,count)
        local o=add(id,t.actor,"test_ammo",count)
        function o:ammo_box_size() return 10 end
        function o:ammo_get_count() return self.uses end
        function o:ammo_set_count(n) self.uses=n end
        return o
    end
    rounds(128,4)
    local last=rounds(129,5)
    ui.recipes[2][43]={sec="extra_case",tool=1,rsp="recipe_basic_0",{"it_case_ammo",1},{"test_ammo",1}}
    ui.toolkits_state[1]=true
    click(43)
    assert(not ui.craft_allow_r and ui.itm_num[2].text=="9/10")
    cancel()
    last.uses=8
    click(43)
    assert(ui.craft_allow_r and ui.craft_item_remain[2].ammo_left==2)
    last.uses=7
    cancel()
    -- CUSTOM's workshop provides no partial-ammo discharge handler.
    -- The supplied recipes never use ammunition.
    if t.profile=="CUSTOM" then last.uses=6 end
    click(43)
    ui:Craft()
    if t.profile=="G.A.M.M.A" then
        assert(t.deleted[127] and t.deleted[128] and last.uses==1)
    else
        assert(t.deleted[127] and t.deleted[128] and t.deleted[129])
    end
    print("PASS",t.profile,"mixed storage recipe counts rounds and invalidates a changed ammo box")
    dofile("tests/service.lua")(t,clear,add)
    -- If a bad storage override prevents the grid from starting, native
    -- workshop recipes are still present. Only managed crafts must stop.
    t.guard.start(true)
    for i,r in ipairs(ui.recipes[2]) do
        if r.sec=="it_case_ammo_large" then
            seed(r)
            ui.toolkits_state[r.tool]=true
            click(i)
            assert(not ui.craft_allow_r)
            cancel()
        end
    end
    clear()
    add(127,t.actor,"prt_i_scrap")
    add(128,t.actor,"prt_i_fasteners")
    ui.recipes[2][43]={sec="ordinary_tool",tool=1,rsp="recipe_basic_0",{"prt_i_scrap",1},{"prt_i_fasteners",1}}
    ui.toolkits_state[1]=true
    click(43)
    assert(ui.craft_allow_r)
    ui:Craft()
    assert(t.deleted[127] and t.deleted[128] and t.created[1]=="ordinary_tool")
    print("PASS",t.profile,"invalid storage config blocks container upgrade and delegates ordinary workshop crafts")
end
