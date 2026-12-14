-- Directed, bounded, expiring exchanges. No files, URLs, executable payloads or broadcasts.
local _,Q=...
local C=Q.Card
local N={prefix='BC_RPC1'};C.net=N
local edition=Q.edition=='Retail' and 'R' or 'F'
local pending,queue,lastIncoming,lastOutgoing,offer,artPending
local serial=0
local function now() return Q.call(GetTime) or 0 end
local function safe() return not Q:SafetyActive() end
-- Forever has a native first-name + surname identity, not Name-Realm.
-- Accept the old hyphenated spelling only as an exact two-component alias.
local function foreverName(s)
 if not Q.safe(s) or type(s)~='string' or #s>100 or s:find('[%c|:]') then return end
 local a,b=s:match('^([^%s%-]+) ([^%s%-]+)$')
 if not a then a,b=s:match('^([^%s%-]+)%-([^%s%-]+)$') end
 if a and b then return a..' '..b end
end
local function peer(s)
 if edition=='F' then return foreverName(s)~=nil end
 return Q.safe(s) and type(s)=='string' and #s<=100 and #s>0 and not s:find('[%c%s|:]')
end
local function normalize(s)
 if edition=='F' then local n=foreverName(s);return n and n:lower() end
 if not peer(s) then return end
 local realm=Q.call(GetNormalizedRealmName) or Q.call(GetRealmName)
 if not s:find('-',1,true) and type(realm)=='string' and realm~='' then s=s..'-'..realm:gsub('%s','') end
 return s:lower()
end
local function blockedTable()
 local db=Q:DB();if not db then return {} end
 if type(db.cardBlacklist)~='table' then db.cardBlacklist={} end
 if edition=='F' and not N.blacklistMigrated then
  local moves={};for k in pairs(db.cardBlacklist) do local n=normalize(k);if n and n~=k then moves[k]=n end end
  for k,n in pairs(moves) do db.cardBlacklist[n]=db.cardBlacklist[k];db.cardBlacklist[k]=nil end
  N.blacklistMigrated=true
 end
 return db.cardBlacklist
end
local sentOffer
local recent={};local lastArt
local function rate(key,kind,delay)
 local t=now();local k=key..':'..kind;local count=0
 for id,stamp in pairs(recent) do if t-stamp>180 then recent[id]=nil else count=count+1 end end
 if recent[k] and t-recent[k]<delay then return false end
 if count>=256 and not recent[k] then return false end
 recent[k]=t;return true
end
function N.blocked(name) local k=normalize(name);return k and blockedTable()[k]~=nil or false end
function N.block(name)
 local k=normalize(name);if not k then return false,edition=='F' and 'Enter Firstname Surname (both names required).' or 'Enter a character name (Name-Realm for another realm).' end
 local b=blockedTable();local count=0;for _ in pairs(b) do count=count+1 end
 if count>=200 and not b[k] then return false,'Blacklist full (200). Unblock an entry first.' end
 b[k]=true
 if pending and pending.key==k then N.cancelInspect('Inspection cancelled: character blocked.') end;if queue and queue.key==k then queue=nil end
 if offer and offer.key==k then offer=nil end;if sentOffer and sentOffer.key==k then sentOffer=nil end
 if artPending and normalize(artPending.sender)==k then artPending=nil end
 return true,'Blocked '..k..'.'
end
function N.unblock(name) local k=normalize(name);if not k then return false end;blockedTable()[k]=nil;return true end
function N.blacklist() local out={};for k in pairs(blockedTable()) do if peer(k) then out[#out+1]=k end end;table.sort(out);return out end
function N.unit(unit)
 if not safe() or Q.call(UnitIsPlayer,unit)~=true then return end
 local guid=Q.call(UnitGUID,unit);local name,realm=Q.call(UnitFullName,unit)
 if not name then name,realm=Q.call(UnitName,unit) end
 if type(guid)~='string' then return end
 if edition=='F' then
  local full=Q.call(GetUnitName,unit,true)
  name=foreverName(full) or foreverName(name) or (type(name)=='string' and type(realm)=='string' and foreverName(name..' '..realm))
 else
  if not peer(name) then return end
  if type(realm)=='string' and realm~='' and not name:find('-',1,true) then name=name..'-'..realm:gsub('%s','') end
 end
 if not peer(name) then return end
 return {name=name,key=normalize(name),guid=guid,unit=unit}
end
local function same(p)
 local u=p and N.unit(p.unit);return u and u.key==p.key and u.guid==p.guid
end
local function messagingAPI(key,legacy)
 local fn=C_ChatInfo and C_ChatInfo[key]
 if edition=='F' and Q.safe(fn) and fn==nil then fn=legacy end
 if Q.safe(fn) and type(fn)=='function' then return fn end
end
local trace={tx=0,rx=0,requests=0,rejected=0}
local function send(to,body)
 if edition=='F' then to=foreverName(to) end
 if not N.ready or not safe() or not peer(to) or #body>240 then return false end
 local fn=messagingAPI('SendAddonMessage',SendAddonMessage)
 if type(fn)~='function' then return false end
 local ok,res=pcall(fn,N.prefix,body,'WHISPER',to)
 local accepted=ok and Q.safe(res) and (res==0 or res==true or (res==nil and edition=='F'))
 trace.lastSend=(not ok and 'Lua error') or (not Q.safe(res) and 'restricted') or (type(res)=='number' and tostring(res)) or (type(res)=='boolean' and tostring(res)) or 'nil'
 trace.lastRoute=to;trace.lastType=body:sub(1,1);trace.tx=trace.tx+1
 return accepted
end
local function nonce() serial=(serial+1)%100000;return ('%x-%x-%x'):format(math.floor(now()*1000),math.random(1,999999),serial) end
local function status(s) N.lastStatus=s;if N.onStatus then N.onStatus(s) else Q:Print(s) end end
function N.inspect(unit)
 if not safe() then return false,'Inspect outside combat and unsafe states.' end
 local p=N.unit(unit or 'target');if not p or p.guid==C.owner() then return false,'Target another player first.' end
 if N.blocked(p.name) then return false,'Character is on your Roleplay Card blacklist.' end
 if lastOutgoing and now()-lastOutgoing<3 then return false,'Wait three seconds between requests.' end
 if not N.ready then N.register() end
 lastOutgoing=now();p.nonce=nonce();p.untilTime=now()+24;p.parts={};p.next=1;p.count=0
 pending=p;offer=nil;artPending=nil
 if not send(p.name,'Q:'..edition..':'..p.nonce) then pending=nil;return false,'Addon messaging unavailable (send result '..(trace.lastSend or 'not attempted')..').' end
 status('Requesting Roleplay Card from '..p.name..'...');return true,p
end
function N.requestArt()
 if not offer or not same(offer) or offer.untilTime<now() or not safe() then return false,'Inspect the character again first.' end
 if offer.asked then return false,'Artwork already requested for this inspection.' end
 if not send(offer.name,'A:'..edition..':'..offer.nonce) then return false,'Artwork request could not be sent.' end
 offer.asked=true;status('Artwork requested. The owner may arrange external sharing manually.');return true
end
function N.receive(prefix,msg,channel,sender)
 if not Q.safe(prefix) or prefix~=N.prefix then return end
 trace.rx=trace.rx+1
 if not safe() or not Q.safe(msg) or not Q.safe(channel) or channel~='WHISPER' or not peer(sender) or type(msg)~='string' or #msg>240 then trace.rejected=trace.rejected+1;trace.lastReject='restricted, invalid channel or invalid sender/payload';return end
 trace.lastSender=sender
 local key=normalize(sender);if not key or N.blocked(sender) then trace.rejected=trace.rejected+1;trace.lastReject='blocked or invalid sender';return end
 local typ,ed,id,rest=msg:match('^([QDAUX]):([FR]):([%x%-]+)(.*)$')
 if not typ or ed~=edition or #id>40 then trace.rejected=trace.rejected+1;trace.lastReject='invalid packet or edition';return end
 if typ=='Q' and rest=='' then
  trace.requests=trace.requests+1
  if queue or (lastIncoming and now()-lastIncoming<3) or not rate(key,"card",4) then return end
  lastIncoming=now();local text=C.public()
  if not text then send(sender,'U:'..edition..':'..id);return end
  local data=C.hex(text);local parts={};for i=1,#data,180 do parts[#parts+1]=data:sub(i,i+179) end
  queue={name=sender,key=key,nonce=id,parts=parts,next=1,text=text,at=now(),untilTime=now()+22};return
 elseif typ=='A' and rest=='' then
  if not sentOffer or sentOffer.key~=key or sentOffer.nonce~=id or sentOffer.untilTime<now() or sentOffer.asked or C.public()~=sentOffer.text then return end
  local v=C.decode(sentOffer.text);if not v or not v.art or v.art=='' then return end
  if (lastArt and now()-lastArt<10) or not rate(key,'art',120) then return end
  lastArt=now();sentOffer.asked=true;artPending={sender=sender,asset=v.art};if N.onArtwork then N.onArtwork(sender,v.art) else Q:Print(sender..' requests optional artwork '..v.art..'. Arrange sharing manually if desired.') end;return
 end
 local p=pending
 if not p or p.nonce~=id or p.key~=key or p.untilTime<now() or not same(p) then trace.rejected=trace.rejected+1;trace.lastReject='no matching active request, sender, or target';return end
 if typ=='U' and rest=='' then pending=nil;status('No published Roleplay Card available.');return end
 if typ~='D' then return end
 local ix,total,part=rest:match('^:(%d+):(%d+):([0-9a-f]+)$');ix,total=tonumber(ix),tonumber(total)
 if not ix or not total or total<1 or total>34 or ix<1 or ix>total or #part>180 or #part%2~=0 or (p.total and p.total~=total) then pending=nil;status('Invalid or interrupted card transfer.');return end
 if p.parts[ix] then
  if p.parts[ix]~=part then pending=nil;status('Conflicting card packet. Retry inspection.') end
  return
 end
 p.total=total;p.parts[ix]=part;p.count=p.count+1;p.next=p.count+1
 status(('Receiving Roleplay Card from %s (%d/%d)...'):format(p.name,p.count,total))
 if p.count==total then
  pending=nil;local raw=C.unhex(table.concat(p.parts));local v=raw and C.decode(raw)
  if not v then status('Invalid card received. Check matching addon versions.');return end
  p.untilTime=now()+120;offer=p;status('Card received.')
  if N.onCard then N.onCard(v,p) end
 end
end
function N.tick()
 if not pending and not queue and not offer and not sentOffer then return end
 if not safe() then N.cancel('Inspection interrupted by combat or a restricted state. Retry when safe.');return end
 if pending and (pending.untilTime<now() or not same(pending)) then local expired=pending.untilTime<now();local pendingCount=pending.count or 0;pending=nil;status(expired and (pendingCount>0 and 'Card transfer timed out (incomplete response). Retry manually.' or 'Card request timed out. No reply; addon absent, unavailable or incompatible. Retry manually.') or 'Target changed or became unavailable. Select the player and inspect again.') end
 if offer and (offer.untilTime<now() or not same(offer)) then offer=nil end
 if sentOffer and sentOffer.untilTime<now() then sentOffer=nil end
 local q=queue;if not q then return end
 if q.untilTime<now() then queue=nil;return end
 if q.at>now() then return end
 -- Revalidate immediately before every packet; waiting ticks need no projection.
 if N.blocked(q.name) or C.public()~=q.text then queue=nil;return end
 local body=('D:%s:%s:%d:%d:%s'):format(edition,q.nonce,q.next,#q.parts,q.parts[q.next])
 if not send(q.name,body) then queue=nil;return end
 q.next=q.next+1;q.at=now()+.25
 if q.next>#q.parts then queue=nil;sentOffer={key=q.key,nonce=q.nonce,text=q.text,untilTime=now()+120} end
end
function N.diagnostics()
 return (N.ready and 'Messaging registered' or 'Messaging not registered')..' | '..(pending and ('Receiving '..(pending.next-1)..'/'..(pending.total or '?')) or 'No pending request')..' | '..(N.lastStatus or 'No request yet')..' | TX '..trace.tx..' RX '..trace.rx..' requests '..trace.requests..' rejected '..trace.rejected..' | last send '..(trace.lastType or '-')..' to '..(trace.lastRoute or '-')..' result '..(trace.lastSend or '-')..' | last sender '..(trace.lastSender or '-')..' | last rejection '..(trace.lastReject or '-')
end
function N.cancelInspect(reason)
 local wasPending=pending~=nil;pending=nil;offer=nil
 if wasPending and reason then status(reason) end
end
function N.cancel(reason) N.cancelInspect(reason or 'Inspection cancelled. Retry / inspect target.');queue=nil;sentOffer=nil;artPending=nil end
function N.artRequest() local a=artPending;artPending=nil;return a end
function N.register()
 N.ready=false
 local fn=messagingAPI('RegisterAddonMessagePrefix',RegisterAddonMessagePrefix)
 if not fn then return false end
 local ok,res=pcall(fn,N.prefix)
 if not ok or not Q.safe(res) then return false end
 local verify=messagingAPI('IsAddonMessagePrefixRegistered',IsAddonMessagePrefixRegistered)
 local confirmed=verify and Q.call(verify,N.prefix)==true
 N.ready=(res==true or res==0 or res==1 or (edition=='F' and res==nil and confirmed)) and (not verify or confirmed)
 return N.ready
end
local events=CreateFrame('Frame');for _,e in ipairs({'PLAYER_LOGIN','CHAT_MSG_ADDON','PLAYER_REGEN_DISABLED','PLAYER_LOGOUT'}) do pcall(events.RegisterEvent,events,e) end
events:SetScript('OnEvent',function(_,e,...) if e=='PLAYER_LOGIN' then N.register() elseif e=='CHAT_MSG_ADDON' then N.receive(...) elseif e=='PLAYER_REGEN_DISABLED' then N.cancel('Inspection interrupted by combat. Retry when safe.') else N.cancel() end end)
local elapsed=0;events:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt;if elapsed>=.1 then elapsed=0;N.tick() end end)
