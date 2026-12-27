-- Load installed WD ownership, bracer, glowstick and slot logic. Model
-- engine services, actor lookups and the other device registrations.
return function(root,E,actor,objects)
    local base=root.."WearableDevices-v0.10.3/gamedata/scripts/"
    local file=io.open(base.."wd_slots.script","rb")
    if not file then return end
    file:close()
    local function noop() end
    local env=setmetatable({db=E.db},{__index=_G})
    local function module(name)
        local m=setmetatable({},{__index=env})
        env[name]=m
        setfenv(assert(loadfile(base..name..".script")),m)()
        return m
    end
    local old_id,old_sec,old_iter=actor.object_id,actor.object,actor.iterate_inventory
    function actor:object_id(id)
        local obj=objects[id]
        if obj and obj:parent()==self then return obj end
    end
    function actor:object(sec)
        for id,o in pairs(objects) do
            if o:section()==sec and self:object_id(id) then return o end
        end
    end
    function actor:iterate_inventory(fn)
        for id,o in pairs(objects) do
            if self:object_id(id) then fn(self,o) end
        end
    end
    local worn,slots=module("wd_worn"),module("wd_slots")
    env.wd_attach={new_bone_switch=function() return {show=noop} end}
    env.d_bracer_config={}
    env.wd_bare_wrist={update=function() return true end}
    env.wd_bracer_sleeve={stop=noop}
    local bracer=module("d_bracer")
    bracer.sync_attachment=bracer.is_worn
    slots.register_bracer(bracer.is_worn)
    local function device(sec,slot,bare)
        local owner=worn.new{item_section=sec,save_key=sec,on_attach=function()return true end,on_detach=noop}
        slots.register_device{id=sec,slot=slot,bare=bare,owner=owner,matches_section=function(s)return sec==s end,resync=noop}
    end
    device("wd_promin","forearm")
    device("wd_metro_watch","wrist",true)
    device("wd_vektor","wrist",true)
    E.d_bracer,E.wd_slots=bracer,slots
    local legacy=E.inventory_tetris_wrist.panel()
    assert(#legacy.order==3 and legacy.cols==legacy.bracer+legacy.forearm+legacy.wrist)
    env.wd_config={new=function() return {} end}
    env.wd_core={throttle=noop,register=noop}
    env.wd_exo={register_device=noop}
    env.wd_gui={register_device=noop,register_tab=noop,new_slider=noop}
    env.ini_sys={r_float_ex=function(_,_,_,default) return default end}
    env.wd_attach.new_driven_light=function() return {kill=noop} end
    env.wd_attach.get_visual_of=function(sec)
        return "devices\\dev_glowstick_glow"..sec:sub(#"device_glowstick"+1)
    end
    env.wd_attach.attach=function(desc) return desc.model~=nil end
    env.wd_attach.detach=noop
    module("d_glowstick").register()
    return function()
        actor.object_id,actor.object,actor.iterate_inventory=old_id,old_sec,old_iter
        E.d_bracer,E.wd_slots=nil,nil
    end
end
