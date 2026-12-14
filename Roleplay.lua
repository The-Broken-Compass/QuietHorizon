-- Optional, local-only scene associations. No TRP3 queries, profile writes,
-- gameplay actions, or addon messages. Only cached identity fields are read.
local _,Q=...
local D=Q.StageData
local R={}
Q.RP=R
local function safe(v) return not (type(issecretvalue)=="function" and issecretvalue(v)) end
local function call(fn,...)
    if not safe(fn) or type(fn)~="function" then return nil end
    for i=1,select("#",...) do if not safe(select(i,...)) then return nil end end
    local ok,a,b=pcall(fn,...)
    if ok and safe(a) and safe(b) then return a,b end
end
local function tbl(v) return safe(v) and type(v)=="table" and v or {} end
local function plain(v,max)
    if not safe(v) or type(v)~="string" then return "" end
    v=v:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t",""):gsub("|A.-|a",""):gsub("|H.-|h(.-)|h","%1"):gsub("|",""):gsub("{/?[%w]+:[^}]*}",""):gsub("{/?[%w]+}",""):gsub("[%c]"," ")
    if #v>max then
        local n=max
        while n>0 and v:byte(n+1)>=128 and v:byte(n+1)<192 do n=n-1 end
        v=v:sub(1,n)
    end
    return (v:gsub("^%s+",""):gsub("%s+$",""))
end
local function bridge(name)
    local b=tbl(_G[name])
    if b.version==1 and b.edition==Q.edition then return b end
end
function R.status()
    return ("RP profile: %s  |  Quill: %s  |  Campfire: %s"):format(
        (type(tbl(_G.TRP3_API).profile)=="table" or Q.ProfileReader and Q.ProfileReader.available()) and "ready" or "off",
        bridge("BrokenCompassQuillBridge") and "ready" or "off",
        bridge("BrokenCompassCampfireBridge") and "ready" or "off")
end
local function projection(kind,id,parent,title,group,credit)
    local ref=D.ref({kind=kind,id=id,parent=parent})
    if not ref then return nil end
    ref.title=plain(title,100)
    if ref.title=="" then return nil end
    ref.group=plain(group,100);ref.credit=plain(credit,100)
    return ref
end
function R.key(ref) return ref.kind..":"..(ref.parent or "")..":"..ref.id end
function R.match(a,b)
    return a and b and a.kind==b.kind and a.id==b.id and (a.parent or "")== (b.parent or "")
end
function R.sources(kind)
    local out={}
    local function add(...)
        local v=projection(...)
        if v and #out<3000 then out[#out+1]=v end
    end
    if kind=="Campfire" then
        local b=bridge("BrokenCompassCampfireBridge")
        if not b then return out end
        -- The existing bridge honors permissions and returns permitted retellings.
        -- Never persist story body, private notes or raw identity of anonymous authors.
        local rows=call(b.horizonSources or b.sources)
        for _,x in ipairs(tbl(rows)) do
            if type(x)=="table" and (x.permission=="Public" or x.permission=="Retelling" or x.permission=="Anonymous") then
                add("Campfire",x.key,nil,x.title,x.kind,x.permission=="Anonymous" and "Anonymous" or x.author)
            end
        end
    else
        local b=bridge("BrokenCompassQuillBridge")
        if not b then return out end
        if type(b.horizonSources)=="function" then
            for _,x in ipairs(tbl(call(b.horizonSources,kind))) do
                if type(x)=="table" and x.kind==kind then add(kind,x.id,x.parent,x.title,x.group) end
            end
        else
            -- Legacy same-edition 0.13.0 schema: metadata only from local DB.
            -- No narrative, GM notes, character sheets, or player journal contents.
            local db=tbl(_G.StorytellersToolkitDB)
            if kind=="Quest" then
                for _,x in ipairs(tbl(db.quests)) do add(kind,x.id,nil,x.title,"Quest design") end
            elseif kind=="Recap" then
                for _,x in ipairs(tbl(call(b.recaps))) do add(kind,x.id,nil,x.title,"Public recap") end
            else
                for _,c in ipairs(tbl(db.campaigns)) do
                    if kind=="Campaign" then add(kind,c.id,nil,c.title,c.playthroughName)
                    else
                        local fields={Chapter="chapters",Scene="scenes",Encounter="encounters",Module="modules"}
                        for _,x in ipairs(tbl(c[fields[kind] or ""])) do add(kind,x.id,c.id,x.title,c.title) end
                    end
                end
            end
        end
    end
    return out
end
function R.resolve(ref)
    ref=D.ref(ref)
    if not ref then return nil end
    for _,r in ipairs(R.sources(ref.kind)) do if R.match(r,ref) then return r end end
end
function R.open(ref)
    local s=R.resolve(ref)
    if not s then return false,"Source unavailable, removed or no longer permitted." end
    local name=s.kind=="Campfire" and "BrokenCompassCampfireBridge" or "BrokenCompassQuillBridge"
    local b=bridge(name)
    if not b then return false,"Companion addon is unavailable." end
    if type(b.openHorizonSource)=="function" then
        local ok,err=call(b.openHorizonSource,s.kind,s.id,s.parent)
        return ok==true,err or (ok and nil or "Save or clear companion drafts before opening.")
    end
    if s.kind=="Quest" then
        local ok,err=call(b.openQuest,s.id)
        return ok==true,err
    end
    return false,"Install the optional companion update for direct navigation, or open the source manually."
end
local function trpIdentity(unit,expectedGUID)
    local ok,result=pcall(function()
        if unit~="player" and unit~="target" then return end
        if Q:SafetyActive() then return end
        local a=tbl(_G.TRP3_API)
        local raw
        if unit=="player" then raw=call(tbl(a.profile).getPlayerCurrentProfile)
        else
            if not expectedGUID or call(UnitGUID,"target")~=expectedGUID or call(UnitIsPlayer,"target")~=true then return end
            local n,realm=call(UnitFullName,"target")
            if type(n)~="string" or n=="" then return end
            if not realm or realm=="" then realm=call(GetNormalizedRealmName) end
            local id=n..(type(realm)=="string" and realm~="" and "-"..realm or "")
            local reg=tbl(a.register)
            if call(reg.isIDIgnored,id)==true or call(reg.isUnitIDKnown,id)==false then return end
            raw=call(reg.getUnitIDCurrentProfile,id)
            if type(raw)=="string" then raw=call(reg.getProfile,raw) end
            if type(raw)~="table" then
                local pid=tbl(call(reg.getUnitIDCharacter,id)).profileID
                if type(pid)=="string" then raw=call(reg.getProfile,pid) end
            end
        end
        if type(raw)~="table" or not safe(raw) then return end
        local p=tbl(raw.player);if not next(p) then p=raw end
        local ch=tbl(p.characteristics)
        local title=plain(ch.FT,100);if title=="" then title=plain(ch.TI,100) end
        local name=plain(plain(ch.FN,60).." "..plain(ch.LN,60),100)
        if name=="" then return end
        local st=tbl(p.character);return {name=name,title=title,role=plain(ch.CL,80),class=plain(ch.CL,80),race=plain(ch.RA,80),occupation=plain(ch.OC,100),currently=plain(st.CU,600),status=st.RP==1 and "IC" or st.RP==2 and "OOC" or "Unknown"}
    end)
    return ok and result or nil
end
function R.identity(unit,expectedGUID)
 if Q:SafetyActive() then return end
 local P=Q.ProfileReader
 if unit~='player' and (unit~='target' or not expectedGUID or call(UnitGUID,'target')~=expectedGUID or call(UnitIsPlayer,'target')~=true) then return end
 local name=P and P.unit(unit)
 if P and unit~='player' and name and P.ignored(name) then return end
 local v=trpIdentity(unit,expectedGUID); if v then v.provider='TRP3';return v end
 if P then return P.read(name,unit=='player') end
end
function R.reference(peer)
 local P=Q.ProfileReader;if not P or not peer or Q:SafetyActive() or (Q.Card and Q.Card.net.blocked(peer.name)) or P.ignored(peer.name) then return end
 -- Resolve against the currently accessible unit, never a similarly named target.
 local u=Q.Card.net.unit(peer.unit); if not u or u.guid~=peer.guid or u.key~=peer.key then return end
 local v
 if peer.unit=='target' then v=R.identity('target',peer.guid) end
 if not v then v=P.read(peer.name,false) end
 return v
end
function R.dossier(peer)
 local P=Q.ProfileReader;if not P or not peer or Q:SafetyActive() or Q.Card.net.blocked(peer.name) or P.ignored(peer.name) then return 'No accessible character reference.' end
 local text={P.text(R.reference(peer))}
 if Q.RelationshipJournal then local r=Q.RelationshipJournal.summary(peer);if r~='' then text[#text+1]=r end end
 if Q.Chronicle then local history=Q.Chronicle.summary(peer);if history~='' then text[#text+1]=history end end
 if Q.Exchange then local imported=Q.Exchange.references(peer);if imported~='' then text[#text+1]='\n'..imported end end
 for _,item in ipairs({{'BrokenCompassQuillBridge','Local adventure associations'},{'BrokenCompassCampfireBridge','Locally linked tales and rumors'}}) do
  local b=bridge(item[1]);local rows=b and call(b.characterReferences,peer.name) or {};text[#text+1]='\n'..item[2]
  for i,r in ipairs(tbl(rows)) do if i>12 then break end;text[#text+1]=plain(r,180) end
  if #rows==0 then text[#text+1]='None available.' end
 end
 return table.concat(text,'\n')
end
function R.linked(ref)
    local out={}
    if not R.resolve(ref) or not Q:DB() then return out end
    for i,e in ipairs(D.library(Q:DB()).scenes) do
        local c=type(e)=="table" and type(e.data)=="table" and D.context(e.data.context)
        if c and R.match(c.link,ref) then out[#out+1]={index=i,name=D.name(e.name,"Scene")} end
    end
    return out
end
-- Companion-facing local API, never exposes scene contents or source text.
QuietHorizonRPBridge={
    version=1,edition=Q.edition,
    linked=function(kind,id,parent) local ref=D.ref({kind=kind,id=id,parent=parent});return ref and R.linked(ref) or {} end,
    open=function(kind,id,parent)
        local ref=D.ref({kind=kind,id=id,parent=parent})
        if not ref or not R.resolve(ref) then return false,"Source is not available." end
        if not Q.OpenLinkedHorizon then return false,"Quiet Horizon is not ready." end
        return Q:OpenLinkedHorizon(ref)
    end,
}
