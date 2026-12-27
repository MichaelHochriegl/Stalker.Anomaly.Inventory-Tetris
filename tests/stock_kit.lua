-- The default GAMMA skin uses a 346-wide bag and vertical weapons.
-- Run against its installed XML before building the Enhanced GUI fixture.
return function(t)
    local a,gui=t.a,t.gui
    local keys="inventory_tetris/kit/"
    local old={}
    for _,id in ipairs({"kit_layout","loadout","grid_scale","slot_cells"}) do old[id]=t.config[keys..id] end
    local original={a.prof,a.scroll.w,a.scroll.h,a.cols,a.drag_up,a.drag_down}
    local saved={}
    local function install(name,value)
        if not saved[name] then saved[name]={gui[name]} end
        gui[name]=value
    end
    local function close(x,y) assert(math.abs(x-y)<.001,("expected %g, got %g"):format(y,x)) end
    local function open()
        t.populate({t.obj(1,"rifle")})
        t.show()
        a:Update()
        return t.check()
    end
    local oldDevice=t.E.device
    local oldSpace=t.config[keys.."gameplay_space"]
    t.config[keys.."gameplay_space"]=0
    t.E.device=function() return {width=1920,height=1080,time_delta=16} end
    -- Like a real addon, publish the namespace at startup, before any HUD exists.
    t.E.optional_panel={ShowHUD=function() error("must not invoke HUD") end,HideHUD=function() end}
    t.aspect(.75)
    t.config[keys.."grid_scale"],t.config[keys.."slot_cells"]=100,3
    for _,mod in ipairs({"G.A.M.M.A. UI","G.A.M.M.A. Accurate Defense Values"}) do
        local xml=t.upstream(mod,"configs/ui/ui_inventory_16.xml")
        for field,tag in pairs({player_dialog="player",player_background="background",equ_dialog="equipment",
            sort_dialog="sorter",stats_dialog="actor_state_info",player_icon="icon",player_money="money",
            player_rank_icon="rank_icon",player_community_overlay="community_overlay",player_weight_cap="weight_caption",
            player_weight="weight",player_weight_max="weight_max",player_name="name"}) do
            install(field,t.panel(xml,tag))
        end
        local equ=t.manual("actor_equ","cont_equ",13,xml)
        t.manual("actor_quick","cont_quick",4,xml)
        t.manual("actor_belt","cont_belt",5,xml)
        install("blocker_bkpk",t.panel(xml,"blocker_13"))
        install("trash",t.panel(xml,"trash"))
        install("scroll_prev",t.window(15,60))
        install("scroll_next",t.window(15,60))
        gui.scroll_prev.x,gui.scroll_next.x=370,637
        a.prof=t.panel(xml,"cont_bag")
        a.prof.layout_parent,gui.player_background.layout_parent=gui.player_dialog,gui.player_dialog
        equ.prof.layout_parent,gui.sort_dialog.layout_parent=gui.equ_dialog,gui.equ_dialog
        gui.scroll_prev.layout,gui.scroll_next.layout=true,true
        a.scroll.w,a.scroll.h,a.cols=a.prof.w,a.prof.h,math.floor(a.prof.w/(43*.75))
        a.drag_up,a.drag_down=t.window(a.prof.w,41),t.window(a.prof.w,41)
        local nativeH=a.prof.h
        local weapon=equ.cell[3]
        weapon.ico.angle=math.pi/2
        t.load({})
        t.fit("it_rig_hunter")
        t.equipment(13,"equ_military_pack")
        t.config[keys.."loadout"],t.config[keys.."kit_layout"]=true,1
        local standard=open()
        assert(not standard.kit and a.scroll.w==346 and gui.equ_dialog.x==375)
        close(standard.panes[false].dy*1080/768,30.29017857)
        t.hide()
        t.config[keys.."kit_layout"]=2
        t.config[keys.."gameplay_space"]=15
        for _,h in ipairs({720,1080}) do
            t.E.device=function() return {width=h*16/9,height=h,time_delta=16} end
            local fit=open()
            close(gui.scroll_prev.x,1024*.15)
            close(a.scroll.w,562.4)
            close(fit.panes[false].dy*h/768,(562.4/.75-9)/21*h/768)
            print(("PASS %s at %dp, 15%% gameplay, %.1f px pitch"):format(mod,h,fit.panes[false].dy*h/768))
            t.hide()
        end
        t.config[keys.."gameplay_space"]=0
        local state=open()
        assert(state.kit and a.prof.w==612 and a.scroll.w==612 and a.st.w==612)
        assert(a.scroll.h==nativeH and a.drag_up.w==612 and a.drag_down.w==612)
        assert(gui.equ_dialog.x==109 and gui.equ_dialog.x+gui.equ_dialog.w<gui.player_dialog.x+a.prof.x)
        assert(gui.player_dialog.x+a.prof.x+a.prof.w==1008 and gui.player_background.w==377)
        assert(gui.player_dialog.x+gui.player_icon.x==917 and gui.player_dialog.x+gui.player_weight.x==908)
        assert(gui.scroll_prev.x==104 and gui.scroll_next.x==371)
        assert(gui.trash.x+gui.trash.w<=gui.scroll_prev.x)
        assert(gui.sort_dialog.y==735 and gui.stats_dialog.y==539 and weapon.cell.h==233)
        assert(weapon.ico.angle==math.pi/2 and gui.blocker_bkpk.x==-10000)
        local p=state.panes[false]
        close(p.dy*720/768,36)
        close(p.dy*1080/768,54)
        local backing=state.extension
        assert(backing.shown and backing.draw_parent==gui.player_background and backing.w==616)
        local gun=t.lookup(1)
        t.start(gun.x+4,gun.y+1)
        t.key(19,true); t.key(19,false)
        t.release(11,5,true)
        t.start(12,5)
        t.key(19,true); t.key(19,false)
        t.release(18,3,true)
        assert(t.lookup(1).x==14 and t.lookup(1).y==3)
        t.hide()
        assert(not backing.shown and a.scroll.w==346 and a.prof.w==346 and a.drag_down.w==346)
        assert(gui.player_dialog.x==648 and gui.player_dialog.w==377 and gui.player_background.w==377)
        assert(gui.equ_dialog.x==375 and gui.scroll_prev.x==370 and gui.scroll_next.x==637)
        assert(gui.trash.w==375)
        assert(gui.player_icon.x==269 and gui.player_weight.x==260 and gui.blocker_bkpk.x~=-10000)
        local again=open()
        assert(again.extension==backing and t.lookup(1).x==14)
        t.hide()
        t.config[keys.."loadout"]=false
        assert(not open().kit and a.scroll.w==346)
        t.hide()
        t.config[keys.."loadout"]=true
        gui.equ_dialog.w=340
        assert(not open().kit and a.scroll.w==346)
        t.hide()
        gui.equ_dialog.w=273
        for _,mode in ipairs({"loot","repair"}) do
            gui.mode=mode
            assert(not open().kit and a.scroll.w==346 and gui.equ_dialog.x==375)
            t.hide()
        end
        gui.mode="inventory"
        -- Each XML fixture represents a separate native inventory instance.
        state.extension,state.extension_parent=nil,nil
    end
    dofile("tests/adaptive.lua")(t,open,install)
    t.config[keys.."gameplay_space"]=oldSpace
    t.E.device=oldDevice
    for name,value in pairs(saved) do gui[name]=value[1] end
    a.prof,a.scroll.w,a.scroll.h,a.cols,a.drag_up,a.drag_down=unpack(original,1,6)
    for _,id in ipairs({"kit_layout","loadout","grid_scale","slot_cells"}) do t.config[keys..id]=old[id] end
    print("PASS stock GAMMA and Accurate Defense XML, Adaptive pitch, vertical slots, right edge, opt-out and restoration")
end
