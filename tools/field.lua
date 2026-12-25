-- Original procedural artwork for Inventory Tetris. Output is a P7 RGBA raster.
-- Use a fixed seed so that the scuffs never crawl between frames or builds.
local ffi=require("ffi")
local min,max,floor,abs,exp=math.min,math.max,math.floor,math.abs,math.exp
local rand=math.random
math.randomseed(40186)
local width,height=arg[1]=="field" and 2048 or 1024,1024
local pixels=ffi.new("uint8_t[?]",width*height*4)
local noise=ffi.new("float[?]",512*512)
for i=0,512*512-1 do noise[i]=rand()*2-1 end
local function sample(x,y) return noise[(y%512)*512+x%512] end
local function mix(a,b,t) return a+(b-a)*t end
local function grain(x,y,p)
    x,y=x/p,y/p
    local i,j=floor(x),floor(y)
    return mix(mix(sample(i,j),sample(i+1,j),x-i),
               mix(sample(i,j+1),sample(i+1,j+1),x-i),y-j)
end
local function byte(v) return max(0,min(255,v)) end
local function pixel(x,y,l,rust,alpha)
    local i=(y*width+x)*4
    pixels[i],pixels[i+1],pixels[i+2]=byte(l+rust),byte(l),byte(l-rust*.7)
    pixels[i+3]=byte(alpha)
end

-- Irregular scratches, some with a catch of light on one edge.
local wear=ffi.new("float[?]",width*height)
for n=1,width*height/390 do
    local x,y=rand()*width,rand()*height
    local angle=rand()^2*math.pi*(rand()<.5 and -1 or 1)
    local dx,dy=math.cos(angle),math.sin(angle)
    local shade=rand()*95-40
    local len=5+rand()^6*180
    for i=1,len do
        x,y=x+dx,y+dy+(rand()-.5)*.24
        if x<0 or y<0 or x>=width or y>=height-1 then break end
        local pos=floor(y)*width+floor(x)
        local m=shade*rand()*math.sin(i*math.pi/len)
        wear[pos],wear[pos+width]=m,-.55*m
    end
end

local function panel(ox,oy,w,h,kind)
    for j=0,h-1 do
        for i=0,w-1 do
            local x,y=ox+i,oy+j
            local a,b=min(i,w-i-1),min(j,h-j-1)
            local d=min(a,b)
            local dust=grain(x,y,2)*.24+grain(x,y,5)*.24+grain(x,y,19)*.28+grain(x,y,57)*.32
            local oxid=max(0,grain(x+120,y,36)+dust*.45-.3)
            local fine=sample(x,y)
            local nick=wear[y*width+x]
            local light,rust,alpha=0,0,255
            if kind=="steel" then
                local hot=exp(-((i/w-.12)^2+(j/h+.16)^2)*4)
                light=116+hot*61+dust*60+fine*14+nick+grain(x,y,230)*23+grain(x/12,y,2)*8
                rust=oxid*43+fine*3
                if b<12 or a<10 then
                    light=(d<2 and 18 or d<4 and 178 or d<8 and 72 or d<9 and 206 or 55)+dust*103+fine*25
                    rust=rust+25
                elseif d<40 then
                    light=light*(.6+.4*(d-10)/30)
                end
                -- Countersunk fasteners along the two narrow outer rails.
                if a<36 then
                    local u,v=a-24,b-26
                    local radius=math.sqrt(u*u+v*v)
                    if radius<10 then
                        local shine=(i==a and u or -u)+(j==b and v or -v)
                        local cut=abs(v+(i==a and -.45 or .65)*u)
                        light=radius>8 and 115+shine*8 or radius>6 and 14
                            or cut<1.4 and 26 or 133-shine*15
                        light=light+dust*46+fine*19
                        rust=rust+16
                    end
                end
            elseif kind=="band" or kind=="tab" then
                local tab=kind=="tab"
                local peel=grain(x,y,3)+dust*1.6+fine*.38
                local edge=min(a,b)-peel*3
                light=(tab and 162 or 135)+dust*85+fine*17+nick*1.5+grain(x/18,y,2)*14-32*(j/h)
                rust=oxid*55+max(0,peel)*11
                if peel>1.17 or edge<1 then light=light*.4 end
                if j==0 then light=195+fine*32+dust*88 end
                if j>=h-2 then light=light*.29 end
                if tab then
                    -- Ragged, slanted end of the painted legend, no rectangular badge.
                    alpha=255*min(1,(w-i-28*j/h+peel*9)/6,(min(i,b)+peel*3)/3)
                end
            else
                local mini=kind=="cells"
                if mini then a,b=min(i%32,31-i%32),min(j%32,31-j%32);d=min(a,b) end
                -- Dark woven liners in pressed metal recesses.
                local weave=(((x+y)%8<4 and 1 or -1)+((x-y)%8<4 and 1 or -1))
                local top=mini and j%32 or j
                local depth=mini and 4 or 17
                local occlusion=1-.50*exp(-d/depth)-.23*exp(-top/depth)
                light=(108+weave*6+dust*44+fine*13+nick*.55)*occlusion
                rust=oxid*22
                if not mini then
                    local lip=kind=="small" and 4 or 7
                    if d<lip then
                        local lit=i==d or j==d
                        light=(d==0 and 12 or d==1 and (lit and 228 or 160)
                            or d==lip-1 and 9 or d==lip-2 and (lit and 32 or 168) or 96)
                        light=light+dust*97+fine*24+nick
                        rust=rust+max(0,dust+.23)*38
                    end
                end
            end
            pixel(x,y,light,rust,alpha)
        end
    end
end

if arg[1]=="field" then
    panel(0,0,width,height,"steel")
else
    panel(0,0,512,288,"gear")
    panel(512,0,512,288,"gear")
    panel(0,288,1024,192,"gear")
    panel(0,480,384,144,"gear")
    panel(384,480,160,144,"small")
    panel(544,480,160,144,"small")
    panel(704,480,320,144,"small")
    panel(0,624,1024,40,"band")
    panel(0,664,1024,40,"band")
    panel(0,704,256,64,"tab")
    panel(256,704,256,64,"tab")
    panel(512,704,512,64,"band")
    panel(0,768,1024,256,"cells")
end
io.write("P7\nWIDTH ",width,"\nHEIGHT ",height,"\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n",
    ffi.string(pixels,width*height*4))
