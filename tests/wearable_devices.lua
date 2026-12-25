-- Load installed WD ownership, bracer and slot logic. Only attachments,
-- the device registrations and actor lookups are modeled.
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
    local old_id,old_sec=actor.object_id,actor.object
    function actor:object_id(id)
        local obj=objects[id]
        if obj and obj:parent()==self then return obj end
    end
    function actor:object(sec)
        for id,o in pairs(objects) do
            if o:section()==sec and self:object_id(id) then return o end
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
    return function()
        actor.object_id,actor.object=old_id,old_sec
        E.d_bracer,E.wd_slots=nil,nil
    end
end
