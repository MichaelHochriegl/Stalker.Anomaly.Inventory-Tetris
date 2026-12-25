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
    set("loadout",true)
    local oldSmall,oldLarge=E.GetFontSmall,E.GetFontLetterica18Russian
    E.GetFontSmall=function() return 1 end
    E.GetFontLetterica18Russian=function() return 3 end
    for _,aspect in ipairs({.75,5/6,24/43,5/9,3/8,1}) do
        t.aspect(aspect)
        for _,settings in ipairs({{316,70,0,5,65,1},{410,100,100,2,100,3},{361,88,37,3,83,2}}) do
            local width,fill,align,slot,icons,font=unpack(settings)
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
            local actual=math.min(width,595-math.max(184,216*aspect))
            assert(s.kit and a.scroll.w==actual and a.prof.x+actual==606)
            assert(t.slot.prof.x+t.slot.prof.w<gui.sort_dialog.x)
            assert(t.quick.prof.x+t.quick.prof.w<t.belt.prof.x)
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
            t.hide()
            assert(profiles.field()==defaults and a.scroll.w==606 and t.slot.prof.w==650)
            assert(t.belt.prof.w==273 and t.quick.prof.w==253 and not s.trim[1].shown)
        end
    end
    print("PASS 18 responsive layouts, scroll, off-centre grabs, seam refusal, four rotations and right-edge release")
    t.aspect(.75)
    set("storage_width",360)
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
    for _,match in ipairs({true,false}) do
        set("match_trade_size",match)
        trade:Reinit({t.obj(1,"rifle")})
        vendor:Reinit({t.obj(15,"note")})
        t.show()
        trade:Update(); vendor:Update(); vendor:Update()
        local state=trade.inventory_tetris_state
        assert(not state.kit and state.partial)
        if match then
            close(state.panes[false].dy,pitch)
            close(vendor.grid_size+vendor.grid_line,pitch)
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
    for k,v in pairs(before) do t.config[k]=v end
    t.load({})
    print("PASS barter pitch, vendor pooling, native opt-out and MCM restoration")
end
