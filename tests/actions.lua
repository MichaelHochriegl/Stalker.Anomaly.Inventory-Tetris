return function(t)
    local E,a,store=t.E,t.a,t.store
    local restore=dofile("tests/menu_widgets.lua")(t)
    local cfg=t.menu.label_context.config
    local original={}
    for k,v in pairs(cfg) do original[k]=v end
    assert(cfg["inventory_tetris/keys/key_send"]==-1)
    local clean=E.inventory_tetris_controls.snapshot({
        check_opt_table=function(k) return k=="inventory_tetris/keys/key_actions" end,
        get=function(k)
            if k=="inventory_tetris/keys/key_actions" then return -1 end
            error("missing config")
        end})
    assert(clean.key_actions==0 and clean.key_open==28 and not clean.keys[210])
    t.open()
    local s=a.inventory_tetris_state
    local function aim(id)
        local it=assert(t.lookup(id))
        t.hover(it.x,it.y,E.inventory_tetris_layout.location(it))
    end
    local function tap(key)
        local d=s.command_dialog
        if d then d:OnKeyboard(key,1) else t.key(key,true) end
        if s.command_dialog then s.command_dialog:OnKeyboard(key,2) else t.key(key,false) end
        t.frame()
        return s.command_dialog
    end
    local function row(cmd,target)
        local d=assert(s.command_dialog)
        for i,r in ipairs(d.rows) do
            if r.cmd==cmd and (target==nil or r.target==target or
                (type(r.target)=="table" and (r.target.id==target or r.target.where==target))) then
                return i,r
            end
        end
    end
    local function select(cmd,target)
        local i,r=row(cmd,target)
        assert(i and not r.blocked,cmd.." "..tostring(target).." unavailable")
        s.command_dialog:choose(i)
        t.frame()
        return s.command_dialog
    end
    local function menu(id)
        aim(id)
        local d=assert(tap(210))
        assert(d.subject.id==id)
        return d
    end
    assert(s.controls.key_actions==210)
    local show_help,dismiss_help=dofile("tests/help.lua")(t)
    local serial,initial=t.world.serial,t.mass()
    local function click(d,i)
        d.clicked=assert(d.list_box:GetItemByIndex(i-1))
        d.click()
        assert(d.pending and not t.tx.busy())
        t.frame()
    end
    -- Reuse the native widget across pages without dispatching a stale row.
    local paged=menu(822)
    local rows={}
    for i=1,10 do rows[i]={text="Case "..i,blocked="Blocked "..i,cmd="target"} end
    E.inventory_tetris_action_menu.show(a,s,paged.subject,rows)
    click(paged,9)
    assert(paged.first==9 and paged.index==9)
    click(paged,2)
    assert(paged.index==10 and paged.clicked.textControl.text:find("Blocked 10"))
    tap(201)
    assert(paged.first==1 and paged.index==1)
    E.inventory_tetris_actions.cancel(s)
    rows=t.menu.label_context.right_click(t.objs[800])
    assert(rows.st_it_open and rows.st_it_label and rows.st_it_automatic and rows.st_it_preferred)
    assert(not rows.st_it_actions and rows.st_it_send and rows.other_mod)
    t.menu.clicked=rows.st_it_send
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    assert(not t.menu:IsShown() and not s.command_dialog)
    t.frame()
    local direct=assert(s.command_dialog)
    assert(direct.subject.id==800 and direct.subject.page=="send" and not row("send"))
    tap(E.DIK_keys.DIK_ESCAPE)
    assert(not s.command_dialog and not direct:IsShown())
    local init=t.gui.InitProperties
    t.gui.InitProperties=function() end
    rows=t.menu.label_context.right_click(t.objs[800],true)
    t.gui.InitProperties=init
    assert(rows.st_it_label and rows.st_it_preferred and not rows.st_it_actions)
    t.menu.clicked=assert(rows.st_it_send)
    t.menu.click()
    t.frame()
    assert(s.command_dialog.subject.page=="send")
    tap(E.DIK_keys.MOUSE_2)
    assert(not s.command_dialog and not t.tx.busy())
    s.controls.send_to=false
    rows=t.menu.label_context.right_click(t.objs[800])
    assert(rows.st_it_label and rows.st_it_open and not rows.st_it_send and not rows.st_it_actions)
    t.menu:OnHide()
    s.controls.send_to=true
    menu(800)
    assert(row("open") and row("label") and row("send") and row("route"))
    tap(208)
    assert(s.command_dialog.index==2)
    assert(s.command_dialog.list_box.selection==1)
    tap(28)
    local ed=assert(s.label_editor)
    ed.field:SetText("Trauma");ed.buttons.chip1();ed.buttons.apply();t.frame()
    assert(store.label(800,t.objs[800]:section()).name=="Trauma")
    menu(800)
    select("route")
    select("assign","preferred")
    assert(store.route(800,t.objs[800]:section())=="preferred")
    menu(822)
    select("send")
    assert(row("target",800) and row("target",814) and row("target",821) and not row("target",815))
    assert(t.world.serial==serial and not next(t.world.queue) and not t.tx.busy())
    tap(E.DIK_keys.DIK_ESCAPE)
    assert(row("send"))
    tap(E.DIK_keys.DIK_ESCAPE)
    assert(not s.command_dialog)
    rows=t.menu.label_context.right_click(t.objs[814])
    t.menu.clicked=assert(rows.st_it_send)
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    t.frame()
    click(s.command_dialog,assert(row("target",803)))
    t.settle()
    assert(store.record(803).items[814] and not t.lookup(814))
    menu(822)
    select("send")
    select("target",814)
    t.settle()
    assert(store.record(803).items[814] and store.record(814).items[822] and not t.lookup(822))
    t.hide();t.reload();t.open()
    assert(store.record(803).items[814] and store.record(814).items[822])
    local function point(w,id)
        for _,it in ipairs(w.board.items) do
            for _,member in ipairs(it.ids) do
                if member==id then
                    t.cursor(false,w.x+w.left+(it.x-.5)*w.dx,w.y+w.top+(it.y-.5)*w.dy)
                    return
                end
            end
        end
        error("missing window item "..id)
    end
    local win=E.inventory_tetris_window
    local function close() win.close(s);t.frame() end
    local function open(id)
        aim(id)
        tap(28);t.frame()
        local w=assert(s.window)
        assert(w.view.path[#w.view.path].id==id and w.board)
        return w
    end
    local function unchanged()
        assert(not t.tx.busy() and not next(t.world.queue) and store.record(814).items[822])
    end
    menu(803)
    select("lock")
    assert(store.pinned(803))
    rows=t.menu.label_context.right_click(t.objs[803])
    assert(rows.st_it_open and not rows.st_it_send and not rows.st_it_actions)
    t.menu:OnHide()
    menu(823)
    select("send")
    assert(not row("target",814))
    unchanged()
    E.inventory_tetris_actions.cancel(s)
    s.controls.show_unavailable=true
    menu(823);select("send")
    local blocked_idx,blocked=row("target",814)
    assert(blocked and blocked.blocked)
    s.command_dialog:choose(blocked_idx)
    unchanged()
    E.inventory_tetris_actions.cancel(s)
    s.controls.show_unavailable=false
    menu(803)
    select("lock")
    assert(not store.pinned(803))
    s.controls.nested_destinations=false
    menu(823);select("send")
    assert(not row("target",814))
    E.inventory_tetris_actions.cancel(s)
    s.controls.nested_destinations=true
    menu(823);select("send")
    local i=assert(row("target",814))
    E.inventory_tetris_actions.expire(s,814)
    s.command_dialog:choose(i)
    assert(not s.command_dialog)
    unchanged()
    -- Merely displaying a destination never requests a private box.
    -- Cancelling a pending wake releases the pin and must not retry later.
    local rec=store.record(814)
    local locker=rec.box
    t.world.online,t.world.woke,t.objs[locker]=false,nil,nil
    dismiss_help(show_help(),E.DIK_keys.DIK_ESCAPE)
    assert(not t.world.woke and not rec.pinned)
    unchanged()
    menu(823);select("send")
    assert(row("target",814) and not t.world.woke)
    select("target",814)
    assert(t.world.woke==locker and rec.pinned and s.command_dialog.subject.wait)
    tap(E.DIK_keys.DIK_ESCAPE)
    assert(not rec.pinned and not t.world.boxes[locker].pinned)
    tap(E.DIK_keys.DIK_ESCAPE)
    t.world.online,t.objs[locker]=true,t.world.boxes[locker]
    t.frame(3000)
    unchanged()
    assert(t.lookup(823))
    print("PASS action list reads offline storage without waking and cancels explicit wake")
    menu(803)
    select("sort")
    assert(not s.command_dialog and store.intact(store.record(803)))
    local parent=open(803)
    point(parent,814)
    tap(28);t.frame()
    local child=assert(s.window)
    assert(child~=parent and child.view.path[2].id==814)
    local px,cx=parent.x,child.x
    parent.x,child.x=570,590
    t.frame()
    dismiss_help(show_help(),E.DIK_keys.DIK_ESCAPE)
    assert(s.window==child and #s.windows==2)
    local help=show_help()
    point(child,822)
    dismiss_help(help,1)
    assert(s.window==child and not child.drag and not s.capture)
    unchanged()
    parent.x,child.x=px,cx
    t.frame()
    tap(201)
    assert(s.window==parent)
    tap(209)
    assert(s.window==child)
    point(child,822)
    tap(210);select("send")
    assert(row("target",803) and not row("target",814))
    select("target",821)
    t.settle()
    assert(store.record(821).items[822] and not store.record(814) and store.record(803).items[814])
    close()
    parent=open(803)
    parent.x,parent.y=715,10
    local sibling=open(821)
    point(sibling,822)
    tap(210);select("send")
    local _,r=row("target",803)
    assert(r.target.window==parent)
    select("target",803)
    t.settle()
    assert(store.record(803).items[822] and not store.record(821))
    close()
    parent=open(803)
    point(parent,822)
    t.key(2,true);t.key(2,false);t.frame()
    select("send");select("target",false)
    t.settle()
    assert(t.lookup(822) and not store.record(803).items[822])
    close()
    menu(822);select("send");select("target","pocket")
    t.settle()
    assert(E.inventory_tetris_layout.location(t.lookup(822))=="pocket")
    menu(822);select("send");select("target",false)
    t.settle()
    assert(E.inventory_tetris_layout.location(t.lookup(822))==false)
    assert(math.abs(t.mass()-initial)<.0001)
    t.hide()
    -- MCM bindings never overwrite a key
    -- already claimed by another command or the installed loadout mod.
    local binds={key_lock=38,key_label=38,key_sort=19,key_open=28,key_previous=201,
        key_close=46,key_send=31,key_route=33,key_next=209}
    for id,k in pairs(binds) do cfg["inventory_tetris/keys/"..id]=k end
    cfg["magazines/hotkeys/key_load_mag"]=209
    t.open()
    assert(s.controls.key_label==38 and s.controls.key_lock==0 and s.controls.key_sort==0 and s.controls.key_next==0)
    aim(800)
    t.key(38,true);t.frame()
    local editor=assert(s.label_editor)
    editor:OnKeyboard(38,2)
    editor.buttons.cancel()
    assert(not s.command_down and not s.command_dialog)
    cfg["inventory_tetris/keys/key_label"]=-1
    cfg["magazines/hotkeys/key_load_mag"]=nil
    t.hide();t.open()
    assert(s.controls.key_lock==38 and s.controls.key_next==209)
    aim(822)
    t.key(E.DIK_keys.DIK_LSHIFT,true);tap(38);t.key(E.DIK_keys.DIK_LSHIFT,false)
    assert(not store.pinned(822))
    t.key(38,true);t.key(38,true);t.frame();t.key(38,false);t.frame()
    assert(store.pinned(822))
    menu(822)
    assert(not row("send"))
    select("lock")
    assert(not store.pinned(822))
    aim(800)
    tap(33)
    assert((store.route(800,t.objs[800]:section()) or "manual")=="manual")
    open(803)
    tap(46)
    assert(not s.window)
    aim(823)
    tap(31)
    assert(row("target",814))
    t.hide()
    assert(not s.command_dialog and not t.tx.busy() and not next(t.world.queue))
    print("PASS action bindings, conflicts, modifiers, locks, held keys and cancelled menu")
    t.loot(t.stash)
    local src=t.gui.CC.npc_bag
    local function loose(id)
        src:Update()
        local ci=src.cell[src.indx_id[id]]
        t.cursor(true,src.st.ox+ci.cell.x+4,src.st.oy+ci.cell.y+4)
        src:Update()
        return ci.ID
    end
    local id=loose(804)
    t.hidden(id)
    assert(not tap(31))
    t.hidden(nil)
    t.gui:InitProperties(t.objs[id],"npc_bag")
    t.menu.clicked=assert(t.menu.entries.st_it_send)
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    t.frame()
    assert(s.command_dialog.subject.page=="send" and not row("send"))
    assert(row("target",814))
    t.veto(id)
    select("target",814)
    assert(not t.tx.busy() and t.stash.children[id] and not next(t.world.queue))
    t.veto(nil)
    local d=s.command_dialog
    d.clicked=d.list_box:GetItemByIndex(row("target",814)-1)
    d.click()
    assert(d.pending and not t.tx.busy())
    t.hidden(id)
    t.frame()
    assert(not s.command_dialog and not t.tx.busy() and t.stash.children[id])
    t.hidden(nil)
    assert(loose(id)==id)
    assert(tap(31))
    select("target",814)
    assert(t.tx.busy())
    for i=1,20 do
        t.world:flush()
        t.refresh()
        if not t.tx.busy() then break end
    end
    assert(not t.tx.busy() and store.record(814).items[id] and not t.stash.children[id] and not t.lookup(id))
    t.hide();t.reload();t.open()
    assert(store.record(803).items[814] and store.record(814).items[id] and store.intact(store.record(803)))
    t.hide()
    t.actor:transfer_item(t.objs[821],t.body)
    t.world:flush()
    t.loot(t.body)
    t.gui:InitProperties(t.objs[821],"npc_bag")
    t.menu.clicked=assert(t.menu.entries.st_it_open)
    t.U.UICellProperties.OnListItemDbClicked(t.menu)
    t.frame(300)
    local external=assert(s.window)
    external.x,external.y=715,10
    local aid=loose(808)
    assert(tap(31) and row("target",821))
    select("target",821)
    t.settle()
    assert(store.record(821).items[aid] and not t.lookup(aid) and t.body.children[821] and not t.notifications[aid])
    -- Disabling external withdrawal must also remove the player grid
    -- choices. The source must still be readable after cancellation.
    local external_cfg=E.inventory_tetris_profiles.external_config()
    external_cfg.allow_withdrawal=false
    point(external,aid)
    assert(tap(31) and not row("target",false) and not row("target",814))
    E.inventory_tetris_actions.cancel(s)
    external_cfg.allow_withdrawal=true
    point(external,aid)
    assert(tap(31) and row("target",814))
    select("target",814)
    t.settle()
    assert(store.record(814).items[aid] and not store.record(821) and not t.lookup(aid) and t.body.children[821])
    t.hide();t.reload()
    assert(store.intact(store.record(803)) and store.record(814).items[aid] and store.record(814).items[id])
    print("PASS action transfers inside a corpse and from a corpse window to a nested carried case")
    assert(not t.menu:IsShown())
    -- Reset the simulated loot panel as the engine does on leaving a body.
    src.hover.idx=false
    src.prof:Show(false)
    for name,v in pairs(original) do cfg[name]=v end
    restore()
    print("PASS action menu, nested destinations, expiry, locks, focus, closed and open transfers, hidden and vetoed loot")
end
