-- Run inside the profile harness using the installed cell, scroll and input methods.
return function(t)
    local E,a,gui=t.E,t.a,t.gui
    local profiles=E.inventory_tetris_profiles
    local defaults=profiles.field()
    local before={}
    for k,v in pairs(t.config) do before[k]=v end
    local function set(k,v) t.config["inventory_tetris/kit/"..k]=v end
    local function close(x,y) assert(math.abs(x-y)<.001,("expected %g, got %g"):format(y,x)) end
    local function turn() t.key(19,true); t.key(19,false) end
    local function setup()
        t.populate({t.obj(1,"rifle")})
        t.show()
        a:Update()
        return t.check()
    end
    local function separate(a,b)
        assert(a.x+a.w<=b.x or b.x+b.w<=a.x or a.y+a.h<=b.y or b.y+b.h<=a.y)
    end
    local function aligned(a,b)
        close(a.x,b.x); close(a.y,b.y); close(a.w,b.w); close(a.h,b.h)
    end
    local function trays(s)
        local equ,quick,belt=t.slot,t.quick,t.belt
        assert(a.prof.x==0 and a.prof.y+a.prof.h==736 and a.scroll.h==a.prof.h)
        assert(gui.sort_dialog.x+gui.sort_dialog.w<=39 and gui.sort_dialog.y+347<=736)
        assert(gui.scroll_next.y+gui.scroll_next.h<=belt.prof.y and gui.scroll_next.y>=quick.prof.y+quick.prof.h)
        for _,c in ipairs({equ,quick,belt}) do
            local p=c.prof
            assert(p.y>=157 and p.y+p.h<=a.prof.y and p.x>=0 and p.x+p.w<=650)
            assert(c.scroll.cached_w==p.w and c.scroll.cached_h==p.h-1)
            local used={}
            for i,ci in ipairs(c.cell) do
                if i~=11 and i~=13 then
                    local v=ci.cell
                    assert(v.x>=0 and v.x+v.w<=p.w and v.y>=0 and v.y+v.h<p.h)
                    aligned(v,ci.hl)
                    if rawequal(c,belt) then aligned(v,gui.blocker_arty[i]) end
                    if i==12 then aligned(v,gui.blocker_helm) end
                    for _,u in ipairs(used) do separate(v,u) end
                    used[#used+1]=v
                end
            end
        end
        separate(equ.prof,quick.prof); separate(equ.prof,belt.prof); separate(quick.prof,belt.prof)
        assert(equ.cell[13].cell.x==-10000 and gui.blocker_bkpk.x==-10000)
        local gun=equ.cell[3]
        assert(gun.ico.w<=gun.cell.w and gun.ico.h<=gun.cell.h)
        local scale=gun.ico.w/280
        close(gun.ico_scope.w,48*scale)
        close(gun.layer[1].h,30*scale)
        gun.ico_scope:SetWndSize(E.vector2():set(40,20))
        gun.ico_scope:SetWndPos(E.vector2():set(90,9))
        gui.update_info=true
        a:Update()
        gui.update_info=false
        a:Update()
        close(gun.ico_scope.x,90*scale)
        close(gun.ico_scope.w,40*scale)
        assert(s.trim[1].texture==[[ui\inventory_tetris_field]])
        for _,win in ipairs(s.trim) do assert(win.shown and win.y>=153 and win.x+win.w<=664) end
    end
    local oldBlockers=gui.blocker_arty
    gui.blocker_arty={}
    for i=1,5 do gui.blocker_arty[i]=t.window() end
    local gunIcon=t.slot.cell[3].ico
    local gunCell=t.slot.cell[3]
    gunCell.ico_scope=t.window(48,20)
    gunCell.layer={t.window(24,30)}
    gunCell.ico_scope:Show(true)
    gunCell.layer[1]:Show(true)
    local ow,oh=gunIcon.w,gunIcon.h
    gunIcon:SetWndSize(E.vector2():set(280,110))
    set("loadout",true)
    local oldSmall,oldLarge=E.GetFontSmall,E.GetFontLetterica18Russian
    E.GetFontSmall=function() return 1 end
    E.GetFontLetterica18Russian=function() return 3 end
    for _,aspect in ipairs({.75,5/6,24/43,5/9,3/8,1}) do
        t.aspect(aspect)
        for _,settings in ipairs({{316,70,0,5,65,1},{410,100,100,2,100,3},{361,88,37,3,83,2},
            {352,100,50,3,100,2,2},{316,86,100,2,80,3,2}}) do
            local width,fill,align,slot,icons,font,layout=unpack(settings)
            set("kit_layout",layout or 1)
            set("storage_width",width)
            set("grid_scale",fill)
            set("grid_align",align)
            set("slot_cells",slot)
            set("icon_scale",icons)
            set("text_size",font)
            t.load({})
            t.fit("it_rig_patrol")
            t.equipment(13,"equ_military_pack")
            local s=setup()
            local p=s.panes[false]
            local actual=layout==2 and 606 or math.min(width,595-math.max(184,216*aspect))
            assert(s.kit and a.scroll.w==actual and a.prof.x+actual==606)
            if layout==2 then
                trays(s)
                if aspect==.75 and fill==100 then
                    close(p.dy*720/768,math.min(35.67,64*720/E.device().height))
                    close(p.dy*1080/768,math.min(53.504,64*1080/E.device().height))
                    assert(s.panes.bottom>a.scroll.h)
                end
            else
                assert(t.slot.prof.x+t.slot.prof.w<gui.sort_dialog.x)
                assert(t.quick.prof.x+t.quick.prof.w<t.belt.prof.x)
            end
            assert(t.belt.prof.x+t.belt.prof.w==645)
            assert(#s.trim==47 and s.trim[1].shown)
            if font~=2 then assert(profiles.caption_font()==font) end
            close(p.x,(actual-p.width)*align/100)
            close(p.slot.w,slot*p.dx)
            close(s.panes[true].slot.w,p.slot.w)
            local header=s.targets.rig
            close(header.help.w,s.panes[true].help_w)
            assert(header.help.shown and header.help.w<=header.title.x)
            assert(header.title.x+header.title.w<=(header.sort.shown and header.sort.x or header.count.x))
            for _,pane in pairs(s.panes) do
                if type(pane)=="table" then
                    close(pane.dy,p.dy)
                    assert(pane.x>=-0.001 and pane.x+pane.width<=actual+.001)
                end
            end
            local gun=assert(t.lookup(1))
            assert(not gun.rotated and gun.w==5 and gun.h==2)
            local body=gun.ci.ico
            local iw=body.w
            local cell=gun.ci.cell
            close(cell.w,5*p.dx-p.gapx)
            close(cell.h,2*p.dy-p.gapy)
            close(body.x,cell.w/2)
            close(body.y,cell.h/2)
            t.start(gun.x+4,gun.y+1)
            assert(s.drag.dx==4 and s.drag.dy==1)
            -- A preference write mid-drag cannot rebase the active gesture.
            set("grid_scale",81)
            set("kit_layout",layout==2 and 1 or 2)
            turn()
            assert(s.drag.dx==0 and s.drag.dy==4 and s.drag.rotated)
            t.hover(5,5)
            a:Update()
            assert(s.last_preview and not s.last_preview.ok)
            turn()
            turn()
            t.hover(11,5)
            a:Update()
            assert(s.last_preview.ok and s.last_preview.x==11 and s.last_preview.y==1)
            close(a.hold.ico.x,a.st.ox+p.left+11*p.dx)
            close(a.hold.ico.y,a.st.oy+p.top+2.5*p.dy)
            t.release(11,5,true)
            gun=t.lookup(1)
            assert(gun.rotated and gun.x==11 and gun.y==1)
            close(body.w,iw/aspect)
            close(body.x,cell.w/2)
            close(body.y,cell.h/2)
            t.start(12,5)
            turn()
            t.release(18,3,true)
            gun=t.lookup(1)
            assert(gun.x==14 and gun.y==3 and not gun.rotated)
            close(body.w,iw)
            assert(profiles.field().grid_scale==fill)
            assert(profiles.field().kit_layout==(layout or 1) and a.scroll.w==actual)
            t.hide()
            if layout==2 then
                assert(gunCell.ico_scope.x==90 and gunCell.ico_scope.w==40 and gunCell.layer[1].h==30)
                gunCell.ico_scope:SetWndSize(E.vector2():set(48,20))
            end
            assert(profiles.field()==defaults and a.scroll.w==606 and t.slot.prof.w==650)
            assert(gunIcon.w==280 and gunIcon.h==110 and gui.blocker_arty[1].x==0)
            assert(a.prof.y==307 and gui.sort_dialog.x==1 and gui.scroll_next.y==0)
            assert(t.belt.prof.w==273 and t.quick.prof.w==253 and not s.trim[1].shown)
            if layout==2 and aspect==.75 and fill==100 then
                -- Apply the mid-drag preference on reopen without reloading the save.
                local standard=setup()
                local placed=t.lookup(1)
                assert(standard.kit and a.scroll.w==352 and placed.x==14 and placed.y==3 and not placed.rotated)
                t.hide()
                set("kit_layout",2)
                set("loadout",false)
                assert(not setup().kit and a.scroll.h==430)
                t.hide()
                set("loadout",true)
                gui.equ_dialog.w=500
                assert(not setup().kit and a.scroll.h==430)
                t.hide()
                gui.equ_dialog.w=650
            end
        end
    end
    -- Standalone HUD with physical pixel bounds, independent of the GUI.
    -- Both the filters and the horizontal trays must clear its hit area.
    local oldDevice=E.device
    t.aspect(.75)
    set("kit_layout",2)
    set("grid_scale",100)
    set("slot_cells",3)
    for _,h in ipairs({720,1080}) do
        E.device=function() return {height=h,width=h*16/9,time_delta=16} end
        local scale=1024/E.device().width
        local hud=t.window(664*scale,768*768/h)
        hud.ox,hud.oy=30*scale,(768-hud.h)/2
        E.optional_panel={HUD={background=hud}}
        t.load({})
        t.fit("it_rig_patrol")
        t.equipment(13,"equ_military_pack")
        local s=setup()
        local edge=hud.ox+hud.w
        assert(s.kit and s.kit.layers and a.scroll.w<606)
        close(a.prof.x+a.prof.w,606)
        assert(gui.equ_dialog.x+gui.sort_dialog.x>=edge)
        assert(gui.equ_dialog.x+t.slot.prof.x>=edge)
        assert(gui.player_dialog.x+gui.player_background.x+s.trim[1].x>=edge)
        aligned(t.slot.cell[3].cell,t.slot.cell[3].hl)
        t.hide()
        assert(a.scroll.w==606 and a.prof.x==0 and not s.trim[1].shown)
        close(hud.ox+hud.w,edge)
        E.optional_panel=nil
    end
    E.device=oldDevice
    print("PASS horizontal trays and filters clear independent health panel at 720p and 1080p")
    gunIcon:SetWndSize(E.vector2():set(ow,oh))
    gunCell.ico_scope,gunCell.layer=nil,nil
    gui.blocker_arty=oldBlockers
    print("PASS 30 Standard and Adaptive layouts, 720p/1080p pitch, trays, scroll, off-centre grabs, seams, rotations and right-edge release")
    set("kit_layout",1)
    t.aspect(.75)
    set("storage_width",360)
    set("slot_cells",2)
    set("grid_scale",90)
    set("grid_align",50)
    set("icon_scale",80)
    t.load({})
    local pitch=setup().panes[false].dy
    t.hide()
    local trade=gui.CC.actor_trade_bag or t.bag("actor_trade_bag",370,430)
    local vendor=gui.CC.npc_trade_bag or t.bag("npc_trade_bag",342,390)
    gui.mode="trade"
    a.prof:Show(false)
    trade.prof:Show(true)
    vendor.prof:Show(true)
    for _,scenario in ipairs({{1,true},{1,false},{2,true},{2,false}}) do
        local layout,match=unpack(scenario)
        set("kit_layout",layout)
        set("match_trade_size",match)
        trade:Reinit({t.obj(1,"rifle")})
        vendor:Reinit({t.obj(15,"note")})
        t.show()
        trade:Update(); vendor:Update(); vendor:Update()
        local state=trade.inventory_tetris_state
        assert(not state.kit and state.partial)
        if match then
            local expected=layout==1 and pitch or (trade.scroll.w/.75-9)/(18+2)*.9
            close(state.panes[false].dy,expected)
            close(vendor.grid_size+vendor.grid_line,expected)
        else
            assert(state.panes[false].dy>pitch and vendor.grid_size==41)
        end
        t.hide()
        assert(vendor.grid_size==41 and vendor.grid_line==2)
    end
    trade.prof:Show(false)
    vendor.prof:Show(false)
    a.prof:Show(true)
    gui.mode="inventory"
    E.GetFontSmall,E.GetFontLetterica18Russian=oldSmall,oldLarge
    t.config["inventory_tetris/kit/kit_layout"]=nil
    for k,v in pairs(before) do t.config[k]=v end
    t.load({})
    print("PASS barter pitch, vendor pooling, native opt-out and MCM restoration")
end
