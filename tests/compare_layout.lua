-- Run with the path to an unmodified alpha.7.5 layout script.
local function load_layout(path)
    local env=setmetatable({},{__index=_G})
    setfenv(assert(loadfile(path)),env)()
    return env
end
local old=load_layout(assert(arg[1],"supply the original inventory_tetris_layout.script"))
local current=load_layout("gamedata/scripts/inventory_tetris_layout.script")
local seed=17002
local function random(n)
    seed=seed*16807%2147483647
    return seed%n+1
end
local function clone(t)
    local c={}
    for k,v in pairs(t) do c[k]=type(v)=="table" and clone(v) or v end
    return c
end
local compared,drops=0,0
local sizes={1,32,63,64,65,125,200,500,1000,1100}
local fields={"index","sec","w","h","x","y","rotated","rig","pocket","hip","manual","protected","excess"}
for trial=1,1000 do
    local n=sizes[(trial-1)%#sizes+1]
    local list,saved={},{}
    local cols,rows,rig,pockets=random(15)+4,random(12),random(5)-1,random(4)
    for i=1,n do
        local w,h=random(5)==1 and random(5) or 1,random(6)==1 and random(3) or 1
        local sec="item"..i
        local it={index=i,sec=sec,ids={i},w=w,h=h,fixed=random(40)==1}
        if random(7)==1 then it.ids[2]=n+i end
        if random(9)==1 then it.protected=true
        elseif trial%2==0 then it.protected=false end
        list[i]=it
        if random(4)==1 then
            saved[i]={sec=sec,w=w,h=h,x=random(cols),y=random(rows),rig=random(5)==1,
                pocket=random(7)==1,manual=random(2)==1,rotated=random(2)==1}
        end
    end
    if trial%3==0 then
        for i=n,2,-1 do
            local j=random(i)
            list[i],list[j]=list[j],list[i]
        end
    end
    local function run(module)
        local b=module.arrange(clone(list),cols,rows,clone(saved),rig,trial%4==0,pockets)
        module.project_drops(b,true)
        return b
    end
    local a,b=run(old),run(current)
    assert(#a.items==#b.items and #a.excess==#b.excess and a.draw_rows==b.draw_rows and a.draw_cols==b.draw_cols)
    for i,v in ipairs(a.items) do
        local u=b.items[i]
        for _,k in ipairs(fields) do
            if v[k]~=u[k] then error(("trial %d item %d field %s"):format(trial,i,k)) end
        end
        assert(#v.ids==#u.ids and v.ids[1]==u.ids[1] and v.ids[2]==u.ids[2])
    end
    for i,v in ipairs(a.excess) do assert(v.index==b.excess[i].index) end
    compared,drops=compared+#a.items,drops+#a.excess
end
print("PASS 1000 layouts, "..compared.." stacks, "..drops.." excess stacks in identical order")
