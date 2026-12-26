-- Keep the CUSTOM behavior checks if MO2 left the old profile disabled.
return function(root,profile)
    local function path(name) return root.."/profiles/"..name.."/modlist.txt" end
    if profile=="CUSTOM" then
        local f=io.open(path(profile),"r")
        if f then
            local enabled=false
            for line in f:lines() do
                if line:sub(1,1)=="+" then enabled=true break end
            end
            f:close()
            if enabled then return path(profile) end
        end
        local recovered=io.open(path("CUSTOM Recovered"),"r")
        if recovered then
            recovered:close()
            print("Using CUSTOM Recovered for CUSTOM checks")
            return path("CUSTOM Recovered")
        end
    end
    return path(profile)
end
