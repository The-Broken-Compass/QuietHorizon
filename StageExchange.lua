-- Data-only portable packages. No Lua evaluation, no addon network messages.
local _,Q=...
local D=Q.StageData
local X={}
Q.Exchange=X
local MAX=100000
local function pack(v,depth)
    if depth>14 then error("Package too deep",0) end
    local t=type(v)
    if t=="boolean" then return v and "t" or "f" end
    if t=="number" then
        if v~=v or math.abs(v)>1e12 then error("Invalid number",0) end
        local n=string.format("%.12g",v);return "n"..#n..":"..n
    end
    if t=="string" then return "s"..#v..":"..v end
    if t=="table" then
        local keys={}
        for k in pairs(v) do
            if type(k)~="string" and type(k)~="number" then error("Invalid key",0) end
            keys[#keys+1]=k
        end
        if #keys>1000 then error("Too many fields",0) end
        table.sort(keys,function(a,b)
            if type(a)==type(b) then return a<b end
            return type(a)<type(b)
        end)
        local parts={"m",tostring(#keys),":"}
        for _,k in ipairs(keys) do parts[#parts+1]=pack(k,depth+1);parts[#parts+1]=pack(v[k],depth+1) end
        return table.concat(parts)
    end
    error("Unsupported data",0)
end
local function unpackData(text)
    local pos,nodes=1,0
    local function count()
        local colon=text:find(":",pos,true)
        if not colon or colon-pos>6 then error("Malformed size",0) end
        local raw=text:sub(pos,colon-1)
        if not raw:match("^%d+$") then error("Malformed size",0) end
        pos=colon+1
        return tonumber(raw)
    end
    local function nextValue(depth)
        nodes=nodes+1
        if nodes>16000 or depth>14 or pos>#text then error("Package exceeds limits",0) end
        local t=text:sub(pos,pos);pos=pos+1
        if t=="t" then return true elseif t=="f" then return false end
        local n=count()
        if t=="s" or t=="n" then
            if n>MAX or pos+n-1>#text then error("Truncated package",0) end
            local v=text:sub(pos,pos+n-1);pos=pos+n
            if t=="n" then
                local val=tonumber(v)
                if not val or val~=val or math.abs(val)>1e12 then error("Invalid number",0) end
                return val
            end
            return v
        elseif t=="m" then
            if n>1000 then error("Too many fields",0) end
            local out={}
            for i=1,n do
                local k=nextValue(depth+1)
                if (type(k)~="string" and type(k)~="number") or out[k]~=nil then error("Invalid field",0) end
                out[k]=nextValue(depth+1)
            end
            return out
        end
        error("Unknown data tag",0)
    end
    local v=nextValue(0)
    if pos~=#text+1 then error("Trailing data",0) end
    return v
end
local function checksum(s)
    local a,b=1,0
    for i=1,#s do a=(a+s:byte(i))%65521;b=(b+a)%65521 end
    return string.format("%04x%04x",b,a)
end
local function portableActor(a,i)
    a=D.actor(a)
    if not a then return nil end
    a.guid=nil
    if a.kind=="unit" and a.value~="player" then
        if a.fileID>0 then a.kind,a.value="file",a.fileID
        else return nil end
    end
    if not a.prop then a.name="Actor "..i end
    return a
end
local function normalize(kind,data)
    if type(data)~="table" then return nil end
    if kind=="Scene" then
        local scene=D.scene(data)
        scene.context=D.context() -- local links and labels never leave via export
        scene.comic={};scene.timeline.Caption=nil
        for _,key in ipairs(scene.keys) do key.caption=nil end
        for i=1,D.MAX_ACTORS do
            if scene.actors[i] then scene.actors[i]=portableActor(scene.actors[i],i) end
        end
        return scene
    elseif kind=="Template" then
        local scene=D.template(data)
        for i=1,D.MAX_ACTORS do if scene.actors[i] then scene.actors[i]=portableActor(scene.actors[i],i) end end
        return scene
    elseif kind=="Pose" then return D.pose(data)
    elseif kind=="Prop" then
        local a=portableActor(data,1)
        if a and a.prop and a.kind~="unit" then return a end
    elseif kind=="Camera" then return D.camera(data)
    elseif kind=="Lighting" then return D.light(data)
    elseif kind=="Wardrobe" then
        local a=D.actor({kind="unit",value="player",outfit=data.outfit,sheathed=data.sheathed})
        return {outfit=a.outfit,sheathed=a.sheathed}
    end
end
X.kinds={"Scene","Pose","Prop","Camera","Lighting","Wardrobe","Template"}
X.libraries={Scene="scenes",Pose="poses",Prop="props",Camera="cameras",Lighting="lighting",Wardrobe="wardrobes",Template="templates"}
function X.encode(kind,name,data)
    local valid=normalize(kind,data)
    name=D.name(name)
    if not valid or name=="" then return nil,"Choose valid data and enter a package name." end
    local ok,text=pcall(pack,{kind=kind,name=name,data=valid},0)
    if not ok or #text>MAX then return nil,"Package is too large or invalid." end
    return "QH1:"..checksum(text)..":"..text
end
function X.decode(text)
    if type(text)~="string" or #text>MAX+13 then return nil,"Package exceeds 100,000 bytes." end
    text=text:gsub("^%s+",""):gsub("%s+$","")
    local sum,payload=text:match("^QH1:(%x%x%x%x%x%x%x%x):(.*)$")
    if not sum or checksum(payload)~=sum:lower() then return nil,"Invalid QH1 prefix or checksum." end
    local ok,t=pcall(unpackData,payload)
    if not ok or type(t)~="table" or not X.libraries[t.kind] then return nil,"Malformed package." end
    local name=D.name(t.name);local d=normalize(t.kind,t.data)
    if name=="" or not d then return nil,"Invalid package content." end
    return {name=name,kind=t.kind,data=d}
end
function X.import(db,text)
    local p,err=X.decode(text)
    if not p then return nil,err end
    local l=D.library(db)[X.libraries[p.kind]]
    if #l>=D.MAX_SAVES then return nil,"Library full; remove a saved entry first." end
    local n=p.name
    local function exists(name)
        for _,e in ipairs(l) do if e.name==name then return true end end
    end
    if exists(n) then
        local suffix=2
        repeat n=D.name(p.name.." ("..suffix..")","Imported "..suffix);suffix=suffix+1 until not exists(n)
    end
    l[#l+1]={name=n,data=p.data}
    return p.kind.." imported as "..n..".",p
end
