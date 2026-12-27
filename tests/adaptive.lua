-- Called by stock_kit.lua using the real actor bag. No HUD addon required.
return function(t,open,install)
    local E,a,gui=t.E,t.a,t.gui
    local prefix="inventory_tetris/kit/"
    local saved={}
    for _,id in ipairs({"cell_target","target_pixels","gameplay_space","grid_scale"}) do
        saved[id]=t.config[prefix..id]
    end
    local function set(id,v) t.config[prefix..id]=v end
    local function near(x,y) assert(math.abs(x-y)<.002,("got %g expected %g"):format(x,y)) end
    local function win(x,y,w,h,parent)
        local panel=t.window(w,h)
        panel.x,panel.y,panel.layout,panel.layout_parent=x,y,true,parent
        return panel
    end
    local oldTime=E.time_global
    local now=oldTime()
    E.time_global=function() return now end
    local function update()
        -- A native weight/inventory refresh invalidates the board.
        gui.update_info=true
        a:Update()
        gui.update_info=false
        now=now+250
        a:Update()
        return t.check()
    end
    local function display(h)
        E.device=function() return {height=h,width=h*16/9,time_delta=16} end
    end
    local function fixture(player,gear,bag)
        install("player_dialog",player)
        install("player_background",win(0,0,player.w,player.h,player))
        install("equ_dialog",gear)
        install("scroll_prev",nil)
        install("scroll_next",nil)
        install("trash",win(0,0,gear.x,768))
        bag.layout_parent=player
        a.prof=bag
        a.scroll.w,a.scroll.h,a.cols=bag.w,bag.h,math.floor(bag.w/(43*.75))
        a.drag_up,a.drag_down=win(0,0,bag.w,41),win(0,bag.h-41,bag.w,41)
        t.load({})
        t.fit("it_rig_hunter")
        t.equipment(13,"equ_military_pack")
    end
    -- Arbitrary fractional rectangles. Measure free space to the screen
    -- edge independently of panel name, width and weapon orientation.
    fixture(win(664,0,360,768),win(349.25,0,314.75,768),win(10,110,340,616))
    set("cell_target",1)
    set("gameplay_space",15)
    display(720)
    local geometry=E.inventory_tetris_geometry
    local target=geometry.target
    local fits=0
    geometry.target=function(...)
        fits=fits+1
        return target(...)
    end
    local state=open()
    near(gui.equ_dialog.x,153.6)
    near(a.scroll.w,535.65)
    near(gui.trash.w,153.6)
    local first,backing=state.adaptive,state.extension
    assert(first and fits==1)
    t.hide()
    assert(not state.adaptive)
    state=open()
    assert(state.adaptive and not rawequal(first,state.adaptive) and fits==2)
    assert(rawequal(backing,state.extension))
    near(a.scroll.w,535.65)
    update()
    assert(fits==2,"ordinary refresh repeated the sizing calculation")
    local function idle()
        local space=E.inventory_tetris_adaptive
        local kit=E.inventory_tetris_kit
        local saved={}
        local calls=0
        local function count(mod,key)
            local fn=assert(mod[key])
            saved[#saved+1]=function() mod[key]=fn end
            mod[key]=function(...) calls=calls+1; return fn(...) end
        end
        for _,id in ipairs({"inputs","changed","expansion","applied","rect"}) do count(space,id) end
        count(kit,"apply")
        count(kit,"refresh")
        count(geometry,"measure")
        count(E.inventory_tetris_view,"draw_item")
        local board=state.board
        for i=1,300 do
            now=now+250
            a:Update()
        end
        for _,undo in ipairs(saved) do undo() end
        assert(calls==0 and rawequal(board,state.board),"idle layout or item refresh")
    end
    idle()
    gui.equ_dialog.x=320
    update()
    near(gui.equ_dialog.x,153.6)
    near(a.scroll.w,506.4)
    assert(fits==3,"moved equipment must trigger a new fit")
    geometry.target=target
    t.hide()
    near(gui.equ_dialog.x,320)
    near(gui.trash.w,349.25)
    gui.equ_dialog.x=349.25
    -- A panel registered between openings was not part of the old session.
    E.new_panel={HUD={background=win(0,40,60,500)}}
    state=open()
    near(gui.equ_dialog.x,60+9*.75+153.6)
    t.hide()
    assert(not state.adaptive)
    E.new_panel=nil
    open()
    near(gui.equ_dialog.x,153.6)
    t.hide()
    print("PASS adaptive sizing once per open, new HUD on reopen, zero sizing checks or item redraws in 300 idle updates")
    set("gameplay_space",0)
    for _,v in ipairs({{720,36},{768,38.4},{900,45},{1080,54},{1440,64}}) do
        display(v[1])
        local s=open()
        near(s.panes[false].dy*v[1]/768,v[2])
        t.hide()
    end

    -- Independent health HUD appears after opening. Its body and limb
    -- actions stay outside the shifted equipment. Do not move mid-gesture.
    display(1080)
    local hud=win(12,75,187,538)
    local provider=E.optional_panel
    local s=open()
    near(a.scroll.w,612)
    local gun=t.lookup(1)
    t.start(gun.x+4,gun.y+1)
    provider.HUD={background=hud}
    now=now+250
    a:Update()
    near(a.scroll.w,612)
    t.release(18,4,true)
    update()
    near(gui.equ_dialog.x,205.75)
    near(a.scroll.w,483.5)
    assert(t.lookup(1).x==14 and t.lookup(1).y==3)
    hud.w=390
    update()
    near(a.scroll.w,340)
    assert(not s.kit)
    hud:Show(false)
    update()
    near(a.scroll.w,612)
    assert(hud.x==12 and hud.w==390)
    provider.HUD=nil
    t.hide()
    E.optional_panel=nil
    near(a.prof.x,10)
    near(a.prof.w,340)
    set("cell_target",2)
    set("target_pixels",40)
    near(open().panes[false].dy*1080/768,40)
    t.hide()
    set("grid_scale",80)
    near(open().panes[false].dy*1080/768,32)
    t.hide()
    set("grid_scale",100)
    set("cell_target",1)

    -- Mirror the columns, including the native ground-drop rectangle.
    fixture(win(0,0,380,768),win(380,0,230,768),win(8,100,356,600))
    gui.trash.x,gui.trash.w=610,414
    set("gameplay_space",25)
    open()
    near(gui.equ_dialog.x+gui.equ_dialog.w,768)
    near(gui.trash.x,768)
    near(a.prof.x,8)
    near(a.scroll.w,514)
    t.hide()
    near(gui.trash.x,610)
    near(gui.trash.w,414)
    set("gameplay_space",0)

    -- Optional local UI Rework reference. Only XML geometry is used.
    local path="../00_References/UI Rework G.A.M.M.A. Style v1.6.3_beta1/00 Main/00.00 Main (Required)/gamedata/configs/ui/"
    local function read(name)
        local f=io.open(path..name,"rb")
        if not f then return end
        local text=f:read("*a")
        f:close()
        return text
    end
    local xml,small=read("ui_inventory_16.xml"),read("actor_menu_grid_16.xml")
    if xml and small then
        fixture(t.panel(xml,"player"),t.panel(xml,"equipment"),t.panel(xml,"cont_bag"))
        install("trash",t.panel(xml,"trash"))
        local initial=open()
        near(a.scroll.w,612)
        near(gui.equ_dialog.x,120.25)
        near(initial.panes[false].dy*1080/768,54)
        local other=t.panel(small,"cont_bag")
        a.prof.x,a.prof.y,a.prof.w,a.prof.h=other.x,other.y,other.w,other.h
        a.scroll.w,a.scroll.h=other.w,other.h
        local old=a.grid_size
        a.grid_size=35
        update()
        near(a.scroll.w,612)
        near(gui.equ_dialog.x,126.25)
        t.hide()
        near(a.prof.w,other.w)
        near(a.scroll.h,other.h)
        near(gui.equ_dialog.x,382)
        a.grid_size=old
        print("PASS SOTA reference, fractional panels and live change of native grid style")
    else
        print("SKIP optional SOTA XML reference unavailable")
    end
    E.time_global=oldTime
    for id,v in pairs(saved) do set(id,v) end
    print("PASS adaptive geometry, mirrored panels, animation space, custom pixels and late HUD during drag")
end
