-- Simulate only the stock r_line interface. Test the shipped files directly.
return function(name,extra)
    local sections,section={}
    for line in io.lines("gamedata/configs/"..name:gsub("\\","/")) do
        line=line:gsub(";.*","")
        local header=line:match("^%s*%[([^%]]+)%]")
        if header then
            section={}
            sections[header]=section
        else
            local key,value=line:match("^%s*([%w_]+)%s*=%s*(.*)")
            if key then section[#section+1]={key,value} end
        end
    end
    for header,entries in pairs(extra or {}) do
        sections[header]=sections[header] or {}
        for key,value in pairs(entries) do
            table.insert(sections[header],{key,value})
        end
    end
    return {section_exist=function(_,key) return sections[key]~=nil end,
        line_count=function(_,key) return #sections[key] end,
        r_line=function(_,key,i) return true,unpack(sections[key][i+1]) end}
end
