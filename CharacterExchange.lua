-- Local-only, versioned character transfer. No executable input or provider writes.
local _,Q=...
local C=Q.Card;local X={limit=180000};Q.Exchange=X
local order={'card','name','title','background','sheet','fields','r1','r2','r3','t1','t2','t3'}
local limits={card=3000,name=80,title=80,background=8000,sheet=90000,fields=5,r1=32000,r2=32000,r3=32000,t1=32000,t2=32000,t3=32000}
local function bridge(n) local b=_G[n];return type(b)=='table' and b.version==1 and b.edition==Q.edition and b or nil end
local function quill() return bridge('BrokenCompassQuillBridge') end
local function fire() return bridge('BrokenCompassCampfireBridge') end
local function plain(s) return type(s)=='string' and not s:find('[%z\1-\8\11\12\14-\31\127|]') end
local function enc(kind,v)
 local out={kind..'\n'};for _,k in ipairs(order) do if v[k]~=nil then out[#out+1]=k..':'..#v[k]..':'..v[k]..'\n' end end
 local code=table.concat(out)..'END';if #code<=X.limit then return code end
end
local function decode(code)
 if not Q.safe(code) or type(code)~='string' or #code>X.limit then return nil,'Paste a complete transfer (180,000 bytes maximum).' end
 local kind=code:sub(1,4);if not ({BCP2=true,BCD1=true,BCC1=true})[kind] or code:sub(5,5)~='\n' then return nil,'Unknown Character Exchange format.' end
 local v,pos={},6
 while code:sub(pos)~='END' do
  local a,b,k,n=code:find('([%w]+):(%d+):',pos)
  if a~=pos or not limits[k] or v[k]~=nil or #n>6 then return nil,'Invalid transfer field.' end
  n=tonumber(n);if n>limits[k] or b+n>=#code or code:sub(b+n+1,b+n+1)~='\n' then return nil,'Invalid transfer length.' end
  v[k]=code:sub(b+1,b+n);pos=b+n+2
 end
 if enc(kind,v)~=code then return nil,'Noncanonical or damaged transfer.' end
 if kind=='BCD1' then
  for k in pairs(v) do if k~='name' and k~='title' and k~='background' then return nil,'Unexpected dossier field.' end end
 elseif not v.card or (kind=='BCP2' and (v.name or v.title or v.background or v.t1 or v.t2 or v.t3)) then return nil,'Invalid card or bundle fields.' end
 if (v.sheet and (not v.fields or not v.fields:match('^[01][01][01][01][01]$'))) or (v.fields and not v.sheet) then return nil,'Invalid card sheet selection.' end
 if kind=='BCD1' or v.background or v.name or v.title then
  if not v.name or v.name=='' or C.clean(v.name,80)~=v.name or not v.title or C.clean(v.title,80)~=v.title or not plain(v.background) or v.background=='' then return nil,'Invalid dossier information.' end
 end
 return v,kind
end
local function store()
 local db=Q:DB();local owner=C.owner();if not db or not owner then return end
 db.exchangeDossiers=type(db.exchangeDossiers)=='table' and db.exchangeDossiers or {}
 local s=db.exchangeDossiers[owner];if type(s)~='table' then s={records={},active=0};db.exchangeDossiers[owner]=s end
 return s
end
function X.dossiers() local s=store();return s and s.records or {} end
function X.selected() local s=store();return s and s.records[s.active] end
function X.cycle() local s=store();if s and #s.records>0 then s.active=s.active%#s.records+1 end;return X.selected() end
function X.saveDossier(name,title,background)
 local v={name=C.clean(name,80),title=C.clean(title,80),background=background};if not plain(background) or #background>8000 or background=='' or v.name=='' then return false,'Enter a name and plain-text dossier (max 8,000 bytes; no markup).' end
 local s=store();if not s or #s.records>=30 then return false,'Dossier library is full (30).' end
 s.records[#s.records+1]=v;s.active=#s.records;return true
end
function X.deleteDossier() local s=store();if not s or not s.records[s.active] then return false,'No dossier selected.' end;table.remove(s.records,s.active);s.active=math.min(s.active,#s.records);return true end
function X.linkTarget()
 local r=X.selected();local n=C.net;local p=n and n.unit('target')
 if not r or not p or not p.guid or p.guid==C.owner() or n.blocked(p.name) or (Q.ProfileReader and Q.ProfileReader.ignored(p.name)) then return false,'Select a dossier and an accessible other player.' end
 if r.guid==p.guid then r.guid=nil else for _,other in ipairs(X.dossiers()) do if other~=r and other.guid==p.guid then return false,'Another dossier is linked to this target. Unlink it first.' end end;r.guid=p.guid end;return true,r.guid and 'Linked to target locally.' or 'Link removed.'
end
function X.references(peer)
 local out={};for _,r in ipairs(X.dossiers()) do if r.guid and r.guid==peer.guid then out[#out+1]='Imported/authored local dossier (unverified)\n'..r.name..' | '..r.title..'\n'..r.background end end;return table.concat(out,'\n\n')
end
function X.entries() local b=fire();return b and b.exchangeEntries and b.exchangeEntries() or {} end
function X.export(kind,opts)
 opts=opts or {};local r=C.record();local d=r and r.draft;local v={}
 if kind=='BCD1' then
  local s=X.selected();if not s then return nil,'Save or select a dossier first.' end
  v={name=s.name,title=s.title,background=s.background}
 elseif kind=='BCP2' or kind=='BCC1' then
  v.card=C.exportCard();if not v.card then return nil,'Enter a valid card name and style first.' end
  if opts.sheet and not d.sheet then return nil,'Link a Quill sheet to the active card first.' end
  if opts.sheet and d.sheet then local b=quill();if not b or not b.exchangeSheet then return nil,'Quill is unavailable.' end;local err;v.sheet,err=b.exchangeSheet(d.sheet,kind=='BCP2' and d.fields or nil);if not v.sheet then return nil,err end;local mask={};for _,k in ipairs(C.fields) do mask[#mask+1]=d.fields[k] and '1' or '0' end;v.fields=table.concat(mask) end
  if opts.rumors then for i,id in ipairs(d.rumors) do local b=fire();if not b or not b.exchangeEntry then return nil,'Campfire is unavailable.' end;local err;v['r'..i],err=b.exchangeEntry(id);if not v['r'..i] then return nil,err end end end
  if kind=='BCC1' then
   if opts.dossier then local s=X.selected();if not s or s.name~=C.clean(d.name,80) then return nil,'Select a dossier with the same name as the active card.' end;v.name=s.name;v.title=s.title;v.background=s.background end
   local linked={};if opts.rumors then for _,id in ipairs(d.rumors) do linked[id]=true end end;for i,id in ipairs(opts.extra or {}) do if linked[id] then return nil,'An extra entry duplicates a linked rumor. Remove it first.' end;linked[id]=true;if i>3 then return nil,'Choose up to three extra entries.' end;local b=fire();if not b or not b.exchangeEntry then return nil,'Campfire is unavailable.' end;local err;v['t'..i],err=b.exchangeEntry(id);if not v['t'..i] then return nil,err end end
  end
 else return nil,'Unknown export type.' end
 local code=enc(kind,v);return code,not code and 'Transfer exceeds 180,000 bytes. Export fewer components.' or nil
end
-- Clipboard tools may add a UTF-8 BOM, Windows line endings or a final newline.
-- Only these transport changes are tolerated; the canonical length and schema checks still run.
function X.inspect(code)
 if Q:SafetyActive() then return nil,'Exchange outside combat.' end
 if not Q.safe(code) or type(code)~='string' or #code>2*X.limit+3 then return nil,'Paste a complete transfer (180,000 bytes maximum).' end
 code=code:gsub('^\239\187\191',''):gsub('[\r\n]+$','')
 -- Preserve already-valid length-prefixed payloads that contain CRLF in a body.
 if code:find('\r\n',1,true) and not decode(code) then code=code:gsub('\r\n','\n') end
 if code=='' then return nil,'Transfer is empty. Paste the entire import string.' end
 if #code>X.limit then return nil,'Transfer exceeds 180,000 bytes.' end
 local kindHint=code:sub(1,4)
 if (kindHint=='BCP2' or kindHint=='BCD1' or kindHint=='BCC1') and code:sub(-4)~='\nEND' then return nil,'Incomplete transfer: missing final END. Clear and paste the whole string.' end
 if type(code)=='string' and code:sub(1,5)=='BCP1\n' then local d=C.decodeDesign(code);local l=C.library();if not d then return nil,'Invalid BCP1 design.' end;if not l or #l.cards>=C.maxCards then return nil,'Card library is full.' end;return {kind='BCP1',entries={},name=d.name,card=code,summary='Card design: '..d.name..'\nNo sheet, tales or dossier.'} end
 local v,kind=decode(code);if not v then return nil,kind end
 local p={kind=kind,card=v.card,entries={},summary=''};local lines={kind..' | Local import only'}
 if v.card then local d=C.decodeDesign(v.card);local l=C.library();if not d then return nil,'Invalid card design.' end;if not l then return nil,'Card library unavailable; log into your character.' end;if #l.cards>=C.maxCards then return nil,'Card library is full (30). Delete an unwanted card first.' end;p.name=d.name;lines[#lines+1]='Card: '..d.name..' | '..(d.title or '')..' | '..d.theme..'\nInvitation: '..(d.hook or '')..'\nFraming: rotation '..tostring(d.angle)..', zoom '..tostring(d.zoom)..', height '..tostring(d.height)..', pan '..tostring(d.pan or 0)..', pitch '..tostring(d.pitch or 0)..'\nStyle: '..(d.border or 'Plain')..' / '..(d.light or 'Natural')..' / '..(d.pose or 'Stand');if v.name and v.name~=d.name then return nil,'Dossier name does not match card.' end end
 if v.background then local s=store();if not s or #s.records>=30 then return nil,'Dossier library is full.' end;p.dossier={name=v.name,title=v.title,background=v.background};lines[#lines+1]='Dossier: '..v.name..'\n'..v.background end
 if v.sheet then local b=quill();if not b or not b.exchangeInspectSheet then return nil,'Enable updated Wayward Quill for this sheet.' end;local s,e=b.exchangeInspectSheet(v.sheet);if not s then return nil,e end;p.sheet=v.sheet;p.sheetFields=s;p.mask=v.fields;lines[#lines+1]='Sheet: '..s.title..' (local copy; card field selection preserved)';local selected={};for i,k in ipairs(C.fields) do if v.fields:sub(i,i)=='1' then selected[#selected+1]=k end end;lines[#lines+1]='Selected card fields: '..(#selected>0 and table.concat(selected,', ') or 'none');for _,k in ipairs({'concept','abilities','inventory','conditions'}) do if s[k]~='' then lines[#lines+1]=k..': '..s[k] end end end
 local seen={}
 for _,key in ipairs({'r1','r2','r3','t1','t2','t3'}) do if v[key] then local b=fire();if not b or not b.exchangeInspectEntry then return nil,'Enable updated Campfire Tales for these entries.' end;local e,err=b.exchangeInspectEntry(v[key]);if not e then return nil,err end;if key:sub(1,1)=='r' and e.kind~='Rumor' then return nil,'Card rumors must be rumors.' end;if seen[e.id] then return nil,'Duplicate story in transfer.' end;seen[e.id]=true;p.entries[#p.entries+1]={code=v[key],rumor=key:sub(1,1)=='r'};lines[#lines+1]=e.kind..': '..e.title..' | '..e.author..' | '..e.permission..'\n'..e.body end end
 if #p.entries>0 and not fire().exchangeCapacity(#p.entries) then return nil,'Campfire journal has insufficient room.' end
 p.summary=table.concat(lines,'\n\n');return p
end
function X.import(code)
 local p,err=X.inspect(code);if not p then return false,err end
 local b,f=quill(),fire();local sheet,rumors,added=nil,{},{}
 local function rollback() if sheet then b.exchangeUndoSheet(sheet) end;for _,id in ipairs(added) do f.exchangeUndoEntry(id) end end
 if p.sheet then sheet,err=b.exchangeAddSheet(p.sheet);if not sheet then return false,err end end
 for _,e in ipairs(p.entries) do local id,msg=f.exchangeAddEntry(e.code);if not id then rollback();return false,msg end;added[#added+1]=id;if e.rumor then rumors[#rumors+1]=id end end
 if p.card then local ok,msg=C.importCard(p.card);if not ok then rollback();return false,msg end;local d=C.record().draft;d.sheet=sheet;d.rumors=rumors;if sheet then for i,k in ipairs(C.fields) do d.fields[k]=p.mask:sub(i,i)=='1' and true or nil end end end
 if p.dossier then X.saveDossier(p.dossier.name,p.dossier.title,p.dossier.background) end
 return true,'Imported local copies. Review a card before publishing; no provider profiles changed.'
end
