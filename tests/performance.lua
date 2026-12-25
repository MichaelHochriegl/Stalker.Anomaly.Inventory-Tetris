-- Isolated simulation. Use "performance" in tests/profile.lua. Never shipped.
return function(t)
    local E,a=t.E,t.a
    local store,view=E.inventory_tetris_storage,E.inventory_tetris_view
    local function measure(name,count,fn)
        local samples,sum={},0
        for i=1,math.min(10,count) do fn() end
        collectgarbage("collect")
        local before=collectgarbage("count")
        for i=1,count do
            local start=os.clock()
            fn()
            local elapsed=(os.clock()-start)*1000
            samples[i],sum=elapsed,sum+elapsed
        end
        table.sort(samples)
        collectgarbage("collect")
        local function p(q) return samples[math.ceil(q*count)] end
        print(("PERF %s %d %.5f %.5f %.5f %.5f %.5f %.1f"):format(name,count,sum/count,
            p(.5),p(.95),p(.99),p(1),collectgarbage("count")-before))
    end
    local function open(n)
        local list=t.batch(n)
        for i=31,n do
            if list[i]:section()=="rifle" then list[i]=t.obj(i,"tool") end
        end
        t.populate(list)
        t.show()
        local passes=0
        repeat a:Update(); passes=passes+1; assert(passes<200) until not a.sorter
        local s=a.inventory_tetris_state
        assert(s.live and not s.incomplete and #s.board.items==n)
        return s
    end
    local function rebuild(s)
        s.dirty=true
        a:Update()
        assert(s.live and not s.dirty and not s.partial)
    end
    t.callbacks.actor_on_first_update()
    print("PERF scenario samples mean_ms p50_ms p95_ms p99_ms max_ms retained_KiB")
    measure("open_close_120",40,function() open(120); t.hide() end)
    if arg[5]=="stress" then
        for i=1,1000 do
            open(120)
            t.check()
            t.hide()
        end
        print("PASS 1000 inventory open/check/close cycles")
    end
    local s=open(120)
    t.check()
    local function change()
        t.add(t.obj(2001,"bandage"))
        a:Update()
        assert(s.live and #s.board.items==121 and not s.partial)
        t.remove(2001)
        t.objs[2001]=nil
        a:Update()
        assert(s.live and #s.board.items==120 and not s.partial)
    end
    measure("add_remove_120",80,change)
    local shell=t.obj(2002,"it_case_ammo")
    t.add(shell); a:Update()
    local route=E.inventory_tetris_distribution
    local old,save,read=E.alife_object,E.se_save_var,E.se_load_var
    local stamp
    E.alife_object=function(id)
        if id==2002 then return {parent_id=0,section_name=shell.section} end
    end
    E.se_save_var=function(id,_,key,v) assert(id==2002); stamp=v end
    E.se_load_var=function(id) if id==2002 then return stamp end end
    measure("mark_pair_121",50,function()
        for _,mode in ipairs({"preferred","manual"}) do
            assert(route.assign(s,2002,"it_case_ammo",mode))
            a:Update()
            local ci=a.cell[a.indx_id[2002]]
            assert(s.live and not s.dirty and s.badges[ci].bg:IsShown()==(mode=="preferred"))
        end
    end)
    if view.reusable then
        local board=s.board
        assert(route.assign(s,2002,"it_case_ammo","preferred"))
        assert(s.route_refresh)
        t.add(t.obj(2001,"bandage"))
        a:Update()
        assert(s.board~=board and #s.board.items==122 and not s.route_refresh)
        t.remove(2001); t.objs[2001]=nil; a:Update()
    end
    E.alife_object,E.se_save_var,E.se_load_var=old,save,read
    t.remove(2002); t.objs[2002]=nil; a:Update()
    measure("repeat_120",100,function() rebuild(s) end)
    measure("grid_120",150,function() s.line_top=nil; view.lines(a,s) end)
    measure("snapshot_120x50",60,function()
        for i=1,50 do assert(select(2,E.inventory_tetris_inventory.snapshot())) end
    end)
    local reads=0
    local section=t.objs[1].section
    t.objs[1].section=function(...) reads=reads+1; return section(...) end
    rebuild(s)
    print("COUNT section reads for first item",reads)
    t.objs[1].section=section
    measure("idle_600",15,function() for i=1,600 do a:Update() end end)
    local set,scan=t.W.SetWndPos,t.actor.iterate_ruck
    local writes,scans=0,0
    t.W.SetWndPos=function(w,p) writes=writes+1; return set(w,p) end
    t.actor.iterate_ruck=function(...) scans=scans+1; return scan(...) end
    for i=1,600 do a:Update() end
    assert(scans==0 and writes==0)
    print("COUNT idle_600 positions",writes,"ruck",scans)
    writes,scans=0,0
    change()
    print("COUNT add_remove positions",writes,"ruck",scans)
    t.W.SetWndPos,t.actor.iterate_ruck=set,scan
    t.check()
    if view.reusable then
        local chosen
        for _,it in ipairs(s.board.items) do
            if view.reusable(s,it) then chosen=it break end
        end
        local ci=assert(chosen,"expected a plain cell").ci
        local record=s.native[ci]
        rebuild(s)
        assert(s.native[ci]==record,"lost the original undo record")
        for _,win in ipairs({ci.cell,ci.hl,ci.ico,ci.shadow}) do
            local x=win.x
            win.x=x+1
            rebuild(s)
            assert(s.native[ci]~=record and win.x==x,"missed external geometry change")
            record=s.native[ci]
        end
        ci.owc_3d_on=true
        assert(not view.reusable(s,chosen))
        ci.owc_3d_on=nil
        local function dividers()
            local lines={}
            for i,w in ipairs(s.lines) do
                if w:IsShown() then
                    lines[#lines+1]=table.concat({i,w.x,w.y,w.w,w.h,unpack(w.rgb)},",")
                end
            end
            return table.concat(lines,";")
        end
        local initial=dividers()
        assert(#initial>0)
        s.line_top=nil
        s.options.lines=false
        view.lines(a,s)
        assert(dividers()=="")
        s.options.lines=true
        view.lines(a,s)
        assert(dividers()==initial,"changed divider geometry or color after toggling")
        t.check()
    end
    t.hide()
    local layout=E.inventory_tetris_layout
    local items={}
    for i=1,1000 do
        items[i]={index=i,ids={i},w=i%11==0 and 5 or 1,h=i%11==0 and 2 or 1,
            sec="tool",protected=i%9==0}
    end
    local function arrange()
        local b=layout.arrange(items,18,9,{},0)
        assert(#b.excess>0)
    end
    measure("arrange_1000",80,arrange)
    collectgarbage("collect")
    collectgarbage("stop")
    local initial=collectgarbage("count")
    for i=1,10 do arrange() end
    print(("COUNT arrange KiB %.1f"):format((collectgarbage("count")-initial)/10))
    collectgarbage("restart")
    collectgarbage("collect")
    for _,n in ipairs({200,500,1000}) do
        s=open(n)
        assert(s.review and #s.review.drop>0)
        measure("overflow_"..n,30,function() rebuild(s) end)
        print("COUNT overflow",n,#s.review.drop)
        collectgarbage("collect")
        collectgarbage("stop")
        local base=collectgarbage("count")
        for i=1,3 do rebuild(s) end
        print(("COUNT rebuild %d KiB %.1f"):format(n,(collectgarbage("count")-base)/3))
        collectgarbage("restart")
        collectgarbage("collect")
        t.hide()
    end
    t.callbacks.load_state({})
    local world=dofile("tests/storage_world.lua")(E,t.actor,t.objs,{},function() end)
    world.online=true
    t.callbacks.actor_on_first_update()
    for i=1,100 do
        local r=store.reference("case",world:spawn(t.obj(3000+i,"it_case_parts")),true)
        for j=1,5 do world:spawn_loot(t.obj(10000+i*10+j,"tool"),world.boxes[r.box]) end
    end
    store.refresh(true)
    for _,r in store.records() do assert(r.count==5) end
    measure("storage_100",40,function() store.refresh(true) end)
    measure("release_lookup_100x500",80,function()
        for i=1,500 do assert(not store.releasing(i)) end
    end)
    measure("release_poll_100x500",50,function()
        for i=1,500 do t.advance(310); E.inventory_tetris_release.update() end
    end)
    measure("save_100",50,function() store.save({}) end)
    assert(#world.queue==0)
end
