-- Two separately spawned 9x19 AP packets on the player's All tab.
-- Exercise the installed AMGT hooks when present, without requiring the addon.
return function(t)
    local E,a=t.E,t.a
    local sec="ammo_9x19_ap"
    local native,kind,utils=E.IsAmmo,E.IsItem,E.utils_item
    local prev,store,weapon,grid=E.amgt_config,E.amgt_store,E.item_weapon,E.amgt_grid
    local C,cases=E.utils_ui.UICellContainer,E.inventory_tetris_cases
    local find,reset,target=C.FindSimilar,C.Reset,cases.stack_target
    local limit=60
    local cfg={cartons={},ammo=function(s)
        if s==sec then return {loose=limit} end
    end}
    E.amgt_config,E.amgt_store=cfg,{separate={}}
    E.amgt_grid={module=function(name) return E["inventory_tetris_"..name] end}
    E.item_weapon={ammo_aggregation=function() end}
    local mod=os.getenv("IT_TEST_AMMO")
    local installed,script=pcall(t.upstream,mod or "Ammunition-Management-v0.1.0-alpha.4","scripts/amgt_loose.script")
    if mod then assert(installed,script) end
    if installed and not E.amgt_loose then
        local env=setmetatable({},{__index=E})
        t.execute(script,env,"AMGT loose packets")
        env.install()
    end
    E.IsAmmo=function(o) return o:section()==sec end
    E.IsItem=function(k,s) if s==sec and k=="ammo" then return 15 end end
    E.utils_item={has_upgrades=function() return false end}
    t.params[sec]={class="AMMO_S",kind="w_ammo",box_size=15,inv_grid_width=1,inv_grid_height=1,inv_grid_scale=1}
    local left,right=16219,16324
    local objects={t.obj(left,sec),t.obj(right,sec)}
    for _,obj in ipairs(objects) do obj.ammo_get_count=function() return 15 end end
    local function open(data)
        t.load(data)
        t.populate(objects)
        t.show()
        a:Update()
        return t.check()
    end
    local function start(split)
        local data={inventory_tetris={version=4,cols=18,items={}},inventory_tetris_stacking={matches=true}}
        for i,obj in ipairs(objects) do
            data.inventory_tetris.items[obj:id()]={sec=sec,x=i==1 and 4 or 8,y=3,w=1,h=1,manual=true,rotated=false}
        end
        local s=open(data)
        if split then E.amgt_store.separate[right]=sec end
        local function item(id) return assert(s.board.by_index[a.indx_id[id]]) end
        assert(item(left).x==4 and item(right).x==8)
        return s,item
    end
    local function settle()
        for i=1,4 do a:Update() end
        t.check()
    end
    local function cyan(s)
        assert(s.last_preview.ok and s.last_preview.merge==left)
        assert(s.preview[2].rgb[4]==255 and s.merge_badge[3].shown)
    end
    a.stack,a.priler_stacking=true,true
    -- Check mouse-up itself. Waiting for the sorter to settle used to
    -- hide the blank frame (or several frames on a large inventory).
    do
        local s,it=start()
        local limit_for_bag,reset_bag=a.GetDeferredLimit,a.Reset
        local add,remove=a.owner.On_CC_Add,a.owner.On_CC_Remove
        local clear,show=a.scroll.Clear,a.st.Show
        local resets,detached,hidden=0,0,0
        a.GetDeferredLimit=function() return 2 end
        a.Reset=function(self,...) resets=resets+1; return reset_bag(self,...) end
        a.scroll.Clear=function(self,...) detached=detached+1; return clear(self,...) end
        a.st.Show=function(self,v)
            if not v then hidden=hidden+1 end
            return show(self,v)
        end
        -- Native UIInventory schedules its weight refresh on both callbacks.
        a.owner.On_CC_Add=function(self) self.update_info=true end
        a.owner.On_CC_Remove=a.owner.On_CC_Add
        a:Scroll_SetPos(100,true)
        t.hover(4,3,false)
        local scroll,pool=a.scroll_pos,a.idxer
        assert(scroll>0)
        local function visible()
            assert(a.st:IsShown() and not s.staged and s.board,"blank inventory during stack drag")
            assert(not a.sorter and not a.deferred and resets==0,"stack drag reset the whole bag")
            assert(detached==0 and hidden==0,"stack drag detached or hid the grid")
            assert(a.scroll_pos==scroll and a.idxer==pool,"stack drag moved scroll or grew cell pool")
            t.check()
        end
        local function frames()
            visible()
            a:Update()
            visible()
            a.owner.update_info=false
            a:Update()
            visible()
        end
        for i=1,3 do
            t.start(8,3,false)
            t.release(4,3,true,false)
            frames()
            assert(it(left)==it(right) and cases.rounds(it(left),t.objs)==30)
            t.key(9,true)
            t.start(4,3,false)
            assert(s.drag.split.ids[1]==left,"equal packets must use the lower ID")
            t.release(8,3,true,false)
            t.key(9,false)
            frames()
            assert(it(left)~=it(right) and #it(left).ids==1 and #it(right).ids==1)
            assert(s.board.cells[3][4] and s.board.cells[3][8])
        end
        a.GetDeferredLimit,a.Reset=limit_for_bag,reset_bag
        a.scroll.Clear,a.st.Show=clear,show
        a.owner.On_CC_Add,a.owner.On_CC_Remove=add,remove
        -- Fail between native removal and re-add. The verified list must
        -- recover both IDs and restore staging and scroll hooks.
        local append,ignore=a.AddItem,a.ignore_scroll
        local failed=false
        a.AddItem=function() failed=true; error("injected add failure") end
        t.start(8,3,false)
        t.release(4,3,true,false)
        a.AddItem=append
        settle()
        assert(failed and not s.restacking and not s.staged and a.ignore_scroll==ignore)
        assert(it(left)==it(right) and cases.rounds(it(left),t.objs)==30)
        t.hide()
        print("PASS stack merge and Shift split stay visible through mouse-up and pending info refresh")
    end
    for _,mode in ipairs({"ordinary","miss","split"}) do
        local s,it=start(mode=="split")
        E.amgt_store.separate[999]=sec
        local lookup=a.GetCell_SEC
        if mode=="miss" then a.GetCell_SEC=function() return false end end
        t.start(8,3,false)
        t.hover(4,3,false)
        cyan(s)
        t.hover(5,3,false)
        assert(s.last_preview.ok and not s.last_preview.merge and not s.merge_badge[1].shown)
        t.release(4,3,true,false)
        settle()
        assert(it(left)==it(right) and it(left).x==4 and #it(left).ids==2,mode)
        assert(cases.rounds(it(left),t.objs)==30)
        assert(not E.amgt_store.separate[right] and E.amgt_store.separate[999]==sec)
        t.hide()
        local save={}
        t.save(save)
        open(save)
        assert(it(left)==it(right) and it(right).x==4)
        t.hide()
        a.GetCell_SEC=lookup
    end
    -- Recheck room at release. A failed merge must not swap the two IDs.
    local s,it=start(true)
    t.start(8,3,false)
    t.hover(4,3,false)
    cyan(s)
    limit=15
    t.key(1,false)
    settle()
    assert(it(left).x==4 and it(right).x==8 and E.amgt_store.separate[right]==sec)
    t.start(8,3,false)
    t.hover(4,3,false)
    assert(not s.last_preview.ok and not s.last_preview.merge and not s.merge_badge[1].shown)
    t.release(4,3,false,false)
    settle()
    assert(it(left).x==4 and it(right).x==8)
    t.hide()
    E.amgt_store.separate[right]=nil
    limit=60
    s,it=start()
    local storage=E.inventory_tetris_storage
    local pinned=storage.pinned
    storage.pinned=function(id) return id==left end
    t.start(8,3,false)
    t.release(4,3,false,false)
    settle()
    assert(it(left).x==4 and it(right).x==8)
    storage.pinned=pinned
    t.hide()
    objects[3]=t.obj(16325,sec)
    objects[3].ammo_get_count=function() return 15 end
    do
        s,it=start()
        local head,child=unpack(it(right).ids)
        local small,large=5,15
        t.objs[head].ammo_get_count=function() return small end
        t.objs[child].ammo_get_count=function() return large end
        t.key(9,true)
        t.start(8,3,false)
        assert(s.drag.split.ids[1]==child)
        t.hover(12,3,false)
        t.hover(8,3,false)
        assert(not s.last_preview.ok and not s.last_preview.merge,"cannot merge a child into its own source")
        t.hover(12,3,false)
        small,large=15,5
        t.key(1,false)
        settle()
        assert(it(head)==it(child) and it(head).x==8,"a changed packet must cancel the split")
        small,large=5,15
        limit=20
        t.start(8,3,false)
        t.release(4,3,false,false)
        settle()
        assert(it(head)==it(child) and #it(left).ids==1,"cannot substitute a smaller packet")
        limit=30
        t.start(8,3,false)
        t.release(4,3,true,false)
        t.key(9,false)
        settle()
        assert(it(left)==it(child) and it(head).x==8 and cases.rounds(it(left),t.objs)==30)
        assert(cases.rounds(it(head),t.objs)==5)
        t.hide()
        small=15
        print("PASS fullest Shift top-up, source overlap, changed counts and insufficient room")
    end
    for _,shift in ipairs({true,false}) do
        limit=30
        s,it=start()
        assert(#it(right).ids==2)
        if shift then t.key(9,true) end
        t.start(8,3,false)
        t.hover(4,3,false)
        cyan(s)
        t.release(4,3,true,false)
        if shift then t.key(9,false) end
        settle()
        assert(#it(left).ids==2 and #s.board.cells[3][8].ids==1)
        for _,obj in ipairs(objects) do assert(obj:ammo_get_count()==15) end
        t.hide()
    end
    -- A partial preview cannot silently change to a whole-stack transfer.
    s,it=start()
    t.start(8,3,false)
    t.hover(4,3,false)
    cyan(s)
    limit=60
    t.key(1,false)
    settle()
    assert(#it(left).ids==1 and #it(right).ids==2)
    t.hide()
    if installed then dofile("tests/cartons.lua")(t,cfg,sec,mod) end
    C.FindSimilar,C.Reset,cases.stack_target=find,reset,target
    E.amgt_config,E.amgt_store,E.item_weapon,E.amgt_grid=prev,store,weapon,grid
    E.IsAmmo,E.IsItem,E.utils_item=native,kind,utils
    t.params[sec]=nil
    a.stack,a.priler_stacking=nil,nil
    for _,obj in ipairs(objects) do t.objs[obj:id()]=nil end
    print("PASS 1x1 9x19 AP 15+15, native lookup miss, split rejoin, save/load, cyan plus, full target and Shift top-up",installed and "AMGT installed" or "simulated limit")
end
