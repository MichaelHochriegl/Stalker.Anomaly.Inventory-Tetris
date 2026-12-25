return function(t)
    local E,a,key,world,store=t.E,t.a,t.key,t.world,t.store
    local cfg=E.inventory_tetris_profiles.tooltip_config()
    local function state() return a.inventory_tetris_state end
    local function aim(id)
        local it=t.lookup(id)
        t.hover(it.x,it.y,E.inventory_tetris_layout.location(it))
    end
    local function absent()
        local s=state()
        assert(s.live and not s.tooltip_failed and not s.tip_visible and not (s.tip_panel and s.tip_panel.ui.root:IsShown()))
    end
    local function read(id)
        t.frame(cfg.delay_ms+1)
        local s=state()
        assert(s.live and not s.tooltip_failed and s.tip and s.tip.id==id and s.tip_visible,"preview missing "..id)
        local p=s.tip_panel.ui.root
        assert(p:IsShown() and p.x>=4 and p.y>=4 and p.x+p.w<=1020.01 and p.y+p.h<=764.01)
        local cursor=E.GetCursorPosition()
        assert(cursor.x<p.x or cursor.x>p.x+p.w or cursor.y<p.y or cursor.y>p.y+p.h)
        assert(not t.tx.busy() and #world.queue==0)
        return s.tip.data
    end
    t.open()
    local serial=world.serial
    aim(800)
    t.frame(cfg.delay_ms-1)
    absent()
    local empty=read(800)
    assert(empty.used==0 and empty.capacity==20 and empty.limit==10 and #empty.rows==0)
    assert(not store.record(800) and not state().window and not world.tags[800] and world.serial==serial)
    local old_info=t.gui.item_info
    local panel=state().tip_panel.ui.root
    local x,y=panel.x,panel.y
    t.gui.item_info={dialog={IsShown=function()return true end,GetAbsoluteRect=function(_,r)
        r.x1,r.y1,r.x2,r.y2=x,y,x+panel.w,y+panel.h
    end}}
    t.frame()
    assert(panel.x~=x or panel.y~=y)
    t.gui.item_info=old_info
    aim(822)
    absent()
    aim(800)
    cfg.enabled=false
    t.frame(500);absent()
    cfg.enabled=true
    local slot=state().targets.bag
    a:Scroll_SetPos(math.max(0,slot.y-12),true)
    t.cursor(false,a.st.ox+slot.x+4,a.st.oy+slot.y+4)
    local worn=read(t.slots[13]:id())
    assert(worn.used==state().board.used and worn.capacity==state().board.capacity)
    assert(#worn.rows>cfg.max_rows and state().tip_panel.ui.pools.icon.n==cfg.max_rows)
    cfg.show_icons,cfg.show_contents=false,false
    t.frame(cfg.refresh_ms)
    assert(state().tip_panel.ui.pools.icon.n==0 and state().tip_panel.height==86)
    cfg.show_icons,cfg.show_contents=true,true
    cfg.equipped=false
    t.frame();absent()
    cfg.equipped=true

    local v=t.popup(t.objs[816])
    local ammo=t.lookup(817)
    local n=#ammo.ids
    assert(n>=2)
    t.objs[817].ammo_get_count=function() return 3 end
    assert(t.storage.transfer(a,state(),v,ammo,true,3,2,false,false))
    t.settle()
    E.inventory_tetris_window.close(state())
    aim(816)
    local data=read(816)
    local total="x"..(3+30*(n-1))
    assert(data.rows[1].quantity==total and data.limit==10 and data.used==1)
    assert(math.abs(data.weight-.2*n)<.001)
    local r=store.record(816)
    -- Hover must leave offline boxes offline, even when the player is
    -- still aiming at an earlier online result.
    local old,box,tag=world.woke,t.objs[r.box],world.tags[r.box]
    t.objs[r.box]=nil
    t.frame(cfg.refresh_ms+1)
    local cached=assert(state().tip.data)
    assert(cached.saved and cached.used==1 and cached.rows[1].quantity=="?")
    assert(world.woke==old and not t.objs[r.box] and not state().window)
    t.objs[r.box]=box
    world.tags[r.box]=nil
    t.frame(cfg.refresh_ms+1);absent()
    world.tags[r.box]=tag
    aim(816)
    assert(read(816).rows[1].quantity==total)
    assert(r.items[817].x==3 and r.items[817].y==2)
    -- The button and key added in alpha.8 still work through the preview.
    key(56,true);key(14,true);key(14,false);key(56,false)
    t.frame()
    aim(816)
    assert(read(816).rows[1].quantity==total)
    local bag=t.popup(t.objs[803])
    assert(not t.storage.transfer(a,state(),bag,t.lookup(816),true,5,2,false,false))
    assert(not t.tx.busy() and store.record(816)==r)
    assert(t.storage.transfer(a,state(),bag,t.lookup(816),true,6,2,false,false))
    a:Update()
    absent()
    t.settle()
    t.point(6,2)
    local nested=read(816)
    assert(nested.rows[1].quantity==total and #state().windows==1 and state().window.view==bag)
    cfg.nested=false;t.frame();absent()
    cfg.nested=true
    E.inventory_tetris_window.close(state())
    t.hide();assert(not state().tip and not state().tip_panel.ui.root:IsShown());t.reload();t.open()
    aim(803)
    local parent=read(803)
    assert(#parent.rows==1 and parent.rows[1].sec=="it_case_ammo" and parent.rows[1].quantity=="x1")
    assert(math.abs(parent.weight-(.2+.2*n))<.001)
    t.hide()
    local sec=t.objs[803]:section()
    assert(store.apply_label(store.edit_label(803,sec),"Stalker",4))
    t.actor:transfer_item(t.objs[803],t.body)
    world:flush()
    t.loot(t.body)
    local panel=t.gui.CC.npc_bag
    panel:Update();t.frame(300);panel:Update()
    local ci=panel.cell[panel.indx_id[803]]
    t.cursor(true,panel.st.ox+ci.cell.x+4,panel.st.oy+ci.cell.y+4)
    panel:Update()
    t.frame()
    local corpse=read(803)
    assert(corpse.rows[1].sec=="it_case_ammo" and t.body.children[803])
    assert(corpse.label.name=="Stalker" and not t.gui:IT_CanLabel(t.objs[803],"npc_bag"))
    local tag=assert(panel.it_scale.identifiers[ci])
    assert(tag.strip.shown and (tag.bg.shown or not panel.it_scale.loot_marks[ci].text))
    t.hidden(803);panel:Update();t.frame();absent()
    assert(not tag.strip.shown and not tag.bg.shown)
    t.hidden(nil);panel:Update();cfg.external=false;t.frame(600);absent()
    assert(tag.strip.shown and (tag.bg.shown or not panel.it_scale.loot_marks[ci].text))
    cfg.external=true
    t.hide()
    assert(not tag.strip.shown and not tag.bg.shown)
    -- An incompatible icon provider must not break dragging or sorting.
    t.open()
    local paint=E.inventory_tetris_window.tooltip_panel
    E.inventory_tetris_window.tooltip_panel=function() error("injected preview skin fault") end
    aim(800)
    t.frame(cfg.delay_ms+1)
    E.inventory_tetris_window.tooltip_panel=paint
    assert(state().live and state().tooltip_failed and not state().tip_visible)
    key(56,true);key(14,true);key(14,false);key(56,false)
    aim(800)
    assert(state().live and not state().sort_down)
    t.hide();t.open()
    aim(800)
    assert(read(800).used==0)
    t.hide()
    print("PASS container previews, dwell, equipped pack, rounds, offline and stale identity, sorting, nested reload and body search")
end
