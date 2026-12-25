-- Run the installed menu's actual predicate passes, list assembly and
-- dialog reset. Only the screen controls and game resources are fakes.
return function(E,U,gui,window,method,execute,raw,upstream,overhaul)
    for _,name in ipairs({"Reset","FillList","AddItemToList","InitCallBacks"}) do
        execute(method(raw,"UICellProperties:"..name),U,name)
    end
    U.sync_cursor=function() end
    U.SetCursorPosition=function() end
    U.UICellProperties_item=function()
        local item=window()
        item.textControl=window()
        function item.textControl:AdjustWidthToText() self.w=#self.text*8 end
        function item:GetTextItem() return self.textControl end
        function item:AddIconField() return window() end
        return item
    end
    E.ui_events.LIST_ITEM_CLICKED=92
    function U.UICellProperties:AddCallback(name,event,callback,owner)
        if event==E.ui_events.LIST_ITEM_CLICKED then
            assert(name=="UICellProperties_list_view" and self==owner)
            self.click=function() callback(owner) end
        end
    end
    function U.UICellProperties:__init(owner)
        local menu=self
        self.owner,self.shown,self.PDW,self.H_L,self.W_L=owner,false,4,10,80
        self.file_item_main_sz,self.file_item_fn_sz={x=80,y=16},{x=80,y=16}
        self.form,self.frame,self.highlight,self.list_box=window(),window(),window(),window()
        function self.list_box:RemoveAll() self.rows={}; menu.entries={}; menu.clicked=nil end
        function self.list_box:GetSize() return #self.rows end
        function self.list_box:GetItemByIndex(i) return self.rows[i+1] end
        function self.list_box:GetSelectedItem() return menu.clicked end
        function self.list_box:SetSelectedIndex(i) self.selection=i end
        function self.list_box:AddExistingItem(item)
            table.insert(self.rows,item)
            if item.func then menu.entries[item.textControl.text]=item end
        end
        self:InitCallBacks()
    end
    local menu=setmetatable({},{__index=U.UICellProperties})
    menu:__init(gui)
    function U.UICellProperties:IsShown() return self.shown end
    function U.UICellProperties:HideDialog() self.shown=false end
    function U.UICellProperties:OnHide() self:HideDialog() end
    function U.UICellProperties:ShowDialog()
        assert(not self.shown and not menu:IsShown(),"attempt to replace a menu before it closes")
        self.shown=true
    end
    if overhaul then
        local function no() return false end
        local ini={line_exist=no,collect_section=no,r_float_ex=no,r_string_ex=no}
        local cmo=setmetatable({
            ini_file_ex=function() return ini end,IsOutfit=no,IsItem=no,IsArtefact=no,IsHeadgear=no,
            context_menu_overhaul_mcm={defaultConfig={group_related_actions=true,show_separators=true}},
            context_menu_overhaul_utils=setmetatable({},{__index=E})
        },{__index=E})
        local mod="context-menu-overhaul-1.4.2_2026-07-27"
        execute(upstream(mod,"scripts/context_menu_overhaul_utils.script"),cmo.context_menu_overhaul_utils,"menu helpers")
        execute(upstream(mod,"scripts/context_menu_overhaul.script"),cmo,"menu overhaul")
        E.ui_inventory.UIInventory.InitProperties=cmo.init_properties
        U.UICellProperties.FillList=cmo.fill_list
        U.UICellProperties.AddItemToList=cmo.add_item_to_list
    end
    return menu
end
