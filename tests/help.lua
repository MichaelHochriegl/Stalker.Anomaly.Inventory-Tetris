-- Inspect the rendered rows, including a reused dialog after rebinding.
return function(t)
    local E,a,key=t.E,t.a,t.key
    local s=a.inventory_tetris_state
    local cfg=t.menu.label_context.config
    local profiles=E.inventory_tetris_profiles
    local quick,sort=profiles.quick_config(),profiles.sort_config()
    local function aim()
        local p=s.panes[true]
        assert(s.targets.rig.help.text=="?" and s.targets.rig.help.shown)
        assert(not p.sort_x or p.sort_x>=p.x+p.help_w)
        t.cursor(false,a.st.ox+p.x+p.help_w/2,a.st.oy+p.y+8)
    end
    local function show()
        aim()
        key(1,true);key(1,false)
        local d=assert(s.help_dialog)
        assert(d.shown and not s.sort_press and not s.drag and not s.take)
        assert(d.panel.x>=0 and d.panel.y>=0)
        assert(d.title.text=="INVENTORY TETRIS / SHORTCUTS")
        assert(d.title.x+d.title.w<=d.dismiss.x and d.dismiss.x+d.dismiss.w<=d.header.w)
        local rows={}
        for _,w in ipairs(d.rows) do
            if w.bg.shown and w.label.shown then
                assert(w.bg.x+w.bg.w<=d.panel.w and w.bg.y+w.bg.h<=d.footer.y)
                rows[w.label.text]=w.key.text
            end
        end
        return d,rows
    end
    local function dismiss(d,k)
        d:OnKeyboard(k,1)
        assert(not d.shown and not s.help_dialog and s.cancelled_key==k)
        key(k,false)
        assert(not s.cancelled_key and not s.take and not s.drag and not s.command_request)
    end
    aim()
    key(1,true)
    assert(s.help_press)
    t.hover(1,1,false)
    key(1,false)
    assert(not s.help_press and not s.help_dialog)
    local d,rows=show()
    assert(rows["Show item actions"]=="Ins" and rows["Open container / confirm"]=="Enter")
    assert(rows["Previous window / page"]=="PgUp" and rows["Next window / page"]=="PgDn")
    assert(rows["Rig / backpack transfer"]=="Shift+LMB" and rows["Transfer via focused window"]=="Alt+LMB")
    assert(rows["Move fullest ammo packet"]=="Shift+drag")
    assert(rows["Start selection on item"]=="[+drag" and rows["Toggle stack in group"]=="[+LMB")
    assert(rows["Select whole stacks"]=="Drag empty cell")
    assert(rows["Rotate stack or group"]=="R" and rows["Move group / Esc cancels"]=="Drag selection")
    assert(rows["Sort hovered grid"]=="Alt+Backspace" and rows["Repack backpack"]=="Ctrl+Backspace")
    assert(rows["Lock or unlock stack"]=="Ctrl+Alt+LMB" and rows["Edit container label"]=="Alt+RMB")
    d:OnKeyboard(210,1);d:OnKeyboard(210,2)
    assert(s.help_dialog==d and not s.command_dialog)
    dismiss(d,1)
    t.hide()

    local old={}
    for k,v in pairs(cfg) do old[k]=v end
    for id,v in pairs({shortcut_hints=false,key_actions=87,key_open=199,
        key_previous=207,key_next=-1,key_send=31,key_route=33,key_close=46,key_label=38,
        key_lock=38,key_sort=19,key_select=199,menu_navigation=false,window_actions=false,
        label_shortcut=false}) do
        local page=id:match("^key_") and "keys" or id=="label_shortcut" and "items" or "menus"
        cfg["inventory_tetris/"..page.."/"..id]=v
    end
    quick.rig_modifier,quick.container_modifier,sort.sort_modifier=3,0,2
    E.ui_mcm.display_key=function(k)
        if k==87 then return "Custom F11" end
        if k==199 then error("missing key map") end
        return "<!!!>"
    end
    t.loot(t.stash)
    local reused,custom=show()
    assert(d==reused and E.inventory_tetris_controls.hint(s.controls,"actions")=="")
    assert(custom["Show item actions"]=="Custom F11" and custom["Open container / confirm"]=="Home")
    assert(not custom["Toggle stack in group"] and custom["Select whole stacks"]=="Drag empty cell")
    assert(custom["Previous window"]=="End" and not custom["Next window"] and not custom["Next window / page"])
    assert(custom["Choose destination"]=="S" and custom["Cycle loot assignment"]=="F")
    assert(custom["Close all containers"]=="C" and custom["Edit container label"]=="L")
    assert(not custom["Sort grid or contents"] and not custom["Select action"] and not custom["Actions for ordinary items"])
    assert(custom["Rig / backpack transfer"]=="Ctrl+Shift+LMB" and not custom["Transfer via focused window"])
    assert(custom["Sort hovered grid"]=="Ctrl+Backspace" and not custom["Repack backpack"])
    dismiss(d,E.DIK_keys.DIK_ESCAPE)
    cfg["inventory_tetris/menus/shortcut_button"]=false
    assert(show()==d) -- unchanged until the next inventory session
    t.hide()
    assert(not d.shown and not d.state and not s.help_dialog)
    t.open()
    assert(not s.targets.rig.help.shown and not s.panes[true].help_w)
    t.hide()
    quick.rig_modifier,quick.container_modifier,sort.sort_modifier=1,4,4
    E.ui_mcm.display_key=nil
    for k,v in pairs(old) do cfg[k]=v end
    t.open()
    print("PASS shortcut overview, active MCM names, remapped clicks, sort precedence, pooled controls and dismissal")
    return show,dismiss
end
