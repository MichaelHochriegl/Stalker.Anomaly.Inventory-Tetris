return function(t)
    local E,a,key,store=t.E,t.a,t.key,t.store
    local cfg=E.inventory_tetris_profiles.sort_config()
    local function state() return a.inventory_tetris_state end
    local function position(it)
        return table.concat({it.x,it.y,tostring(it.rotated)},"/")
    end
    local function sort(k)
        key(k,true);key(14,true);key(14,true);key(14,false);key(k,false)
        t.frame()
        assert(state().live and not state().sort_down and not state().drag)
        assert(not t.tx.busy() and #t.world.queue==0)
    end
    local function aim(id)
        local it=t.lookup(id)
        t.hover(it.x,it.y,E.inventory_tetris_layout.location(it))
        return it
    end
    t.open()
    local fixed=position(aim(822))
    key(8,true);key(56,true);key(1,true);key(1,false);key(56,false);key(8,false);t.frame()
    assert(store.pinned(822))
    local first=position(aim(800))
    cfg.backpack=false
    sort(56)
    assert(position(t.lookup(800))==first)
    cfg.backpack=true
    local p=state().panes[false]
    local x,y=a.st.ox+assert(p.sort_x)+1,a.st.oy+p.y+7
    t.cursor(false,x,y)
    key(1,true)
    assert(state().sort_press)
    t.cursor(false,x,y+20)
    key(1,false)
    assert(not state().sort_press and position(t.lookup(800))==first)
    t.cursor(false,x,y)
    key(1,true);key(1,false);t.frame()
    assert(not state().sort_press and position(aim(822))==fixed)
    assert(position(t.lookup(800))~=first,"player sort failed")
    local sorted=position(aim(800))
    sort(184)
    assert(position(aim(800))==sorted)
    t.hide();t.reload();t.open()
    assert(position(aim(822))==fixed and position(aim(800))==sorted)
    local v=t.popup(t.objs[803])
    local function put(id,x,y)
        assert(t.storage.transfer(a,state(),v,t.lookup(id),true,x,y,false,false))
        t.settle()
    end
    put(822,4,2)
    put(800,7,2)
    local r=store.record(803)
    local anchor=position(r.items[822])
    local original=position(r.items[800])
    assert(store.guarded(803,"repack"))
    t.point(1,1)
    cfg.containers=false
    sort(56)
    assert(position(r.items[800])==original)
    cfg.containers=true
    cfg.sort_modifier=1
    sort(56)
    assert(position(r.items[800])==original)
    sort(9)
    cfg.sort_modifier=4
    local after=position(r.items[800])
    assert(after~=original and position(r.items[822])==anchor and store.pinned(822))
    local w=state().window
    assert(w.board==v.board and w.sort_w)
    t.cursor(false,w.x+10,w.y+w.height-15)
    key(1,true)
    assert(state().sort_press.window==w)
    key(1,false)
    assert(not state().sort_press and position(r.items[800])==after)
    t.hide();t.reload();t.open()
    r=store.record(803)
    assert(position(r.items[822])==anchor and position(r.items[800])==after and store.pinned(822))
    local parent=position(aim(803))
    sort(56)
    assert(position(t.lookup(803))==parent)
    t.hide()
    print("PASS smart sort buttons, remapping, held keys, player and nested locks, save/load and no journal transfers")
end
