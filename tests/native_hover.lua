-- Exercise GAMMA's section and ID caches with another add-on's footer
-- already installed. No engine objects or native windows are created.
return function(E,upstream,method,execute)
    local src=upstream("G.A.M.M.A. Guns Have No Condition","scripts/ui_item.script")
    local ui={
        ini_sys={r_string_ex=function(_,sec,key) assert(key=="description") return sec end},
        gc=function(s) return "DESC "..s end,
        build_desc_header=function(_,_,s) return "HEADER "..s end,
        build_desc_footer=function(_,_,s) return s.." OTHER" end
    }
    E.ui_item=ui
    execute(method(src,"get_obj_desc")..method(src,"get_sec_desc")..method(src,"item_description"),
        setmetatable(ui,{__index=E}),"GAMMA description cache")
    return function()
        local old,lookup=E.game,E.SYS_GetParam
        local translated={}
        for _,kind in ipairs({"gear","pouches","backpacks"}) do
            for line in io.lines("gamedata/configs/text/eng/st_inventory_tetris_"..kind..".xml") do
                local id,value=line:match('id="(.-)"><text>(.-)</text>')
                if id then translated[id]=value end
            end
        end
        E.game={translate_string=function(k) return assert(translated[k],k) end}
        E.SYS_GetParam=function(t,sec,key,default)
            if key=="inv_name_short" and not sec:match("^equ_") then return "st_"..sec:gsub("rig_","") end
            return lookup(t,sec,key,default)
        end
        E.inventory_tetris_tooltip.install_native()
        local obj={section=function() return "it_rig_assault_mk2" end,id=function() return 900 end}
        local desc=ui.get_obj_desc(obj)
        assert(desc:find("HEADER DESC it_rig_assault_mk2 OTHER",1,true)==1)
        assert(select(2,desc:gsub("Compatible pouches",""))==1,desc)
        assert(desc:find("Either side") and desc:find("Right only.*Medical pouch"))
        assert(not desc:find("Utility") and not desc:find("Left only"))
        assert(ui.get_obj_desc(obj)==desc)
        local reverse=ui.get_sec_desc("it_pouch_medical")
        assert(reverse:find("Compatible gear") and reverse:find("Either side.*Smersh%-AK"))
        assert(reverse:find("Left only.*Field Mk II.*Right only.*Assault Mk II"))
        assert(not reverse:find("Patrol") and not reverse:find("medkit") and reverse:find("\\n",1,true))
        assert(ui.get_sec_desc("it_pouch_medical")==reverse)
        assert(ui.get_sec_desc("it_rig_patrol")=="DESC it_rig_patrol OTHER")
        assert(ui.get_sec_desc("wpn_ak")=="DESC wpn_ak OTHER")
        assert(ui.get_sec_desc("it_case_ammo")=="DESC it_case_ammo OTHER")
        -- A second environment represents GAMMA with native pictures.
        -- Its positioning dialog is deliberately a one-pixel anchor.
        local old_icons=E.utils_xml.get_icons_texture
        E.utils_xml.get_icons_texture=function(sec) return sec end
        local cls={}
        local native=upstream("Obriens_GAMMA_Overhaul_v1.6.2_FOMOD","scripts/utils_ui.script")
        local runtime=setmetatable({
            UIInfoItem=cls,stats_table={},sync_cursor=function() end,
            ui_item={get_sec_name=tostring,get_obj_name=tostring,
                get_obj_desc=function() return "original description" end,
                get_sec_desc=function() return "original description" end},
            ini_sys={r_float_ex=function() return 1 end},IsItem=function()return false end,
            round_100=tostring,game={translate_string=tostring}
        },{__index=E})
        for _,id in ipairs({"Update","Show","Pass","Reset","Sync_H","Sync_Y","Sync_Finale"}) do
            execute(method(native,"UIInfoItem:"..id),runtime,"GAMMA native info "..id)
        end
        function cls:GetType() return "none" end
        local update=cls.Update
        function cls:Update(...)
            update(self,...)
            return "chained"
        end
        obj.weight=function() return 1 end
        local api=setmetatable({utils_ui={UIInfoItem=cls}},{__index=E})
        setfenv(assert(loadfile("gamedata/scripts/inventory_tetris_tooltip.script")),api)()
        local sheet={}
        api.ui_itm_details={UIItemSheet=sheet}
        function sheet:Reset(obj)
            self.CC,self.xml,self.rows,self.lines={other=true},{},{},0
            return "original"
        end
        function sheet:AddText(xml,kind,offset,title)
            assert(xml==self.xml and kind=="text_b_l" and offset==0)
            self.rows[#self.rows+1]=title
        end
        function sheet:AddContainer(xml,kind,offset,list)
            assert(xml==self.xml and kind=="cont" and offset==0)
            return list
        end
        function sheet:AddLine(xml,offset)
            assert(xml==self.xml and offset==0)
            self.lines=self.lines+1
        end
        api.install_native()
        api.install_native()
        local rig={section=function() return "it_rig_smersh" end}
        assert(sheet:Reset(rig)=="original" and sheet.CC.other and sheet.lines==1)
        assert(sheet.rows[1]=="Compatible pouches" and #sheet.CC.it_compatible_both==7)
        sheet:Reset(obj)
        assert(sheet.rows[2]:find("Right only") and sheet.CC.it_compatible_right[1]=="it_pouch_medical")
        sheet:Reset("it_pouch_medical")
        assert(sheet.rows[1]:find("Compatible gear") and sheet.rows[2]:find("Left only"))
        sheet:Reset("it_rig_scout")
        assert(sheet.lines==2 and sheet.rows[1]:find("Left only") and sheet.rows[2]:find("Right only"))
        assert(table.concat(sheet.CC.it_compatible_left,",")=="it_pouch_small,it_pouch_tall")
        assert(table.concat(sheet.CC.it_compatible_right,",")=="it_pouch_medical,it_pouch_utility")
        sheet:Reset("it_rig_gunner")
        assert(sheet.lines==1 and sheet.rows[1]:find("Left only"))
        assert(table.concat(sheet.CC.it_compatible_left,",")=="it_pouch_advanced,it_pouch_tall")
        sheet:Reset("it_rig_field_mk2")
        assert(sheet.lines==1 and sheet.rows[1]:find("Left only"))
        assert(table.concat(sheet.CC.it_compatible_left,",")=="it_pouch_medical,it_pouch_utility")
        sheet:Reset("it_rig_type56")
        assert(sheet.lines==0 and not sheet.CC.it_compatible_left)
        sheet:Reset("wpn_ak")
        assert(sheet.lines==0 and not sheet.CC.it_compatible_both)
        E.inventory_tetris_profiles.hover_config().details_icons=false
        sheet:Reset(rig)
        assert(#sheet.rows==0)
        E.inventory_tetris_profiles.hover_config().details_icons=true
        print("PASS Details chains native Reset, both directions, side-specific rows, reuse and LTX toggle")
        local xml=E.CScriptXmlInit()
        xml:ParseFile("inventory_tetris.xml")
        local info=setmetatable({dialog=xml:InitStatic("tile"),frame=xml:InitStatic("tile")},{__index=cls})
        for _,k in ipairs({"name","weight","value","note","desc","stats_dialog","ammo"}) do
            info[k]=xml:InitStatic("tile")
        end
        info.desc.AdjustHeightToText=function() end
        info.timer,info.delay=0,0
        info.dialog.w,info.dialog.h=1,1
        info.frame.w,info.frame.ox,info.frame.oy=384,27,184
        local root=xml:InitStatic("tile")
        info.it_preview={width=218,height=362,ui={root=root}}
        assert(info:Update(nil,"it_rig_smersh")=="chained")
        assert(info.desc.text=="original description" and not info.ammo.shown)
        local pool=assert(info.it_compatibility)
        assert(not info.it_compat_failed and pool.root.shown and pool.root.draw_parent==info.dialog)
        assert(pool.labels[1].text=="Compatible pouches" and #pool.icons==7)
        assert(root.shown and root.x>=411+E.inventory_tetris_profiles.tooltip_config().preview_gap)
        local created,height=pool.root.draw_count,info.frame.h
        assert(height>300)
        for i=1,1000 do info:Update(nil,"it_rig_smersh") end
        assert(pool.root.draw_count==created and info.frame.h==height)
        info:Update(obj)
        assert(not pool.root.shown and info.frame.h==300)
        info:Update(obj)
        assert(pool.labels[2].text:find("Right only") and not pool.icons[4].shown)
        assert(pool.icons[3].texture=="it_pouch_medical")
        info:Update(nil,"it_pouch_medical")
        info:Update(nil,"it_pouch_medical")
        assert(pool.labels[1].text:find("Compatible gear") and pool.labels[2].text:find("Left only"))
        local expected={it_rig_smersh=true,it_rig_field_mk2=true,it_rig_assault_mk2=true,it_rig_scout=true,
            it_pack_runner=true,it_pack_courier=true,equ_small_pack=true,it_pack_orderly=true,
            equ_small_military_pack=true,equ_military_pack=true,it_pack_marksman=true}
        for i=1,11 do
            local icon=pool.icons[i]
            assert(icon.shown and expected[icon.texture],icon.texture)
            expected[icon.texture]=nil
        end
        assert(not next(expected))
        info:Update(nil,"wpn_ak")
        info:Update(nil,"wpn_ak")
        assert(not pool.root.shown and info.frame.h==300)
        info.frame.w,info.frame.h,info.frame.ox,info.frame.oy=1024,760,0,0
        info:Update(nil,"wpn_ak")
        assert(not root.shown,"native tooltip covered on narrow layout")
        info:Update()
        assert(root.shown and not pool.root.shown)
        local cell={ID=330,section="tool",cell=xml:InitStatic("tile")}
        local record={compact={id=330,sec="tool",text="32%"}}
        local panel={cell={cell},indx_id={[330]=1},inventory_tetris_state={native={[cell]=record}}}
        info.owner={mode="inventory",item_info=info,CC={actor_bag=panel}}
        info.it_preview=nil
        info.frame.w,info.frame.h=384,300
        local tool={id=function()return 330 end,section=function()return "tool" end,weight=function()return .12 end}
        assert(info:Update(tool)=="chained")
        local small=assert(info.it_inspection)
        assert(small.root.shown and small.label.text=="32%" and info.frame.h==366)
        assert(info.desc.text=="original description" and not pool.root.shown)
        info:Update(tool)
        assert(info.frame.h==366)
        info:Update(nil,"it_rig_smersh")
        assert(not small.root.shown and info.frame.h==300)
        info:Update(nil,"it_rig_smersh")
        assert(pool.root.shown and pool.height==height)
        info:Update()
        assert(not pool.root.shown and info.frame.h==300)
        print("PASS native hover transition from condition inspection to compatibility icons and back to empty")
        E.utils_xml.get_icons_texture=old_icons
        print("PASS native icon rows, mixed sides, reuse, cursor placement, full frame avoidance and cleanup")
        E.game.translate_string=function() error("translation failure") end
        assert(ui.get_sec_desc("it_rig_smersh")=="DESC it_rig_smersh OTHER")
        E.game,E.SYS_GetParam=old,lookup
        print("PASS GAMMA section and object hover caches, chained footer, localized side lists and fallback")
    end
end
