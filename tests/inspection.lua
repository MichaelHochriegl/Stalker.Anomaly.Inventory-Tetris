-- Keep checking the same magazine, stack and shells across the actual
-- equipment, nested transfer and Quick Release fixture in pouches.lua.
return function(t,aim)
    local E,w,a,store=t.E,t.world,t.a,t.store
    local cfg=E.inventory_tetris_profiles.tooltip_config()
    local function state() return a.inventory_tetris_state end
    local function show(id,ms)
        t.frame(ms or cfg.delay_ms+1)
        local s=state()
        assert(s.live and not s.tooltip_failed and s.tip_visible and s.tip and s.tip.id==id,id)
        assert(not t.tx.busy() and not next(w.queue))
        local panel=s.tip_panel
        assert(panel.width<=1016 and panel.height<=760)
        for i=1,panel.ui.pools.label.n do
            local text=panel.ui.pools.label[i].text or ""
            assert(not text:find("Compatible") and not text:find("st_it_mount"))
        end
        return s.tip.data
    end
    local function refresh(id) return show(id,cfg.refresh_ms+1) end
    local function magazine(g,saved,medium)
        assert(g.sec==(medium and "it_pouch_medium" or "it_pouch_advanced"))
        assert(g.used==2 and g.capacity==(medium and 4 or 6) and #g.rows==1)
        assert(g.rows[1].sec=="mag" and g.rows[1].quantity==(saved and "?" or "3/30 mixed"))
        assert(saved and not g.weight or not saved and math.abs(g.weight-.25)<.001)
    end
    local function medical(g,saved)
        assert(g.sec=="it_pouch_medical" and g.used==1 and g.capacity==4 and #g.rows==1)
        assert(g.rows[1].sec=="medkit" and g.rows[1].quantity=="x3")
        assert(saved and not g.weight or not saved and math.abs(g.weight-.6)<.001)
    end
    local function rig(data,saved)
        assert(data.sec=="it_rig_smersh" and data.used==3 and data.capacity==29)
        assert(data.base_used==0 and data.base_capacity==19 and #data.rows==0)
        assert(not data.unverified and (not not data.saved)==saved)
        assert(math.abs(data.weight-1.25)<.001)
        magazine(data.mounts.left,saved)
        medical(data.mounts.right,saved)
        assert(store.pinned(813) and not store.record(835) and not store.record(836))
    end
    local function worn()
        aim("rig")
        rig(show(802),false)
        local seen
        local info={Update=function(_,obj,sec)
            seen={obj:id(),sec,E.ui_item.get_obj_desc(obj)}
        end}
        cfg.enabled=false
        assert(a:Update(info) and seen[1]==802 and seen[3]:find("st_it_supported_pouches"))
        assert(not state().tip_visible)
        seen=nil
        a:Update(info,true)
        assert(not seen)
        cfg.enabled=true
        aim("left")
        assert(a:Update(info) and seen[1]==835 and seen[3]:find("st_it_compatible_rigs"))
        magazine(show(835),false)
        aim("right");medical(show(836),false)
        aim("rig")
        cfg.show_mount_contents=false
        local data=show(802)
        assert(#data.mounts.left.rows==0 and data.mounts.right.used==1)
        cfg.show_mount_contents=true
        cfg.show_pouch_weight=false
        assert(not refresh(802).mounts.left.weight)
        cfg.show_pouch_weight=true
        cfg.show_rig_mounts=false
        data=refresh(802)
        assert(not data.mounts and #data.rows==2 and data.rows[1].quantity=="3/30 mixed")
        cfg.show_rig_mounts=true
        cfg.show_mixed_ammunition=false
        assert(refresh(802).mounts.left.rows[1].quantity=="3/30")
        cfg.show_mixed_ammunition=true
        cfg.show_magazine_details=false
        assert(refresh(802).mounts.left.rows[1].quantity=="x1")
        cfg.show_magazine_details=true
        local busy=E.inventory_tetris_access.magazine_busy
        E.inventory_tetris_access.magazine_busy=function() return true end
        assert(refresh(802).mounts.left.rows[1].quantity=="?")
        E.inventory_tetris_access.magazine_busy=busy
        local read=t.mb.get_data
        t.mb.get_data=function(id)
            if id==813 then return {section="mag",loaded={}} end
            return read(id)
        end
        assert(refresh(802).mounts.left.rows[1].quantity=="0/30")
        t.mb.get_data=read
        rig(refresh(802),false)
        assert(t.carried[813])
        print("PASS worn native hover, separate rig and pouch views, mass, LTX toggles and empty, busy and mixed magazine reads")
    end
    local function stored()
        local it=assert(t.lookup(802))
        t.hover(it.x,it.y,E.inventory_tetris_layout.location(it))
        rig(show(802),false)
        if arg[4]=="bench" then
            local paint=E.inventory_tetris_window.tooltip_panel
            local draws=0
            E.inventory_tetris_window.tooltip_panel=function(...)
                draws=draws+1
                return paint(...)
            end
            for i=1,50 do refresh(802) end
            collectgarbage("collect")
            local before=collectgarbage("count")
            local start=os.clock()
            for i=1,1000 do rig(refresh(802),false) end
            local elapsed=os.clock()-start
            collectgarbage("collect")
            print(("BENCH 1000 stowed rig refreshes in %.1f ms, %.1f KiB retained, %d repaints including warmup"):format(
                elapsed*1000,collectgarbage("count")-before,draws))
            assert(draws==0,"unchanged preview was redrawn")
            E.inventory_tetris_window.tooltip_panel=paint
        end
        local r=store.record(802)
        local box,woke=t.objs[r.box],w.woke
        t.objs[r.box]=nil
        rig(refresh(802),true)
        assert(w.woke==woke and not t.objs[r.box] and not state().window)
        local x=r.items[813].x
        r.items[813].x=nil
        local data=refresh(802)
        assert(data.unverified and not data.mounts and not data.used and #data.rows==2)
        r.items[813].x=x
        t.objs[r.box]=box
        rig(refresh(802),false)
        assert(not t.carried[813])
        print("PASS stored Smersh after reload, offline stacked footprint, unknown load, bad coordinates and no locker wake")
    end
    local function window(inside,medium)
        local win=state().window
        local function slot(side)
            local m=assert(win.mounts[side])
            t.cursor(false,win.x+m.x+4,win.y+m.y+4)
            return m
        end
        local left=slot("left")
        magazine(show(medium and 832 or 835),false,medium)
        local key=left.key
        left.key=key+1
        t.frame();t.frame(cfg.refresh_ms+1)
        assert(not state().tip_visible and not state().tooltip_failed)
        left.key=key
        slot("right")
        medical(show(836),false)
        if inside then
            cfg.external=false
            t.frame();assert(not state().tip_visible)
            cfg.external=true
            assert(t.marker()==win.view.path[1].source.id)
        else
            cfg.nested=false
            t.frame();assert(not state().tip_visible)
            cfg.nested=true
        end
        assert(not t.carried[813] and store.pinned(813))
        print("PASS mounted hover, stale shell refusal and source gating in "..(inside and "Quick Release armor case" or "open rig"))
    end
    local function nested(it)
        t.point(it.x,it.y)
        rig(show(802),false)
        assert(not t.carried[813])
    end
    return {worn=worn,stored=stored,window=window,nested=nested}
end
