-- Real dialog keyboard routing, including presses with no native cell.
return function(t)
    local E,a,key,hover=t.E,t.a,t.key,t.hover
    local config=t.trade.config
    local bind="inventory_tetris/keys/key_select"
    local enabled="inventory_tetris/menus/multi_select"
    local function seed(rig)
        local data={}
        t.fire("save_state",data)
        local p={version=4,cols=18,rig_rows=3,worn={id=802,sec=t.objs[802]:section()},items={}}
        data.inventory_tetris=p
        for i,id in ipairs({816,817,818,814,815}) do
            p.items[id]={sec=t.objs[id]:section(),x=math.min(i,4),y=1,w=1,h=1,manual=true,rig=rig}
        end
        p.items[800]={sec=t.objs[800]:section(),x=1,y=2,w=2,h=2,manual=true}
        t.fire("load_state",data)
        t.fire("actor_on_first_update")
        t.open()
    end
    seed(false)
    local s=a.inventory_tetris_state
    local function drag(x,y,u,v,where,to)
        hover(x,y,where)
        key(1,true)
        assert(s.select_drag and not (s.drag or a.hold.idx or t.gui.item_in_hold))
        if to==nil then to=where end
        hover(u,v,to)
        key(1,false)
        assert(not (s.select_drag or s.drag or a.hold.idx or t.gui.item_in_hold or t.tx.busy()))
        assert(#t.world.queue==0)
    end
    local function toggle(x,y,k)
        hover(x,y,false)
        key(k or 26,true);key(1,true);key(1,false);key(k or 26,false)
    end
    local function cancel()
        key(E.DIK_keys.DIK_ESCAPE,true);key(E.DIK_keys.DIK_ESCAPE,false)
        assert(not s.selection and t.gui.open)
    end
    local function columns(...)
        for i,x in ipairs({...}) do
            assert(t.lookup(({816,817,818,814,815})[i]).x==x)
        end
    end
    local function chosen(...)
        local expected={}
        for _,id in ipairs({...}) do expected[t.lookup(id)]=true end
        for it in pairs(assert(s.selection).chosen) do
            assert(expected[it],it.ids[1])
            expected[it]=nil
        end
        assert(not next(expected) and s.selection_tiles[1].shown)
    end
    assert(s.controls.key_select==26 and t.lookup(800).y==2 and #t.lookup(814).ids==2)
    columns(1,2,3,4,4)
    -- Reverse selection excludes the partially enclosed medical case and locked stack.
    assert(t.store.toggle_lock(t.lookup(817)))
    drag(5,2,1,1,false)
    chosen(816,818,814)
    toggle(3,1);chosen(816,814)
    toggle(3,1);chosen(816,818,814)
    hover(1,1,false);key(1,true);hover(2,1,false)
    assert(s.selection_tiles[1].rgb[2]==231) -- red on locked collision
    key(1,false)
    columns(1,2,3,4,4)
    chosen(816,818,814)
    assert(not t.store.toggle_lock(t.lookup(817)))
    toggle(2,1);chosen(816,817,818,814)
    drag(2,1,2,1,false,true)
    assert(not s.selection and t.lookup(816).rig and t.lookup(815).rig)
    assert(s.board.rig.count==4 and s.board.rig.used==4 and s.board.count==1)
    key(26,true);drag(1,1,4,1,true);key(26,false)
    drag(2,1,2,1,true,false)
    assert(not t.lookup(816).rig and s.board.rig.used==0 and s.board.count==5)
    drag(5,2,1,1,false)
    chosen(816,817,818,814)
    columns(1,2,3,4,4)
    drag(2,1,3,1,false) -- overlapping slide
    columns(2,3,4,5,5)
    assert(not s.selection and not s.selection_tiles[1].shown)
    t.hide()
    local saved=t.reload().inventory_tetris
    assert(saved.version==4 and saved.items[814].manual and saved.items[815].x==5)
    t.open()
    columns(2,3,4,5,5)
    -- Start over an item, then grab the lower right cell of the case.
    key(26,true);drag(1,2,2,3,false);key(26,false)
    chosen(800)
    drag(2,3,6,3,false) -- crosses the A/B seam
    assert(t.lookup(800).x==1)
    drag(2,3,18,3,false)
    assert(t.lookup(800).x==17 and t.lookup(800).y==2)
    toggle(2,1);toggle(3,1)
    hover(2,1,false);key(1,true);hover(2,4,false)
    assert(s.select_drag and s.selection_tiles[1].rgb[3]==208)
    key(E.DIK_keys.DIK_R,true);key(E.DIK_keys.DIK_R,false)
    assert(s.select_drag and not s.r_down)
    cancel();key(1,false)
    assert(t.lookup(816).y==1 and not a.hold.idx)
    toggle(2,1);toggle(3,1)
    hover(2,1,false);key(1,true);hover(2,4,false)
    -- A replacement with the same ID and section must invalidate the entire move.
    local old=t.objs[817]
    t.obj(817,old:section())
    key(1,false)
    t.objs[817]=old
    assert(not s.selection and t.lookup(816).y==1 and t.lookup(817).y==1)
    toggle(2,1);toggle(5,1)
    hover(2,1,false);key(1,true);hover(2,4,false)
    local stack=t.lookup(814)
    local child=stack.ids[2]
    local member=stack.ci.childs[child]
    stack.ci.childs[child]=nil
    key(1,false)
    stack.ci.childs[child]=member
    assert(not s.selection and t.lookup(816).y==1 and stack.y==1)
    toggle(2,1)
    hover(2,1,false);key(1,true);s.dirty=true;t.frame();key(1,false)
    assert(not s.selection and not s.select_drag and not s.cancelled_key)
    toggle(2,1)
    drag(5,4,5,4,false)
    assert(not s.selection)
    local old=t.gui.possible_kind
    t.gui.possible_kind={s_all=false}
    key(26,true);key(1,true)
    assert(not s.select_drag and not s.select_down)
    key(1,false);key(26,false)
    t.gui.possible_kind=old
    t.hide()
    config[bind]=199
    seed(true)
    assert(s.controls.key_select==199)
    key(199,true);drag(1,1,4,1,true);key(199,false)
    chosen(816,817,818,814)
    drag(3,1,3,2,true)
    assert(t.lookup(816).rig and t.lookup(816).y==2 and t.lookup(815).y==2)
    t.hide()
    config[enabled]=false
    t.open()
    assert(not s.controls.multi_select and s.controls.key_select==0)
    hover(5,5,false);key(1,true);key(1,false)
    assert(not s.select_drag and not s.selection)
    t.hide()
    config[bind],config[enabled]=26,true
    t.loot(t.stash)
    drag(5,2,1,2,true);chosen(816,817,818,814)
    hover(1,2,true);key(1,true);t.cursor(true,20,20);key(E.DIK_keys.DIK_ESCAPE,true);key(E.DIK_keys.DIK_ESCAPE,false);key(1,false)
    assert(not t.tx.busy() and #t.world.queue==0 and t.lookup(816).rig and t.lookup(816).y==2)
    t.hide()
    assert(not s.selection and not s.selection_tiles[1].shown)
    print("PASS multi-selection, locks, cell overlap, seams, grip, stack IDs, stale drag, rig, loot, keys and reload")
end
