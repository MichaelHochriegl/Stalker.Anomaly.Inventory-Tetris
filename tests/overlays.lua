-- Real GAMMA condition and counter writers with the profile's HD cell pool.
return function(t)
    local E,a,gui,window=t.E,t.a,t.gui,t.window
    local profiles,view,over=E.inventory_tetris_profiles,E.inventory_tetris_view,E.inventory_tetris_overlays
    local config,old={},{}
    for k,v in pairs(t.config) do config[k]=v end
    local device,param,texture,info=E.device,E.SYS_GetParam,E.utils_xml.get_icons_texture,gui.item_info
    local height=1080
    E.device=function() return {height=height,time_delta=16} end
    local function set(k,v) t.config["inventory_tetris/items/"..k]=v end
    local function close(x,y) assert(math.abs(x-y)<.001,("expected %g got %g"):format(y,x)) end
    local function options() profiles.begin_display(E.ui_mcm) end
    local f=profiles.field()
    assert(f.overlay_mode==1 and f.overlay_threshold==36 and f.strip_pixels==2)
    assert(f.condition_strips and f.compact_rounds and f.overlay_inspection)
    for _,h in ipairs({720,900,1080,1440,1600,2160}) do
        height=h
        close(over.measure(35.9*768/h)*h/768,2)
        assert(not over.measure(36*768/h))
    end
    height=1080
    set("overlay_mode",3); options()
    assert(not over.measure(20))
    set("overlay_mode",2); set("strip_pixels",4); options()
    close(over.measure(52)*1080/768,4)
    set("overlay_mode",7); set("strip_pixels",-1); set("overlay_threshold",0); options()
    assert(profiles.field().overlay_mode==1 and profiles.field().overlay_threshold==36)
    close(over.measure(20)*1080/768,2)
    profiles.end_display()
    set("overlay_mode",1); set("strip_pixels",2); set("overlay_threshold",36)
    print("PASS automatic overlay boundary at six resolutions, direct MCM values and invalid preferences")

    local script=t.upstream("336- Item UI Improvements - Utjan","scripts/z_item_icon_info.script")
    local function new()
        local w=window()
        function w:GetText() return self.text end
        function w:AdjustWidthToText() self.w=#self.text*6 end
        function w:AdjustHeightToText() self.h=11 end
        function w:SetWndRect(r) self.w,self.h=r.x2-r.x1,r.y2-r.y1 end
        return w
    end
    local ut=setmetatable({
        settings={cond_text={enable=true,padding=1},part_dots={enable=false}},
        arty_table={},bar_list={power_progess_bar={def=123}},
        utils_item={is_degradable=function() return true end},
        utjan_xml={InitTextWnd=new,InitStatic=new},IsItem=function()return false end
    },{__index=E})
    t.execute(t.method(script,"set_text_rect")..t.method(script,"Add_Condition_Text")
        ..t.method(script,"Add_Mag_Icon_Text"),ut,"Utjan")
    E.SYS_GetParam=function(kind,sec,k,def)
        if sec=="tool" and k=="condition_bar" then return "power_progess_bar" end
        return param(kind,sec,k,def)
    end
    for _,panel in ipairs({a.prof,a.scroll,a.st}) do
        old[panel]=panel.w
        panel.w=346
    end
    t.load({}); t.fit("it_rig_patrol"); t.equipment(13,"itm_backpack")
    local battery,second,ammo=t.obj(6501,"tool"),t.obj(6502,"tool"),t.obj(6503,"ammo")
    second.condition=function() return .32 end
    t.populate({battery,second,ammo})
    local ci,other,rounds=a.cell[a.indx_id[6501]],a.cell[a.indx_id[6502]],a.cell[a.indx_id[6503]]
    assert(not rawequal(ci,other))
    local saved={}
    for _,c in ipairs({ci,other,rounds}) do
        saved[c]={}
        for _,k in ipairs({"cnt","cond_text","cond_text_bg","bar","mag_ammo_count","mag_ammo_count_bg","med_uses","H"}) do
            saved[c][k]=c[k] or false
            c[k]=nil
        end
        c.H=c.cell.h
    end
    local function annotate(c,o) ut.Add_Condition_Text(c,nil,o,o:section()) end
    annotate(ci,battery); annotate(other,second)
    local ox,oy,ow,oh=ci.cond_text.x,ci.cond_text.y,ci.cond_text.w,ci.cond_text.h
    assert(ci.cond_text.text=="100%" and other.cond_text.text=="32%")
    local native=setmetatable({UICellItem={},IsItem=function(kind) return kind=="ammo" end},{__index=E})
    local u=t.upstream("Obriens_GAMMA_Overhaul_v1.6.2_FOMOD","scripts/utils_ui.script")
    t.execute(t.method(u,"UICellItem:Add_Counter"),native,"native ammo")
    rounds.cnt=new()
    native.UICellItem.Add_Counter(rounds,nil,ammo,"ammo")
    assert(rounds.cnt.text=="x30")
    t.show(); a:Update()
    local s=t.check()
    assert(not s.kit and not s.overlay_failed)
    close(s.panes[false].dy*1080/768,30.29017857)
    local pool,low,ap=s.overlays[ci],s.overlays[other],s.overlays[rounds]
    assert(pool.root.shown and pool.track.shown and not ci.cond_text.shown and not ci.cond_text_bg.shown)
    assert(pool.fill.rgb[4]==215 and pool.fill.w==pool.track.w)
    close(pool.track.h*height/768,2)
    close(low.fill.w/low.track.w,.32)
    assert(ap.label.text=="30" and not rounds.cnt.shown and rounds.cnt.text=="x30")
    local size,root=ci.cell.draw_count,pool.root
    battery.condition=function() return 0 end
    for _=1,20 do ci:Update(battery) end
    assert(not pool.fill.shown and ci.cell.draw_count==size and rawequal(root,pool.root))
    assert(s.native[ci].compact.text=="0%")
    local it=s.board.by_index[ci.indx]
    local function redraw()
        s.painting=true
        view.draw_item(s,it)
        s.painting=false
    end
    it.rotated=true; redraw()
    close(pool.track.y+pool.track.h,ci.cell.h)
    it.rotated=false; redraw()
    set("overlay_mode",3)
    assert(profiles.field().overlay_mode==1,"override changed during open inventory")

    E.utils_xml.get_icons_texture=function(sec)return "tex_"..sec end
    gui.item_info={owner=gui,id=6502,section="tool",frame=window(384,300),dialog=window()}
    local tip=gui.item_info
    tip.dialog.y=460
    over.inspect(tip)
    local p=assert(tip.it_inspection)
    assert(p.picture.shown and p.picture.texture=="tex_tool" and p.label.text=="32%")
    assert(tip.dialog.y+tip.frame.h<=768)
    local n=p.root.draw_count
    for _=1,50 do over.inspect(tip) end
    assert(tip.frame.h==366 and n==p.root.draw_count)
    tip.id,tip.section=6503,"ammo"
    over.inspect(tip)
    assert(p.label.text=="x30" and p.picture.texture=="tex_ammo")
    tip.frame.h=760
    over.inspect(tip)
    assert(not p.root.shown and tip.frame.h==760)
    tip.frame.h=300
    over.inspect(tip)
    tip.dialog:Show(false)
    over.inspect(tip)
    assert(tip.frame.h==300 and not p.root.shown)
    gui.item_info,E.utils_xml.get_icons_texture=info,texture
    t.hide()
    assert(ci.cond_text.shown and ci.cond_text_bg.shown and rounds.cnt.shown and not pool.root.shown)
    assert(ci.cond_text.x==ox and ci.cond_text.y==oy and ci.cond_text.w==ow and ci.cond_text.h==oh)
    t.show(); a:Update()
    assert(not s.native[ci].compact and ci.cond_text.shown and not pool.root.shown)
    t.hide()
    for c,values in pairs(saved) do for k,v in pairs(values) do c[k]=v or nil end end
    for panel,width in pairs(old) do panel.w=width end
    print("PASS stock GAMMA width at 1080p, Item UI Improvements, native loose rounds, rotation, hover and pool restoration")

    -- Simulate delayed search visibility without a pooled Set, then reuse
    -- the same widget for a magazine, a medical item and a vendor stack.
    local function noop() end
    local src={npc_id=77,mode="loot",CC={}}
    local cc={owner=src,scroll=window(),st=window(),cell={},indx_id={},grid_size=41,grid_line=2,
        Update=noop,Callback=noop,Scroll_Reinit=noop,On_Hover=noop,IsCellVisible=noop}
    src.CC.npc_bag=cc
    local loot={section="tool",ID=6502,container=cc,indx=1,cell=window(31,41),ico=window(31,41),
        area={x=1,y=1,w=1,h=1},H=41,Reset=noop}
    cc.cell[1],cc.indx_id[6502]=loot,1
    local pane={dx=16.5,dy=22,gapx=2.7,gapy=3.6}
    local search=E.zzzz_loot_searching
    local masked=true
    E.zzzz_loot_searching={is_item_hidden=function(owner,id)
        assert(owner==77 and id==6502)
        return masked
    end}
    annotate(loot,second)
    local function sync() E.inventory_tetris_loot_view.match(src,pane) end
    sync()
    local ls=cc.it_scale
    local mark=assert(ls.overlays[loot])
    assert(not mark.root.shown and not loot.cond_text.shown)
    masked=false; sync()
    assert(mark.root.shown)
    masked=true; sync()
    assert(not mark.root.shown)
    loot:Reset()
    assert(not mark.root.shown and loot.cond_text.shown and not ls.loot_overlays[loot])
    E.zzzz_loot_searching=nil
    loot.ID,loot.section,cc.indx_id[6504]=6504,"mag",1
    ut.magazine_binder={is_magazine=function()return true end,
        get_data=function()return {loaded={1,2,3,4,5,6,7,8,9,10,11,12,13,14}} end}
    ut.settings.mag_info={enable=true,show_ammo_count=true,padding=1}
    ut.bar_list.condition_progess_bar={def=1}
    ut.SYS_GetParam=function()return 30 end
    ut.Add_Mag_Icon_Text(loot,nil,t.obj(6504,"mag"),"mag")
    assert(loot.mag_ammo_count.text=="14/30")
    -- The profile normally declares this fixture as 1x1.
    local current=E.SYS_GetParam
    E.SYS_GetParam=function(kind,sec,key,def)
        if sec=="mag" and key=="inv_grid_height" then return 2 end
        return current(kind,sec,key,def)
    end
    sync()
    assert(mark.label.text=="14" and mark.capacity.text=="/30" and mark.capacity.shown)
    assert(mark.bg.shown and not mark.track.shown and not loot.mag_ammo_count_bg.shown)
    assert(over.magazine_lines("14/30",31,18,.75)=="14/30")
    loot:Reset()
    assert(loot.mag_ammo_count.shown and loot.mag_ammo_count_bg.shown and not mark.root.shown)
    loot.mag_ammo_count:Show(false); loot.mag_ammo_count_bg:Show(false)
    loot.ID,loot.section,cc.indx_id[6505]=6505,"medkit",1
    t.obj(6505,"medkit")
    loot.med_uses=new()
    loot.med_uses.text="4/5"
    loot.bar=window(25,2)
    sync()
    assert(loot.med_uses.shown and loot.med_uses.text=="4/5" and loot.bar.shown and not mark.root.shown)
    E.inventory_tetris_loot_view.hide()
    assert(cc.grid_size==41 and cc.grid_line==2 and loot.cell.w==31)
    src.mode,src.CC.npc_trade_bag="trade",cc
    loot.ID,loot.section,cc.indx_id[6503]=6503,"ammo",1
    loot.med_uses:Show(false)
    loot.cnt=new()
    loot.cnt.text="x48"
    sync()
    assert(mark.root.shown and mark.label.text=="48" and not mark.capacity.shown)
    assert(not loot.cnt.shown and not mark.track.shown and not ls.overlay_failed)
    E.inventory_tetris_loot_view.hide()
    assert(loot.cnt.shown and loot.cnt.text=="x48" and not mark.root.shown)
    E.zzzz_loot_searching=search
    for k,v in pairs(config) do t.config[k]=v end
    E.device,E.SYS_GetParam=device,param
    t.load({})
    print("PASS timed search masks, Utjan magazine loads, uses, vendor counts and cross-mode reuse")
end
