-- Launch a new profile.lua process per first open. See tests/opening.py.
return function(t)
    local E,a,gui=t.E,t.a,t.gui
    local host,layout,h,n,reopens=arg[5],tonumber(arg[6]),tonumber(arg[7]),tonumber(arg[8]),tonumber(arg[9])
    assert(layout==1 or layout==2)
    assert(not a.inventory_tetris_state)
    local xml
    if host=="sota" then
        local path="../00_References/UI Rework G.A.M.M.A. Style v1.6.3_beta1/00 Main/00.00 Main (Required)/gamedata/configs/ui/"
        xml=t.read(path.."ui_inventory_16.xml")..t.read(path.."actor_menu_sorter_16.xml")
    else
        assert(host=="stock" or host=="enhanced" or host=="hud")
        xml=t.upstream(host=="stock" and "G.A.M.M.A. UI" or "GAMMA Enhanced GUI Inventory","configs/ui/ui_inventory_16.xml")
    end
    for key,tag in pairs({player_dialog="player",player_background="background",equ_dialog="equipment",
        sort_dialog="sorter",blocker_helm="blocker_12",blocker_bkpk="blocker_13"}) do
        gui[key]=t.panel(xml,tag)
    end
    local equ=t.manual("actor_equ","cont_equ",13,xml)
    t.manual("actor_belt","cont_belt",5,xml)
    t.manual("actor_quick","cont_quick",4,xml)
    gui.scroll_prev,gui.scroll_next=t.window(15,60),t.window(15,60)
    if host=="stock" or host=="sota" then
        gui.trash=t.panel(xml,"trash")
        gui.scroll_prev.x,gui.scroll_next.x=gui.equ_dialog.x-5,gui.equ_dialog.x+gui.equ_dialog.w-11
        gui.scroll_prev.layout,gui.scroll_next.layout=true,true
    end
    a.prof=t.panel(xml,"cont_bag")
    a.prof.layout_parent,gui.player_background.layout_parent=gui.player_dialog,gui.player_dialog
    equ.prof.layout_parent,gui.sort_dialog.layout_parent=gui.equ_dialog,gui.equ_dialog
    a.scroll.w,a.scroll.h,a.cols=a.prof.w,a.prof.h,math.floor(a.prof.w/(43*.75))
    a.drag_up,a.drag_down=t.window(a.prof.w,41),t.window(a.prof.w,41)
    local display={height=h,width=h*16/9,time_delta=16}
    E.device=function() return display end
    if host=="hud" then
        local scale=1024/display.width
        local panel=t.window(664*scale,768*768/h)
        panel.ox,panel.oy=30*scale,(768-panel.h)/2
        E.independent_panel={HUD={background=panel}}
    end
    local prefix="inventory_tetris/kit/"
    t.config[prefix.."loadout"]=true
    t.config[prefix.."kit_layout"]=layout
    t.callbacks.actor_on_first_update()
    local items=t.batch(n)
    for i=31,n do
        if items[i]:section()=="rifle" then items[i]=t.obj(i,"tool") end
    end
    local function run(i)
        local started=os.clock()
        t.populate(items)
        t.show()
        local passes=0
        repeat a:Update(); passes=passes+1 until not a.sorter or passes==200
        local ms=(os.clock()-started)*1000
        local s=a.inventory_tetris_state
        assert(passes<200 and s.live and s.board and #s.board.items==n and not (s.incomplete or s.review or s.dirty))
        if layout==2 then
            assert(s.adaptive and s.kit and s.adaptive.margin==1024*.15)
        else
            assert(not s.adaptive)
            assert((s.kit~=nil)==(host=="enhanced" or host=="hud"))
        end
        local pitch=s.panes[false].dy*h/768
        t.hide()
        assert(not s.live and not s.kit and not s.adaptive and a.scroll.w==a.prof.w)
        print(("OPEN %d %.6f %.3f %d"):format(i,ms,pitch,passes))
    end
    collectgarbage("collect")
    for i=0,reopens do run(i) end
end
