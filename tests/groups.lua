-- Milestone 2. Run against the installed dialog including actual Priler
-- toggle logic and simulated owner handles, private boxes and save events.
return function(t)
    local E,a,key,hover,mb=t.E,t.a,t.key,t.hover,t.mb
    local function select(x,y,u,v,where)
        key(26,true);hover(x,y,where);key(1,true);hover(u,v,where);key(1,false);key(26,false)
        assert(a.inventory_tetris_state.selection)
    end
    local function move(x,y,where,u,v,to,accepted)
        hover(x,y,where);key(1,true);hover(u,v,to)
        assert(a.inventory_tetris_state.select_drag)
        key(1,false)
        assert((a.inventory_tetris_state.selection==nil)==accepted)
        assert(not t.tx.busy() and #t.world.queue==0)
    end
    local function cancel()
        key(E.DIK_keys.DIK_ESCAPE,true);key(E.DIK_keys.DIK_ESCAPE,false)
        assert(not a.inventory_tetris_state.selection)
    end
    local reader,toggle=mb.get_data,mb.toggle_carried_mag
    local p={version=4,cols=18,rig_rows=3,worn={id=802,sec=t.objs[802]:section()},items={}}
    for i,id in ipairs({816,817,819,820,814,815,821,803}) do
        p.items[id]={sec=t.objs[id]:section(),x=math.min(i,5),y=i>6 and 2 or 1,w=1,h=1,manual=true}
    end
    for id=819,820 do mb.mags_storage[id]={section="mag",loaded={"ammo","other_ammo","ammo"},is_weapon=false} end
    mb.get_data=function(id) return mb.mags_storage[id] or reader(id) end
    t.fire("load_state",{inventory_tetris=p})
    t.fire("actor_on_first_update")
    t.open()
    local s=a.inventory_tetris_state
    assert(s.board.pockets.cols>=2)
    select(1,1,2,1,false)
    move(1,1,false,1,1,"pocket",true)
    assert(s.board.pockets.count==2 and t.lookup(817).pocket)
    select(1,1,2,1,"pocket")
    hover(2,1,"pocket");key(1,true);hover(2,2,true)
    local flags={}
    assert(E.inventory_tetris.consume_rotation(19,flags) and flags.ret_value==false)
    key(19,true);key(19,true)
    assert(s.select_drag.turns==1)
    E.inventory_tetris.release_rotation();key(19,false);key(1,false)
    assert(not s.selection and t.lookup(816).rig and t.lookup(816).x==2 and t.lookup(816).y==1)
    assert(t.lookup(817).y==2 and not t.lookup(817).pocket and s.board.pockets.count==0)

    -- The second toggle may refuse or even fail after changing its flag.
    local calls=0
    mb.toggle_carried_mag=function(id)
        calls=calls+1
        if calls==2 then return false end
        return toggle(id)
    end
    select(3,1,4,1,false)
    move(3,1,false,1,1,"pocket",false)
    assert(calls==0)
    move(3,1,false,4,1,true,false)
    assert(calls==3 and not mb.is_carried_mag(819) and not mb.is_carried_mag(820))
    assert(not t.lookup(819).rig and not t.lookup(820).rig and s.board.rig.count==2)
    calls=0
    mb.toggle_carried_mag=function(id)
        calls=calls+1
        toggle(id)
        if calls==2 then error("injected magazine failure") end
    end
    move(3,1,false,4,1,true,false)
    assert(calls==4 and not mb.is_carried_mag(819) and not mb.is_carried_mag(820))
    mb.toggle_carried_mag=toggle
    move(3,1,false,4,1,true,true)
    assert(mb.is_carried_mag(819) and mb.is_carried_mag(820) and t.lookup(819).rig and t.lookup(820).rig)
    select(4,1,5,1,true)
    move(4,1,true,3,1,false,true)
    assert(not mb.is_carried_mag(819) and not mb.is_carried_mag(820))
    assert(table.concat(mb.get_data(819).loaded,",")=="ammo,other_ammo,ammo")

    assert(E.inventory_tetris_hip.change(a,s,t.objs[821]))
    t.settle()
    assert(s.hip_key)
    select(2,1,2,2,true)
    hover(2,1,true);key(1,true);hover(1,1,"hip");key(19,true);key(19,false);hover(2,1,"hip")
    key(1,false)
    assert(s.selection and t.lookup(816).rig and s.board.hip.count==0)
    cancel()
    local original=t.objs[817].weight
    t.objs[817].weight=function() return .5 end
    select(2,1,2,2,true)
    hover(2,1,true);key(1,true);hover(2,1,"hip");key(19,true);key(19,false)
    assert(s.selection_tiles[1].rgb[3]==208)
    t.objs[817].weight=original
    key(1,false)
    assert(s.selection and s.board.hip.used==0)
    t.objs[817].weight=function() return .5 end
    hover(2,1,true);key(1,true);hover(2,1,"hip");key(19,true);key(19,false);key(1,false)
    assert(not s.selection and s.board.hip.count==2 and t.lookup(816).hip==s.hip_key)
    select(1,1,2,1,"hip")
    move(1,1,"hip",1,1,false,true)
    assert(s.board.hip.count==0 and not t.lookup(817).hip)
    t.objs[817].weight=original

    -- Hold the mouse at either edge of a short viewport. A step must
    -- use the real scroll position and Escape must swallow the mouse-up.
    local previous=a.scroll.h
    a.scroll.h=160;t.frame()
    assert(s.height>s.viewport)
    a:Scroll_SetPos(0,true)
    hover(3,1,true);key(1,true)
    local f=E.inventory_tetris_profiles.field()
    local x=a.scroll.ox+a.scroll.w/2
    local bottom=a.scroll.oy+a.scroll.h-1
    t.cursor(false,x,bottom)
    local before=a.scroll_pos
    t.frame(f.selection_delay-1)
    assert(a.scroll_pos==before)
    t.frame(2)
    assert(a.scroll_pos>before)
    local after=a.scroll_pos
    t.cursor(false,x,a.scroll.oy+1)
    t.frame(f.selection_delay+1)
    assert(a.scroll_pos<after)
    cancel();key(1,false)
    local speed=f.selection_scroll
    f.selection_scroll=0
    hover(3,1,true);key(1,true);t.cursor(false,x,bottom)
    before=a.scroll_pos
    t.frame(1000)
    assert(a.scroll_pos==before)
    cancel();key(1,false)
    f.selection_scroll=speed
    a.scroll.h=previous;t.frame()

    local v=t.popup(t.objs[803])
    for i,id in ipairs({816,817}) do
        assert(t.storage.transfer(a,s,v,t.lookup(id),true,i,1,false,false))
        t.settle()
    end
    local r=assert(t.store.record(803))
    local function box(x,y,u,v)
        t.point(x,y);key(1,true);assert(s.select_drag and not s.window.drag)
        t.point(u,v);key(1,false)
    end
    box(3,2,1,1)
    assert(s.selection and s.selection.window==s.window and s.active_selection[1].shown)
    t.point(1,1);key(1,true);cancel();key(1,false)
    assert(s.window and s.window.view==v and not s.active_selection and not s.capture)
    box(3,2,1,1)
    box(1,1,5,3)
    assert(not s.selection and r.items[816].x==5 and r.items[817].x==6)
    assert(t.objs[816]:parent():id()==r.box and not t.tx.busy() and #t.world.queue==0)
    box(4,2,6,3)
    s.window.x=730
    t.point(5,3);key(1,true);hover(3,1,false);key(1,false)
    assert(s.selection and r.items[816].x==5)
    t.point(5,3);key(1,true);t.point(6,4)
    local other=r.items[817]
    other.x=8
    key(1,false)
    assert(not s.selection and r.items[816].x==5 and other.x==8)
    other.x=6
    box(4,2,6,3)
    t.point(6,3);key(1,true);t.point(6,4)
    key(19,true);key(19,false);key(1,false)
    assert(r.items[816].x==6 and r.items[816].y==3 and r.items[817].x==6 and r.items[817].y==4)
    t.hide();t.reload();t.open()
    r=t.store.record(803)
    assert(r.items[816].x==6 and r.items[817].y==4 and r.items[816].manual)
    t.hide()
    mb.get_data=reader
    for id=819,820 do mb.mags_storage[id]=nil end
    print("PASS multi-selection cross-grid rotation, pockets, hip aggregate and recheck, magazine rollback, window identity and reload")
end
