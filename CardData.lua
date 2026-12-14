-- Bounded data-only public card schema. Local selection IDs never enter the wire.
local _,Q=...
local C={};Q.Card=C
C.fields={'title','concept','abilities','inventory','conditions'}
C.themes={'Studio','Forest','Hall','Twilight','Stars','Ember','Mist','Midnight','Campfire','Wharf','Orgrimmar','Undercity','Silvermoon'}
C.borders={'Plain','Gold','Silver','Jade'}
C.lights={'Natural','Warm','Cool','Soft'}
C.poses={'Stand','Wounded','Ready','Wave','Bow','Salute','Talk','Laugh','Cheer','Dance','Kneel','Sit','Point','Flex','Roar','Sleep','Walk','Run','Draw Weapon','Cast'}
C.poseAnimations={Stand=0,Wounded=8,Ready=25,Wave=67,Bow=66,Salute=113,Talk=60,Laugh=70,Cheer=68,Dance=69,Kneel=115,Sit=97,Point=84,Flex=82,Roar=74,Sleep=100,Walk=4,Run=5,['Draw Weapon']=89,Cast=32}
local styles={border=C.borders,light=C.lights,pose=C.poses}
function C.artPath(id) if type(id)=='string' and #id<=48 and id:match('^[%w_%-]+$') then return 'Interface\\AddOns\\BrokenCompassPortraits\\'..id..'.tga' end end
local limits={name=80,title=80,hook=160,sheetTitle=80,concept=180,abilities=200,inventory=200,conditions=160,theme=16,angle=8,zoom=8,height=8,pan=8,pitch=8,poseframe=8,art=48,border=12,light=12,pose=12}
for i=1,3 do for k,n in pairs({title=80,body=220,credit=80,truth=32}) do limits['r'..i..k]=n end end
local keys={};for k in pairs(limits) do keys[#keys+1]=k end;table.sort(keys)
local function clean(s,n)
 if not Q.safe(s) or type(s)~='string' then return '' end
 s=s:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|T.-|t',''):gsub('|A.-|a',''):gsub('|H.-|h(.-)|h','%1'):gsub('|',''):gsub('[%c]',' '):gsub('%s+',' '):gsub('^%s+',''):gsub('%s+$','')
 if #s>n then local i=n;while i>0 and (s:byte(i+1) or 0)>=128 and (s:byte(i+1) or 0)<192 do i=i-1 end;s=s:sub(1,i) end
 return s
end
C.clean=clean
local function bounded(v,lo,hi) v=tonumber(v);if v and v==v and v>=lo and v<=hi then return v end end
local function valid(k,s)
 if type(s)~='string' or clean(s,limits[k])~=s then return false end
 if styles[k] then for _,x in ipairs(styles[k]) do if s==x then return true end end;return false end
 if k=='angle' then return bounded(s,-180,180)~=nil elseif k=='zoom' then return bounded(s,.5,2)~=nil elseif k=='height' or k=='pan' then return bounded(s,-1,1)~=nil
 elseif k=='pitch' then return bounded(s,-45,45)~=nil
 elseif k=='poseframe' then local n=bounded(s,-1,10000);return n~=nil and n%1==0 and tostring(n)==s
 elseif k=='theme' then for _,t in ipairs(C.themes) do if t==s then return true end end;return false
 elseif k=='art' then return s=='' or s:match('^[%w_%-]+$')~=nil end
 return true
end
local function encodeCanonical(v)
 if type(v)~='table' then return end
 for k,s in pairs(v) do if not limits[k] or not valid(k,s) then return end end
 if not v.name or v.name=='' or not v.angle or not v.zoom or not v.height or not v.theme then return end
 for i=1,3 do local n=0;for _,k in ipairs({'title','body','credit','truth'}) do if v['r'..i..k]~=nil then n=n+1 end end;if n~=0 and n~=4 then return end end
 local out={'BCR1'};for _,k in ipairs(keys) do if v[k]~=nil then out[#out+1]=k..'='..v[k] end end
 local s=table.concat(out,'\n');if #s<=3000 then return s end
end
-- Legacy poseframe is accepted only when reading older cards; never emit it.
function C.encode(v)
 if type(v)~='table' or v.poseframe~=nil then return end
 return encodeCanonical(v)
end
function C.decode(s)
 if type(s)~='string' or #s>3000 or s:sub(1,5)~='BCR1\n' then return end
 local v={};for l in (s:sub(6)..'\n'):gmatch('(.-)\n') do local k,x=l:match('^(%w+)=(.*)$');if not k or not limits[k] or v[k]~=nil or not valid(k,x) then return end;v[k]=x end
 if encodeCanonical(v)==s then v.poseframe=nil;return v end
end
function C.hex(s) return (s:gsub('.',function(x)return ('%02x'):format(x:byte()) end)) end
function C.unhex(s) if type(s)~='string' or #s>6000 or #s%2~=0 or s:find('[^0-9a-f]') then return end;return (s:gsub('..',function(x)return string.char(tonumber(x,16)) end)) end
local function bridge(name) local b=_G[name];if type(b)=='table' and b.version==1 and b.edition==Q.edition then return b end end
function C.sheets() local b=bridge('BrokenCompassQuillBridge');return b and Q.call(b.cardSheets) or {} end
function C.rumors() local b=bridge('BrokenCompassCampfireBridge');return b and Q.call(b.cardRumors) or {} end
local function profileKey()
 local p=type(TRP3_API)=='table' and TRP3_API.profile
 if type(p)=='table' then
  local id=Q.call(p.getPlayerCurrentProfileID);if type(id)=='string' and id~='' then return id end
  local ch=Q.call(p.getPlayerCharacter);if type(ch)=='table' and type(ch.profileID)=='string' then return ch.profileID end
  return nil -- Unknown profile: no publication while identity cannot be verified.
 end
 return ''
end
function C.owner() local id=Q.call(UnitGUID,'player');if type(id)=='string' and id~='' then return id end end
-- Personal observations are local SavedVariables only; never part of a card,
-- a portable design, the companion bridges or the wire protocol.
C.noteMax=4000
local function noteIdentity(peer)
 local owner=C.owner();local id=type(peer)=='table' and peer.guid
 if not Q.safe(owner) or not Q.safe(id) or type(owner)~='string' or type(id)~='string' or owner=='' or id=='' or owner==id or #id>128 or id:find('[%c%s]') then return end
 return owner,id
end
function C.getNote(peer)
 local owner,id=noteIdentity(peer);local db=Q:DB();if not owner or not db then return '' end
 local all=db.privateCardNotes;local mine=type(all)=='table' and all[owner];local v=type(mine)=='table' and mine[id]
 return type(v)=='string' and v or ''
end
function C.setNote(peer,value)
 local owner,id=noteIdentity(peer);local db=Q:DB()
 if not owner or not db or not Q.safe(value) or type(value)~='string' or #value>C.noteMax*4 then return false end
 -- Native edit boxes enforce the character limit; enforce it here too, counting UTF-8 leading bytes.
 local _,count=value:gsub('[^\128-\191]','');if count>C.noteMax then return false end
 if type(db.privateCardNotes)~='table' then db.privateCardNotes={} end
 local all=db.privateCardNotes;if type(all[owner])~='table' then all[owner]={} end
 all[owner][id]=value~='' and value or nil;return true
end
-- One active identity per game character. Publication is never portable.
C.maxCards=30
local function blank() return {fields={},rumors={},angle=0,zoom=1.5,height=0,theme='Studio'} end
function C.library()
 local id=C.owner();local db=Q:DB();if not id or not db then return end
 if type(db.roleplayCards)~='table' then db.roleplayCards={} end
 local old=db.roleplayCards[id]
 if type(old)~='table' or type(old.cards)~='table' then
  old=type(old)=='table' and old or {}
  -- Migrate the original draft; require fresh publication under the new identity model.
  local d=type(old.draft)=='table' and old.draft or blank()
  db.roleplayCards[id]={cards={{id=1,draft=d}},active=1,nextID=2,onboarded=old.onboarded}
 end
 -- Remove obsolete frozen-frame settings without touching other draft data.
 for _,r in ipairs(db.roleplayCards[id].cards) do
  if type(r.draft)=='table' then r.draft.poseframe=nil end
 end
 return db.roleplayCards[id]
end
function C.record()
 local l=C.library();return l and l.cards[l.active]
end
local function clear(r) if r then r.published=nil;r.profile=nil;r.stamp=nil end end
local function invalidate(l)
 for _,r in ipairs(l.cards) do clear(r) end
 if C.net then C.net.cancel() end
end
function C.switch(index)
 local l=C.library();if not l or not l.cards[index] then return false,'Card unavailable.' end
 if index~=l.active then invalidate(l);l.active=index end
 return true
end
function C.cardLabel(r) local n=r and clean(r.draft.name,80) or '';return n~='' and n or 'New card' end
local function add(d)
 local l=C.library();if not l or #l.cards>=C.maxCards then return false,'Card limit reached (30). Delete one first.' end
 invalidate(l);l.cards[#l.cards+1]={id=l.nextID,draft=d};l.nextID=l.nextID+1;l.active=#l.cards;return true
end
function C.newCard() return add(blank()) end
function C.duplicate()
 local r=C.record();if not r then return false,'No card available.' end
 local d=blank();for _,k in ipairs({'name','title','hook','theme','angle','zoom','height','pan','pitch','art','sheet','border','light','pose'}) do d[k]=r.draft[k] end
 for _,k in ipairs(C.fields) do d.fields[k]=r.draft.fields[k] and true or nil end
 for i,id in ipairs(r.draft.rumors) do d.rumors[i]=id end
 return add(d)
end
function C.deleteCard()
 local l=C.library();if not l or #l.cards<=1 then return false,'Keep at least one card. Edit it or create another first.' end
 invalidate(l);table.remove(l.cards,l.active);l.active=math.min(l.active,#l.cards);return true
end
-- A portable design is intentionally not a public dossier or an ownership grant.
-- Companion selections and artwork identifiers must be chosen locally again.
local portable={name=true,title=true,hook=true,theme=true,angle=true,zoom=true,height=true,pan=true,pitch=true,border=true,light=true,pose=true}
local function applyStyle(v,d)
 if d.pan~=nil and tonumber(d.pan)~=0 then v.pan=string.format('%.2f',tonumber(d.pan) or 0) end
 if d.pitch~=nil and tonumber(d.pitch)~=0 then v.pitch=string.format('%.0f',tonumber(d.pitch) or 0) end
 for k,list in pairs(styles) do if d[k] and d[k]~=list[1] then v[k]=d[k] end end
end
function C.exportCard()
 local r=C.record();if not r then return end;local d=r.draft
 local v={name=clean(d.name,80),title=clean(d.title,80),hook=clean(d.hook,160),theme=d.theme,angle=string.format('%.0f',tonumber(d.angle) or 0),zoom=string.format('%.2f',tonumber(d.zoom) or 1.5),height=string.format('%.2f',tonumber(d.height) or 0)}
 applyStyle(v,d);local s=C.encode(v);return s and 'BCP1'..s:sub(5)
end
function C.decodeDesign(s)
 if type(s)~='string' or #s>3000 or s:sub(1,5)~='BCP1\n' then return false,'Paste a BCP1 card design.' end
 local v=C.decode('BCR1'..s:sub(5));if not v then return false,'Invalid card design.' end
 for k in pairs(v) do if not portable[k] then return false,'Design contains unsupported fields.' end end
 local d=blank();for k,x in pairs(v) do d[k]=({angle=true,zoom=true,height=true,pan=true,pitch=true})[k] and tonumber(x) or x end
 return d
end
function C.importCard(s)
 local d,msg=C.decodeDesign(s);if not d then return false,msg end;return add(d)
end
function C.project(d)
 if type(d)~='table' or type(d.fields)~='table' or type(d.rumors)~='table' then return end
 local v={name=clean(d.name,80),title=clean(d.title,80),hook=clean(d.hook,160),theme=d.theme,angle=string.format('%.0f',tonumber(d.angle) or 0),zoom=string.format('%.2f',tonumber(d.zoom) or 1),height=string.format('%.2f',tonumber(d.height) or 0),art=clean(d.art,48)}
 applyStyle(v,d);if v.name=='' then return end
 local profile=profileKey();if profile==nil then return end
 local stamp={profile}
 if d.sheet then
  local b=bridge('BrokenCompassQuillBridge');local s=b and Q.call(b.cardSheet,d.sheet);if type(s)~='table' then return end
  stamp[#stamp+1]=tostring(d.sheet)..':'..tostring(s.revision or 0)
  for _,k in ipairs(C.fields) do if d.fields[k] then local dest=k=='title' and 'sheetTitle' or k;v[dest]=clean(s[k],limits[dest]) end end
 end
 local b=bridge('BrokenCompassCampfireBridge');local seen={}
 if #d.rumors>3 then return end
 for i,id in ipairs(d.rumors) do
  if seen[id] then return end;seen[id]=true
  local r=b and Q.call(b.cardRumor,id);if type(r)~='table' or not ({Public=true,Retelling=true,Anonymous=true})[r.permission] then return end
  stamp[#stamp+1]=tostring(id)..':'..r.permission
  for _,k in ipairs({'title','body','credit','truth'}) do local dest='r'..i..k;v[dest]=clean(k=='credit' and r.permission=='Anonymous' and 'Anonymous' or r[k],limits[dest]) end
 end
 local text=C.encode(v);return text and v or nil,text,table.concat(stamp,'\n')
end
function C.preview()
 local r=C.record();if not r then return end
 local v,s,stamp=C.project(r.draft);if not v then return end;return v,s,tostring(C.owner()).."\n"..tostring(r.id).."\n"..stamp
end
function C.unpublish() local r=C.record();if r then r.published=nil;r.profile=nil;r.stamp=nil end end
function C.publish(reviewed,reviewedStamp)
 local r=C.record();local _,s,stamp=C.preview();local p=profileKey()
 if not r or not s or s~=reviewed or stamp~=reviewedStamp or p==nil then return false end
 r.published=s;r.profile=p;r.stamp=stamp;return true
end
function C.public()
 local r=C.record();if not r or not r.published then return end
 local _,s,stamp=C.preview();local p=profileKey()
 if not s or s~=r.published or stamp~=r.stamp or p==nil or p~=r.profile then C.unpublish();return end
 return s
end
function C.text(v)
 local out={v.name,v.title or '',v.hook or ''}
 for _,k in ipairs({'sheetTitle','concept','abilities','inventory','conditions'}) do if v[k] and v[k]~='' then out[#out+1]=('\n%s: %s'):format(({sheetTitle='Character sheet',concept='Concept',abilities='Abilities',inventory='Equipment',conditions='Conditions'})[k],v[k]) end end
 for i=1,3 do if v['r'..i..'title'] then out[#out+1]='\nRumor: '..v['r'..i..'title']..'\n'..v['r'..i..'body']..'\nCredit: '..v['r'..i..'credit']..' | '..v['r'..i..'truth'] end end
 if v.art and v.art~='' then out[#out+1]='\nOptional artwork ID: '..v.art end
 return table.concat(out,'\n')
end

-- Readable sections are projections of the received public card only.
function C.section(v,tab)
 if not v then return '' end
 if tab=='Overview' then local out={v.name,v.title or '',v.hook or ''};if C.artPath(v.art) then out[#out+1]='Optional artwork ID: '..v.art end;return table.concat(out,'\n\n') end
 if tab=='Character' then
  local out={};for _,k in ipairs({'sheetTitle','concept','abilities','inventory','conditions'}) do if v[k] and v[k]~='' then out[#out+1]=(({sheetTitle='Character sheet',concept='Concept',abilities='Abilities',inventory='Equipment',conditions='Conditions'})[k])..'\n'..v[k] end end
  return #out>0 and table.concat(out,'\n\n') or 'No character sheet details were published.'
 end
 if tab=='Rumors' then
  local out={};for i=1,3 do if v['r'..i..'title'] then out[#out+1]=v['r'..i..'title']..'\n'..v['r'..i..'body']..'\nCredit: '..v['r'..i..'credit']..' | '..v['r'..i..'truth'] end end
  return #out>0 and ('Rumors are not verified facts.\n\n'..table.concat(out,'\n\n')) or 'No rumors were published.'
 end
 return C.text(v)
end
