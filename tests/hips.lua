-- Exercise the regular actor panel, case locks, the transfer journal,
-- stamped ALife identities and GAMMA's release marker together.
return function(t)
    local E,w,a,store=t.E,t.world,t.a,t.store
    local gear,access,layout=E.inventory_tetris_equipment,E.inventory_tetris_access,E.inventory_tetris_layout
    local hip=E.inventory_tetris_hip
    local upgraded=E.utils_item.has_upgrades
    E.utils_item.has_upgrades=function()return false end
    local old,kind,is_ammo=E.SYS_GetParam,E.IsItem,E.IsAmmo
    E.IsItem=function(k,sec) if kind then return kind(k,sec) end end
    E.IsAmmo=function(o) return o:section()=="ammo_9x18_fmj" or is_ammo(o) end
    local fmj="ammo_9x18_fmj"
    E.SYS_GetParam=function(t,sec,k,def)
        if sec==fmj then
            if k=="class" then return "AMMO_S" end
            if k=="inv_grid_width" then return 2 end
        end
        return old(t,sec,k,def)
    end
    local o=t.objs
    for id,n in pairs({[819]=15,[820]=3,[824]=30}) do o[id].ammo_get_count=function()return n end end
    t.body:transfer_item(o[813],t.actor)
    w:flush()
    local function state() return a.inventory_tetris_state end
    local function aim()
        local u=assert(state().targets.hip)
        a:Scroll_SetPos(0,true)
        t.cursor(false,a.st.ox+u.x+3,a.st.oy+u.y+4)
        assert(E.inventory_tetris_slots.target(a,state())=="hip")
    end
    local function reload()
        t.hide();local save=t.reload();t.frame();t.settle();t.open()
        assert(not store.blocked() and not t.tx.busy())
        return save
    end
    local function fit(id)
        if id then
            local it=assert(t.lookup(id),id)
            t.start(it.x,it.y,false)
        end
        aim()
        if id then t.key(1,false) else t.key(2,true);t.key(2,false) end
        t.settle()
        assert(state().targets.hip.object==id,"expected hip shell "..tostring(id))
    end
    local function move(id,x,y,ok)
        local it=assert(t.lookup(id))
        t.start(it.x,it.y,layout.location(it))
        t.release(x,y,ok,"hip")
        t.settle()
        if ok then assert(t.lookup(id).hip and t.lookup(id).x==x) end
    end
    a.stack,a.priler_stacking=true,true
    if t.field_cycle then
        dofile("tests/field_cycle.lua")(t,fit,move,reload)
        a.priler_stacking=nil
        E.utils_item.has_upgrades=upgraded
        E.SYS_GetParam,E.IsItem,E.IsAmmo=old,kind,is_ammo
        return
    end
    if arg[4]=="backpacks" then
        for i=1,4 do dofile("tests/backpack_finds.lua")(t,tonumber(arg[6])%2==1,813+i,"hip",2*i+1,6) end
    end
    t.open()
    local total=t.mass()
    local function audit()
        assert(math.abs(t.mass()-total)<.0001,t.mass().." vs "..total)
        local lines,n=E.inventory_tetris_diagnostics.report()
        assert(n==0,table.concat(lines,"\n"))
        for _,r in store.records() do assert(store.intact(r)) end
        assert(not next(w.queue))
        assert(table.concat(t.mb.get_data(813).loaded,",")=="ammo,other_ammo,ammo")
    end
    for i,cap in ipairs({6,4,8,8,6}) do
        fit(813+i)
        local s=state()
        assert(s.board.hip.capacity==cap and s.panes.hip.dx==s.panes[false].dx)
        assert(not gear.rig_id() and not t.lookup(813+i) and gear.equipped(813+i))
        assert(not E.inventory_tetris_crafting.eligible(813+i,o[813+i]:section(),t.actor:id()))
        move(813,1,1,false)
        move(800,1,1,false)
        audit()
    end
    assert(not t.carried[813] and not access.ready_mag(o[813]))
    move(821,3,1,true)
    assert(access.accessible(o[821]) and not access.in_rig(o[821]))
    assert(store.toggle_lock(t.lookup(821)))
    fit(814)
    assert(store.count(818)==1 and store.pinned(821) and not access.accessible(o[821]))
    assert(not E.inventory_tetris_crafting.eligible(818,o[818]:section(),t.actor:id()))
    move(822,3,2,true)
    move(819,1,1,true)
    local stack=assert(t.lookup(819))
    assert(E.inventory_tetris_cases.rounds(stack,o)==48 and #stack.ids==3)
    assert(access.find(fmj,true) and not access.in_rig(o[819]) and not access.mag_origin(819))
    assert(math.abs(hip.weight(gear.hip_key())-.64)<.0001)
    aim()
    t.frame(E.inventory_tetris_profiles.tooltip_config().delay_ms+1)
    local tip=assert(state().tip and state().tip.data)
    assert(state().tip_visible and tip.capacity==6 and tip.used==3 and math.abs(tip.weight-.64)<.0001)
    local id=stack.ids[1]
    t.key(9,true);t.start(1,1,"hip");t.release(1,2,true,"hip");t.key(9,false);t.settle()
    assert(#t.lookup(id).ids==1 and t.lookup(id).y==2)
    local policy=E.inventory_tetris_profiles.hip("it_case_hip")
    local limit=policy.max_weight
    policy.max_weight=.65
    move(823,3,1,false)
    local more={sec=fmj,w=2,h=1}
    local extra={section=function()return fmj end,weight=function()return .02 end,
        id=function()return 888 end,condition=function()return 1 end}
    local pass,why=hip.allows(more,{888},1,1,false,gear.hip_key(),{[888]=extra})
    assert(not pass and why:find("weight limit"))
    extra.weight=function()return .01 end
    assert(hip.allows(more,{888},1,1,false,gear.hip_key(),{[888]=extra}))
    policy.max_weight=limit
    local get=t.mb.get_data
    t.mb.get_data=function(n)
        if n==823 then return {section="bandage",loaded={}} end
        return get(n)
    end
    move(823,3,1,false)
    t.mb.get_data=get
    local saved=reload()
    assert(saved.inventory_tetris.hip.id==814 and t.lookup(id).y==2 and #t.lookup(id).ids==1)
    local stamp=gear.hip_key()
    assert(t.lookup(id).hip==stamp)
    audit()
    print("PASS four hip pouch models, real mouse drops, ammo split, limits, magazine exclusion, locks and save/load")
    local function original()
        assert(gear.hip_key()==stamp and gear.hip():id()==814)
        assert(not store.record(814) and store.record(818).items[821] and store.pinned(821))
        for _,i in ipairs({819,820,824,822}) do assert(o[i]:parent()==t.actor and t.lookup(i).hip==stamp) end
        assert(t.lookup(id).y==2)
        audit()
    end
    assert(hip.change(a,state(),o[818]))
    assert(reload().inventory_tetris_storage.job.phase=="prepare")
    original()
    assert(hip.change(a,state(),o[818]))
    t.frame()
    assert(#w.queue==4)
    w:deliver()
    assert(reload().inventory_tetris_storage.job.phase=="store")
    original()
    assert(hip.change(a,state(),o[818]))
    t.frame();w:flush();t.frame()
    assert(#w.queue==1 and w.queue[1].item==o[821])
    w:flush()
    assert(reload().inventory_tetris_storage.job.phase=="retrieve")
    original()
    fit(818)
    assert(store.count(814)==4 and t.lookup(821).hip and store.pinned(821))
    assert(not access.find(fmj,true) and not access.accessible(o[822]))
    reload()
    assert(store.count(814)==4 and o[821]:parent()==t.actor and store.pinned(821))
    audit()
    print("PASS loaded same-model swap, save at prepare, partly delivered store and retrieve, exact receipt rollback")
    -- Deploy the stowed copy and keep the worn copy and its locked child.
    t.hide()
    local key=gear.hip_key()
    E.se_save_var(818,nil,"inventory_tetris_mount_key",nil)
    t.fire("actor_on_item_use",t.qr)
    assert(not t.tx.busy() and not t.marker() and not next(w.queue) and t.slots[13])
    E.se_save_var(818,nil,"inventory_tetris_mount_key",key)
    t.fire("actor_on_item_use",t.qr);t.settle()
    local public=w.boxes[assert(t.marker())]
    assert(public.children[814]==o[814] and not public.children[818] and not public.children[821])
    assert(o[821]:parent()==t.actor and access.accessible(o[821]) and store.count(814)==4)
    t.reload();t.frame()
    assert(not t.slots[13] and not gear.rig() and access.source(o[821])=="hip")
    for _,obj in pairs(public.children) do public:transfer_item(obj,t.actor) end
    w:flush();t.frame(550);t.settle()
    assert(not t.marker() and gear.hip_key()==key and t.slots[13]==t.pack and store.pinned(821))
    t.open();audit()
    fit(814)
    assert(access.accessible(o[822]) and t.lookup(id).y==2)
    fit(nil)
    assert(store.count(814)==4 and not access.accessible(o[822]))
    reload();audit()
    print("PASS Quick Release stale stamp veto, worn hip retained, stowed twin reclaimed, original ammo IDs and lock")
    -- Force an alpha.1 case with a locked item outside the new six cells.
    local r=assert(store.record(818))
    r.hip_version=nil
    r.items[821].x,r.items[821].y=5,3
    reload()
    assert(not hip.accepts(o[818]))
    fit(815)
    local v=t.popup(o[818])
    assert(v.board.capacity==15 and v.board.cells[3][5].ids[1]==821)
    assert(not t.storage.accepts_item(v,t.lookup(823)))
    assert(t.storage.transfer(a,state(),v,v.board.cells[3][5],false,3,1,false,"hip"))
    t.settle()
    assert(t.lookup(821).hip and store.pinned(821))
    E.inventory_tetris_window.close(state())
    local cfg=E.inventory_tetris_profiles.hip_config()
    cfg.allow_loaded_swaps=false
    assert(not hip.change(a,state(),o[818]) and gear.hip():id()==815)
    cfg.allow_loaded_swaps=true
    fit(818)
    assert(state().board.hip.capacity==6 and store.count(815)==1)
    move(823,3,1,true)
    local b=state().board
    local cells=b.cells
    b.cells={}
    for y=1,b.rows do
        b.cells[y]={}
        for x=1,b.cols do b.cells[y][x]={} end
    end
    assert(not hip.change(a,state(),nil) and not t.tx.busy() and gear.hip():id()==818)
    b.cells=cells
    fit(nil)
    reload();audit()
    assert(store.record(818).hip_version==1 and store.record(818).items[823])
    print("PASS 15-cell pouch withdrawal to hip, conversion, disabled loaded swaps and full backpack veto")
    local pack=t.popup(o[803])
    assert(t.storage.transfer(a,state(),pack,t.lookup(814),true,1,1,false,false))
    t.settle()
    reload();audit()
    assert(store.record(803).items[814] and store.count(814)==4 and store.count(815)==1)
    assert(not access.find(fmj,true) and not access.accessible(o[822]))
    print("PASS loaded hip spare nested in a stowed backpack after reload")
    fit(817)
    t.loot(t.stash)
    local taken=t.drag(804)
    t.hover(1,1,"hip")
    assert(state().last_preview.ok and state().panes.hip.dx==state().panes[false].dx)
    t.key(1,false)
    assert(#w.queue==1 and w.queue[1].item==o[taken])
    w:flush();t.refresh();t.settle()
    assert(t.lookup(taken).hip and access.source(o[taken])=="hip")
    t.hide();t.open()
    assert(gear.wear(o[802]))
    reload()
    local rig=state().board.rig
    local reserved={}
    for y=1,rig.rows do
        reserved[y]={}
        for x=1,rig.cols do reserved[y][x]=true end
    end
    assert(access.mag_position(o[813],nil,true))
    local pos,why=access.mag_position(o[813],nil,true,reserved)
    assert(not pos and why=="full" and state().board.hip.used==1)
    assert(not t.carried[813] and access.source(o[taken])=="hip")
    aim();t.key(1,true)
    local d=assert(state().take)
    local x,y=layout.vacancy(state().board,d.item,false,false)
    t.hover(x+d.dx,y+d.dy,false)
    assert(state().last_preview.ok and state().last_preview.x==x and state().last_preview.y==y)
    t.key(1,false);t.settle()
    assert(not gear.hip() and t.lookup(817).x==x and t.lookup(817).y==y)
    assert(store.record(817).items[taken] and not access.accessible(o[taken]))
    print("PASS stash to hip, rig-only ejection space, exact drag landing with real cargo")
    t.hide()
    a.priler_stacking=nil
    E.utils_item.has_upgrades=upgraded
    E.SYS_GetParam,E.IsItem,E.IsAmmo=old,kind,is_ammo
end
