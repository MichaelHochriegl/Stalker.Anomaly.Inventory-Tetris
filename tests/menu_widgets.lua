-- The native property dispatcher and real editor run with mock X-Ray
-- widgets. The menu must close before a second modal dialog is opened.
return function(t)
    local E=t.E
    local native=E.CScriptXmlInit
    local original={E.class,E.super,E.CUIScriptWnd}
    E.ui_events.BUTTON_CLICKED=90
    E.DIK_keys.DIK_RETURN,E.DIK_keys.DIK_NUMPADENTER=28,156
    local base={}
    base.SetWndRect,base.SetAutoDelete,base.OnKeyboard=function()end,function()end,function()end
    function base:Register(w,key) self.elements[key]=w end
    function base:AddCallback(k,e,cb,d)
        assert(e==90 and self.elements[k])
        self.buttons[k]=function() cb(d) end
    end
    function base:ShowDialog() assert(not t.menu:IsShown()); self.shown=true end
    function base:HideDialog() self.shown=false end
    E.class=function(name)
        return function(parent)
            local cls=setmetatable({},{__index=parent,__call=function(proto)
                local d=setmetatable({buttons={},elements={}},{__index=proto})
                if parent.__init then parent.__init(d) end
                d:__init()
                return d
            end})
            E[name]=cls
        end
    end
    E.super,E.CUIScriptWnd=function() end,base
    E.CScriptXmlInit=function()
        local xml=native()
        xml.Init3tButton=xml.InitStatic
        function xml:InitEditBox(k,parent)
            local field=self:InitStatic(k,parent)
            function field:GetText() return self.text end
            function field:CaptureFocus(v) self.focus=v end
            return field
        end
        return xml
    end
    t.menu.label_context.addon("inventory_tetris_label_editor")
    t.menu.label_context.addon("inventory_tetris_action_menu")
    t.menu.label_context.addon("inventory_tetris_help")
    return function()
        E.CScriptXmlInit=native
        E.class,E.super,E.CUIScriptWnd=original[1],original[2],original[3]
        t.gui.it_label_dialog,t.gui.it_action_menu=nil,nil
        t.gui.it_help_dialog=nil
    end
end
