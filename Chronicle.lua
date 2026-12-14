local _,Q=...
local C=Q.Card;local J={};Q.Chronicle=J
local function records()
 local db=Q:DB();local owner=C.owner();if not db or not owner then return end;db.chronicle=db.chronicle or {};db.chronicle[owner]=db.chronicle[owner] or {};return db.chronicle[owner]
end
function J.list()return records() or {}end
local function bridge(name)local b=_G[name];return type(b)=='table' and b.version==1 and b.edition==Q.edition and b end
function J.sources()
 local out={};local b=bridge('BrokenCompassQuillBridge');if b and b.folkloreRecaps then for _,r in ipairs(Q.call(b.folkloreRecaps) or {})do out[#out+1]={kind='Adventure',id=r.id,title=r.title} end end
 b=bridge('BrokenCompassCampfireBridge');if b and b.chronicleSources then for _,r in ipairs(Q.call(b.chronicleSources) or {})do out[#out+1]={kind='Tale',id=r.id,title=r.title}end end
 return out
end
local function resolve(kind,id)for _,r in ipairs(J.sources())do if r.kind==kind and r.id==id then return r end end end
function J.add(title,body,peer,source)
 local a=records();title=C.clean(title,100);if not a or #a>=300 or title=='' or type(body)~='string' or not Q.safe(body) or #body>8000 or body:find('[%z\1-\8\11\12\14-\31\127|]') or body=='' then return nil,'Enter title and plain notes (300 entries; 8,000 bytes each).'end
 if peer and (peer.guid==C.owner() or type(peer.guid)~='string' or #peer.guid>128 or peer.guid:find('[%c%s]') or type(peer.name)~='string' or C.net.blocked(peer.name) or (Q.ProfileReader and Q.ProfileReader.ignored(peer.name))) then return nil,'Invalid or blocked character.'end
 if source and not resolve(source.kind,source.id) then return nil,'Source unavailable.'end
 local r={title=title,body=body,date=Q.call(time) or 0,zone=C.clean(Q.call(GetRealZoneText) or '',100),guid=peer and peer.guid,name=peer and peer.name,sourceKind=source and source.kind,sourceID=source and source.id}
 for _,old in ipairs(a)do if old.title==r.title and old.body==r.body and old.guid==r.guid and old.sourceKind==r.sourceKind and old.sourceID==r.sourceID then return nil,'Duplicate encounter.'end end
 a[#a+1]=r;return r
end
function J.text(r)
 local s=r.sourceKind and resolve(r.sourceKind,r.sourceID);local extra='';if r.guid then if Q.RelationshipJournal then extra=Q.RelationshipJournal.summary({guid=r.guid}) end;if Q.Exchange and Q.Exchange.references({guid=r.guid})~='' then extra=extra..'\nLinked local dossier available in inspector.' end end
 return r.title..' | '..(r.name or 'Solo / group')..' | '..r.zone..' | '..(date and date('%Y-%m-%d',r.date) or tostring(r.date))..'\n'..r.body..(r.sourceKind and ('\nSource: '..(s and s.title or '[Unavailable or restricted]')) or '')..extra
end
function J.summary(peer) local a={};for i=#J.list(),1,-1 do local r=J.list()[i];if r.guid==peer.guid and #a<8 then a[#a+1]=r.title..' | '..r.zone end end;return #a>0 and ('\nPrivate encounter history\n'..table.concat(a,'\n')) or '' end
local win
function Q:OpenChronicle()
 if self:SafetyActive() then return end
 if not win then win=Q.phaseWindow('The Chronicle','Keep an explicit local encounter journal. Target a player to link their GUID, or clear target for solo records. Link one current adventure or tale by source number.',{
 {'List / help',function(_,a)local out={};local peer=C.net.unit('target');for i,r in ipairs(J.list())do if a~='target' or (peer and r.guid==peer.guid) then out[#out+1]=i..'. '..J.text(r)end end;return 'Use target in right field to filter by selected character.',table.concat(out,'\n\n')end},
 {'List sources',function()local out={};for i,r in ipairs(J.sources())do out[#out+1]=i..'. '..r.kind..': '..r.title end;return 'Use source number when saving.',table.concat(out,'\n')end},
 {'Save encounter',function(n,a,s)local p=C.net.unit('target');if not p and Q.call(UnitExists,'target') then return 'Target a supported player or clear target for a solo encounter.' end;local src=a~='' and J.sources()[tonumber(a) or 0];if a~='' and not src then return 'Choose source number or leave blank.'end;local r,e=J.add(n,s,p,src);return r and 'Private encounter saved.' or e end},
 {'Read encounter',function(_,a)local r=J.list()[tonumber(a) or 0];return r and 'Local encounter.' or 'Choose record number.',r and J.text(r)end},
 {'Delete encounter',function(n,a)local i=tonumber(a);local r=J.list()[i or 0];if not r or r.title~=n then return 'Enter exact title and record number.'end;table.remove(J.list(),i);return 'Encounter deleted.'end},
 {'Inspect target',function()Q:InspectRoleplayCard('target');return 'Opened existing dossier and notes.'end},
 {'Relationships',function()if BrokenCompassConnected then BrokenCompassConnected.open('Relations');return 'Opened relationships.'end;return 'Hub unavailable.'end},
 {'Search titles',function(n)local out={};for i,r in ipairs(J.list())do if r.title:lower():find(n:lower(),1,true) then out[#out+1]=i..'. '..J.text(r)end end;return 'Local matches.',table.concat(out,'\n\n')end}})end;win:Show()
end
SLASH_BCCHRONICLE1='/bcchronicle';SlashCmdList=SlashCmdList or {};SlashCmdList.BCCHRONICLE=function()Q:OpenChronicle()end
