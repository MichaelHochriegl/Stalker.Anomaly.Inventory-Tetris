-- Minimal ALife model. A transfer only queues an event. The test owns
-- event order, loss, online status, server IDs and the UI refresh clock.
return function(E,actor,objects,ruck,fire,slots)
    local world={queue={},boxes={},server={},tags={},serial=5000,online=false,released=0}
    local function register(obj,owner)
        local id=obj:id()
        world.server[id]={id=id,parent_id=owner and owner:id() or 65535,section_name=function()return obj:section()end}
        obj.owner=owner
        function obj:parent() return self.owner end
        local mass=obj.weight and obj:weight() or 0
        function obj:weight() return mass end
        function obj:set_weight(v) mass=v end
    end
    for _,obj in ipairs(ruck) do register(obj,actor) end
    function world:spawn(obj)
        assert(not self.server[obj:id()])
        register(obj)
        self:pickup(obj)
        return obj
    end
    function world:spawn_loot(obj,owner)
        assert(not self.server[obj:id()] and self.boxes[owner:id()]==owner)
        register(obj,owner)
        owner.children[obj:id()]=obj
        return self.server[obj:id()]
    end
    if slots then
        if slots[13] then register(slots[13],actor) end
        function actor:move_to_ruck(o)
            assert(slots[13]==o)
            if world.refuse_slot then return end
            slots[13]=nil
            ruck[#ruck+1]=o
            fire("actor_item_to_ruck",o)
        end
        function actor:move_to_slot(o,i)
            assert(i==13 and not slots[i] and o:parent()==self)
            if world.refuse_slot then return end
            for n,v in ipairs(ruck) do
                if v==o then
                    table.remove(ruck,n)
                    slots[i]=o
                    fire("actor_item_to_slot",o)
                    return
                end
            end
            error("item not in ruck")
        end
        function actor:make_item_active(o)
            if world.refuse_slot then return end
            if slots[13] then self:move_to_ruck(slots[13]) end
            self:move_to_slot(o,13)
        end
    end
    local function request(self,item,target)
        assert(item:parent()==self and target~=self and (self==actor or target==actor
            or (world.boxes[self:id()]==self and world.boxes[target:id()]==target)))
        world.queue[#world.queue+1]={from=self,item=item,to=target}
    end
    function world:deliver(i)
        local e=assert(table.remove(self.queue,i or 1))
        local o=e.item
        assert(o:parent()==e.from)
        if e.from==actor then
            for n,v in ipairs(ruck) do if v==o then table.remove(ruck,n) break end end
        else
            e.from.children[o:id()]=nil
        end
        if e.to==actor then ruck[#ruck+1]=o else e.to.children[o:id()]=o end
        o.owner=e.to
        self.server[o:id()].parent_id=e.to:id()
        if e.to==actor or e.from==actor then fire(e.to==actor and "actor_on_item_take" or "actor_on_item_drop",o) end
        if e.to==actor and not self.defer_take_callback then fire("actor_on_item_take_from_box",e.from,o) end
        return o
    end
    function world:flush()
        while #self.queue>0 do self:deliver(#self.queue) end
    end
    function world:drop(o)
        assert(o:parent()==actor)
        for n,v in ipairs(ruck) do if v==o then table.remove(ruck,n) break end end
        o.owner=nil
        self.server[o:id()].parent_id=65535
        fire("actor_on_item_drop",o)
    end
    function world:pickup(o)
        assert(not o:parent())
        ruck[#ruck+1]=o
        o.owner=actor
        self.server[o:id()].parent_id=actor:id()
        fire("actor_on_item_take",o)
    end
    actor.transfer_item=request
    world.bounds={min={x=-900,y=-40,z=-630},max={x=900,y=260,z=630}}
    world.map,world.lv,world.gv=1,11,22
    world.maps={[22]=1,[33]=2,[44]=3}
    world.teleports,world.switches=0,0
    actor.position=function()return {x=0,y=25,z=0}end
    actor.level_vertex_id=function()return world.lv end
    actor.game_vertex_id=function()return world.gv end
    E.level.get_bounding_volume=function() return world.bounds end
    E.game_graph=function()return {
        valid_vertex_id=function(_,id)return world.maps[id]~=nil end,
        vertex=function(_,id)return {level_id=function()return assert(world.maps[id])end} end
    }end
    E.vec_set=function(p)return {x=p.x,y=p.y,z=p.z}end
    local function placed(pos,lv,gv)
        local b=world.bounds
        assert(pos~=b.min and pos.x==b.min.x and pos.z==b.min.z and pos.y==math.min(b.min.y+50,b.max.y-1))
        assert(lv==world.lv and gv==world.gv and world.maps[gv]==world.map)
    end
    E.alife_object=function(id) return world.server[id] end
    local public,routes,mounts={},{},{}
    world.locks={}
    world.label_keys={}
    E.se_save_var=function(id,_,name,value)
        if name=="inventory_tetris_label_key" then assert(world.server[id]);world.label_keys[id]=value;return end
        if name=="inventory_tetris_mount_key" then assert(world.server[id]);mounts[id]=value;return end
        if name=="inventory_tetris_lock_key" then assert(world.server[id]);world.locks[id]=value;return end
        if name=="inventory_tetris_route_key" then assert(world.server[id]);routes[id]=value;return end
        if name=="inventory_tetris_public_key" then assert(world.server[id]);public[id]=value;return end
        assert(world.server[id] and name=="inventory_tetris_storage_key")
        world.tags[id]=value
    end
    E.se_load_var=function(id,_,name)
        if name=="inventory_tetris_label_key" then return world.label_keys[id] end
        if name=="inventory_tetris_mount_key" then return mounts[id] end
        if name=="inventory_tetris_lock_key" then return world.locks[id] end
        if name=="inventory_tetris_route_key" then return routes[id] end
        if name=="inventory_tetris_public_key" then return public[id] end
        return world.tags[id]
    end
    E.alife_create=function(section,pos,lv,gv)
        if section=="it_storage_box" then placed(pos,lv,gv)
        else assert(section=="inv_backpack" and pos.y==25 and lv==world.lv and gv==world.gv) end
        world.serial=world.serial+1
        local id=world.serial
        local box={children={},id=function()return id end,section=function()return section end,transfer_item=request}
        function box:iterate_inventory_box(fn) for _,v in pairs(self.children) do fn(self,v) end end
        function box:is_inv_box_empty() return not next(self.children) end
        function box:inv_box_closed_status() return self.closed end
        function box:inv_box_closed(value) self.closed=value end
        function box:inv_box_can_take_status() return not self.restricted end
        function box:inv_box_can_take(value) self.restricted=not value end
        register(box)
        local se=world.server[id]
        se.position,se.m_level_vertex_id,se.m_game_vertex_id=pos,lv,gv
        world.boxes[id]=box
        if world.online then objects[id]=box end
        return world.server[id]
    end
    E.alife_release_id=function(id)
        assert(world.boxes[id] and world.boxes[id]:is_inv_box_empty(),"attempt to destroy a real item or loaded box")
        world.released=world.released+1
        fire("server_entity_on_unregister",world.server[id])
        world.boxes[id],objects[id],world.tags[id],world.server[id]=nil,nil,nil,nil
    end
    E.TeleportObject=function(id,pos,lv,gv)
        assert(world.boxes[id]:section()=="it_storage_box")
        placed(pos,lv,gv)
        local se=world.server[id]
        se.position,se.m_level_vertex_id,se.m_game_vertex_id=pos,lv,gv
        world.teleports=world.teleports+1
        objects[id]=nil
    end
    E.alife=function()return {
        level_id=function() return world.map end,
        get_children=function(_,se)
            assert(world.server[se.id]==se)
            local ids={}
            for id,child in pairs(world.server) do
                if child.parent_id==se.id then ids[id]=true end
            end
            return pairs(ids)
        end,
        set_switch_online=function(_,id,v)
            assert(v)
            if not objects[id] then world.woke=id end
            world.switches=world.switches+1
            if world.online then objects[id]=world.boxes[id] end
        end,
        set_switch_offline=function(_,id,v) world.boxes[id].pinned=not v end
    }end
    return world
end
