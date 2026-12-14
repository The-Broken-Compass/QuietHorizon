-- Shared, local-only hub. Each installed addon registers its own narrow adapter.
local addon,A=...
local G=_G
local H=G.BrokenCompassConnected
if not H then
 H={version=1,edition=A.edition,providers={}};G.BrokenCompassConnected=H
end
if H.version~=1 or H.edition~=A.edition then return end
local function safe(v) return not (type(issecretvalue)=='function' and issecretvalue(v)) end
local function clean(s,n)
 if not safe(s) or type(s)~='string' then return '' end
 s=s:gsub('|',''):gsub('[%z\1-\8\11\12\14-\31\127]','')
 if #s>n then while n>0 and (s:byte(n+1) or 0)>=128 and (s:byte(n+1) or 0)<192 do n=n-1 end;s=s:sub(1,n) end
 return s
end
local function invoke(fn,...)
 if type(fn)~='function' then return false,'Not available.' end
 local ok,r,e=pcall(fn,...);if not ok then return false,'Workspace unavailable.' end
 if r==false then return false,e or 'Save or close your current draft first.' end
 return true,e
end
local function combat() if type(InCombatLockdown)~='function' then return false end;local ok,v=pcall(InCombatLockdown);return not ok or not safe(v) or v~=false end
local order={'QuietHorizon','StorytellersToolkit','CampfireTales'}
local names={QuietHorizon='Quiet Horizon',StorytellersToolkit='The Wayward Quill',CampfireTales='Campfire Tales'}
local p={name=names[addon]}; H.providers[addon]=p
local function slash(key,cmd) return function() local f=G.SlashCmdList and G.SlashCmdList[key];if f then return f(cmd) end;return false,'Workspace not loaded.' end end
local function add(rows,kind,title,action)
 title=clean(title,160);if title~='' then rows[#rows+1]={kind=kind,title=title,action=action,source=p.name} end
end
local function alert(rows,title,action) rows[#rows+1]={title=title,kind='Review',source=p.name,action=action} end
if addon=='QuietHorizon' then
 p.launch=function() if A:SafetyActive() then return false,'Open outside combat.' end;if not (A.panel and A.panel:IsShown()) then A:OpenPanel() end end
 p.search=function(rows)
  local l=A.Card and A.Card.library();for _,r in ipairs(l and l.cards or {}) do add(rows,'Card',r.draft and r.draft.name,function() if A:SafetyActive() then return false,'Open outside combat.' end;A:OpenCardManager() end) end
  for _,r in ipairs(A.Exchange and A.Exchange.dossiers() or {}) do add(rows,'Dossier',r.name,function() A:OpenCharacterExchange() end) end
 end
 p.alerts=function(rows) if A.SceneDirector and A.SceneDirector.status() then alert(rows,'Scene invitation pending',function() A:OpenSceneDirector() end) end end
 local J={};A.RelationshipJournal=J;H.relationships=J
 local categories={'Unclassified','Acquaintance','Ally','Friend','Rival','Adversary','Family'};J.categories=categories;J.editor=A.scrollBox
 local function records(create)
  local d=A:DB();local owner=A.Card and A.Card.owner();if not d or not owner then return end
  if type(d.connectedRelationships)~='table' then if not create then return end;d.connectedRelationships={} end
  if type(d.connectedRelationships[owner])~='table' then if not create then return end;d.connectedRelationships[owner]={} end
  return d.connectedRelationships[owner]
 end
 function J.target()
  if A:SafetyActive() then return end
  local n=A.Card and A.Card.net;local peer=n and n.unit('target');if not peer or peer.guid==A.Card.owner() or not safe(peer.guid) or type(peer.guid)~='string' or peer.guid=='' or #peer.guid>128 or peer.guid:find('[%c%s]') or n.blocked(peer.name) or (A.ProfileReader and A.ProfileReader.ignored(peer.name)) then return end
  return {guid=peer.guid,name=clean(peer.name,100)}
 end
 function J.list()
  local out={};for guid,r in pairs(records(false) or {}) do if type(r)=='table' then out[#out+1]={guid=guid,name=r.name,category=r.category,note=r.note} end end
  table.sort(out,function(a,b) if a.name==b.name then return a.guid<b.guid end;return a.name<b.name end);return out
 end
 function J.get(guid) local r=records(false);return r and r[guid] end
 function J.save(guid,name,category,note)
  if A:SafetyActive() then return false,'Open outside combat.' end
  local existing=J.get(guid);local peer=not existing and J.target();if not existing and (not peer or peer.guid~=guid) then return false,'Target the character again before saving.' end
  local valid=false;for _,v in ipairs(categories) do if v==category then valid=true end end
  if not valid or not safe(note) or type(note)~='string' or #note>4000 then return false,'Choose a category and enter up to 4,000 bytes.' end
  local r=records(true);if not r then return false,'Character unavailable.' end
  if not existing and #J.list()>=200 then return false,'Journal limit: 200 characters.' end
  r[guid]={name=existing and existing.name or peer.name,category=category,note=clean(note,4000)};return true,'Private relationship saved.'
 end
 function J.remove(guid) local r=records(false);if A:SafetyActive() or not r or not r[guid] then return false end;r[guid]=nil;return true end
 function J.summary(peer) local r=peer and J.get(peer.guid);if r then return '\nPrivate relationship: '..clean(r.category,40) end;return '' end
elseif addon=='StorytellersToolkit' then
 p.launch=function() if not (A.frame and A.frame:IsShown()) then A.toggle() end end
 p.search=function(rows)
  local d=A.db;if not d then return end
  for _,r in ipairs(d.campaigns or {}) do local id=r.id;add(rows,'Campaign',r.title,function()return A.openHorizonRecord('Campaign',id) end) end
  for _,r in ipairs(d.quests or {}) do local id=r.id;add(rows,'Quest',r.title,function()return A.openHorizonRecord('Quest',id) end) end
  for _,r in ipairs(d.player and d.player.sheets or {}) do add(rows,'Sheet',r.title,slash('STORYTELLERSTOOLKIT','sheets')) end
  for _,r in ipairs(d.player and d.player.handouts or {}) do add(rows,'Handout',r.title,slash('STORYTELLERSTOOLKIT','handouts')) end
 end
 p.alerts=function(rows)
  local d=A.db;if not d then return end
  local n=#(d.player and d.player.handouts or {});if n>0 then alert(rows,n..' saved handouts (not unread count)',slash('STORYTELLERSTOOLKIT','handouts')) end
  if A.ready and A.ready.expires and A.now()<=A.ready.expires and #(A.ready.rows or {})>0 then alert(rows,'Active readiness results',slash('STORYTELLERSTOOLKIT','ready')) end
  if A.connectedSheetPrompt and A.connectedSheetPrompt() then alert(rows,'Optional sheet request pending',function() return A.connectedReviewSheetPrompt() end) end
 end
elseif addon=='CampfireTales' then
 p.launch=function() if not (G.CampfireTalesJournal and G.CampfireTalesJournal:IsShown()) then A.toggle() end end
 p.search=function(rows)
  for _,r in ipairs(A.db and A.db.entries or {}) do
   -- Shared hub intentionally excludes restricted titles and all bodies/notes.
   if not r.private and (r.permission=='Public' or r.permission=='Retelling' or r.permission=='Anonymous') and A.canRetell(r) then local id=r.id;add(rows,r.kind,r.title,function()return A.OpenConnectedEntry(id) end) end
  end
 end
 p.alerts=function(rows)
  if not A.db then return end
  local n=#(A.db.inbox or {});if n>0 and A.db.settings.receive then alert(rows,n..' story offers awaiting review',function()return A.OpenConnectedInbox()end) end
  local k=A.connectedPromptCount and A.connectedPromptCount() or 0;if k>0 then alert(rows,k..' listening / tale / capture prompts',function()return A.OpenConnectedPrompts()end) end
  if A.db.captureDraft then alert(rows,'Captured tale draft ready',function()return A.OpenConnectedCapture()end) end
 end
end
-- Subsequent copies add providers, not another window or slash handler.
if H.search then return end
function H.search(query)
 query=clean(query,160):lower();local all={};if query=='' then return all end
 for _,id in ipairs(order) do local provider=H.providers[id];if provider and provider.search then local rows={};if pcall(provider.search,rows) then for _,r in ipairs(rows) do if (r.title..' '..r.kind..' '..r.source):lower():find(query,1,true) then all[#all+1]=r end end end end end
 table.sort(all,function(a,b) local x,y=a.source..a.kind..a.title,b.source..b.kind..b.title;return x<y end);return all
end
function H.notifications() local all={};for _,id in ipairs(order) do local provider=H.providers[id];if provider and provider.alerts then local rows={};if pcall(provider.alerts,rows) then for _,r in ipairs(rows) do all[#all+1]=r end end end end;return all end
function H.launch(id) if combat() then return false,'Open outside combat.' end;local provider=H.providers[id];return invoke(provider and provider.launch) end
local f,render,mode=nil,nil,'Home'
function H.open(view)
 if combat() then return false,'Open Connected Compass outside combat.' end
 if not f then
  f=CreateFrame('Frame','BrokenCompassConnectedWindow',UIParent,'BackdropTemplate');f:SetSize(620,470);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing)
  f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=18,insets={left=5,right=5,top=5,bottom=5}});f:SetBackdropColor(.075,.13,.15,.99);f:SetBackdropBorderColor(.65,.55,.32,1);if A.bookWindow then A.bookWindow(f,'Connected Compass') end
  local function label(parent,s,x,y,w,font) local t=parent:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlight');t:SetPoint('TOPLEFT',x,y);t:SetWidth(w);t:SetJustifyH('LEFT');t:SetWordWrap(true);t:SetText(s);return t end
  local function button(parent,s,x,y,w,fn) local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate');b:SetSize(w,26);b:SetPoint('TOPLEFT',x,y);b:SetText(s);b:SetScript('OnClick',fn);return b end
  local function edit(parent,x,y,w,h,multi) local e=CreateFrame('EditBox',nil,parent,'InputBoxTemplate');e:SetSize(w,h);e:SetPoint('TOPLEFT',x,y);e:SetFontObject('GameFontHighlight');e:SetAutoFocus(false);if multi then e:SetMultiLine(true);e:SetMaxLetters(4000) end;e:SetScript('OnEscapePressed',function(self) self:ClearFocus() end);return e end
  label(f,'Connected Compass',24,-20,500,'GameFontNormalLarge');button(f,'x',562,-16,34,function()f:Hide()end)
  local status=label(f,'',24,-421,570,'GameFontHighlightSmall')
  local function run(fn) if combat() then status:SetText('Unavailable in combat.');return end;local ok,msg=invoke(fn);status:SetText(clean(msg or (ok and 'Opened workspace.' or 'Unavailable.'),200));if ok then f:Hide() end end
  local pane={};for _,v in ipairs({'Home','Search','Notices','Relations'}) do local panel=CreateFrame('Frame',nil,f);panel:SetPoint('TOPLEFT',18,-91);panel:SetSize(584,320);pane[v]=panel end
  local page=1;local chosen,category,dirty=nil,1,false;local note,relationName,catButton,deleteGuid
  local function selectPeer(peer) deleteGuid=nil;chosen=peer;category=1;local r=peer and H.relationships and H.relationships.get(peer.guid);for i,v in ipairs(H.relationships and H.relationships.categories or {}) do if r and r.category==v then category=i end end;relationName:SetText(peer and clean(peer.name,100) or 'No character selected');catButton:SetText(H.relationships and H.relationships.categories[category] or 'Unavailable');note:SetText(r and r.note or '');if note.ResetEditorScroll then note:ResetEditorScroll() end;dirty=false end
  local function switch(v) if dirty and mode=='Relations' and v~='Relations' then status:SetText('Save or discard your relationship edit first.');return end;mode=v;page=1;render() end
  f.bcSwitch=switch;for i,v in ipairs({'Home','Search','Notices','Relations'}) do button(f,v,24+(i-1)*142,-54,136,function()switch(v)end) end
  local home=pane.Home;label(home,'Open an installed addon. Missing companions are optional.',10,-8,560)
  local launch={};for i,id in ipairs(order) do launch[i]=button(home,names[id],10,-43-(i-1)*39,560,function()run(function()return H.launch(id)end)end) end
  label(home,'Search saved titles, review pending items, or keep a private relationship journal. Nothing is sent automatically.',10,-190,552)
  for i,item in ipairs({{'Living Folklore','BCFOLKLORE'},{'Cinematic Horizons','BCCINEMA'},{'The Chronicle','BCCHRONICLE'},{'Creator Library','BCCREATOR'}}) do local key=item[2];button(home,item[1],10+((i-1)%2)*280,-222-math.floor((i-1)/2)*34,270,function()run(slash(key,''))end)end
  local search=pane.Search;label(search,'Search saved titles or types. Results open their source workspace.',10,-4,560);local query=edit(search,16,-28,465,28);button(search,'Find',493,-28,78,function()page=1;render()end);query:SetScript('OnEnterPressed',function(self)self:ClearFocus();page=1;render()end)
  local resultButtons={};for i=1,7 do resultButtons[i]=button(search,'',10,-65-(i-1)*30,560,function(self)if self.action then run(self.action)end end) end
  local pageText=label(search,'',120,-282,345);button(search,'Previous',10,-278,100,function()page=math.max(1,page-1);render()end);button(search,'Next',470,-278,100,function()page=page+1;render()end)
  local notices=pane.Notices;label(notices,'Live review shortcuts. Existing permission and acceptance prompts still apply.',10,-5,560);local nbuttons={};for i=1,7 do nbuttons[i]=button(notices,'',10,-37-(i-1)*34,560,function(self)if self.action then run(self.action)end end) end;button(notices,'Refresh',10,-285,100,function()render()end)
  local rel=pane.Relations;relationName=label(rel,'No character selected',10,-5,560,'GameFontNormal');button(rel,'Use current target',10,-32,175,function()if dirty then status:SetText('Save or discard your edit first.');return end;local peer=H.relationships and H.relationships.target();if not peer then status:SetText('Target an accessible player first.');return end;selectPeer(peer)end)
  local index=0;button(rel,'Browse saved',195,-32,165,function()if dirty then status:SetText('Save or discard your edit first.');return end;local l=H.relationships and H.relationships.list() or {};if #l==0 then status:SetText('No saved relationships.');return end;index=index%#l+1;selectPeer(l[index])end)
  catButton=button(rel,'Unclassified',370,-32,200,function()if not H.relationships or not chosen then return end;category=category%#H.relationships.categories+1;catButton:SetText(H.relationships.categories[category]);dirty=true end)
  label(rel,'Private relationship observations (not the published dossier)',10,-70,560);if H.relationships and H.relationships.editor then note=H.relationships.editor(rel,10,-91,560,152,4000,false,true) else note=edit(rel,18,-96,544,142,true) end;note:HookScript('OnTextChanged',function(_,user)if user then dirty=true;deleteGuid=nil end end)
  button(rel,'Save',10,-254,110,function()if not chosen or not H.relationships then status:SetText('Select a character first.');return end;local ok,msg=H.relationships.save(chosen.guid,chosen.name,H.relationships.categories[category],note:GetText());status:SetText(msg or 'Unavailable.');if ok then dirty=false;deleteGuid=nil end end)
  button(rel,'Discard edit',130,-254,130,function()selectPeer(chosen)end)
  button(rel,'Delete saved',270,-254,130,function()if not chosen or not H.relationships then return end;if deleteGuid~=chosen.guid then deleteGuid=chosen.guid;status:SetText('Click Delete saved again to confirm.');return end;deleteGuid=nil;if H.relationships.remove(chosen.guid) then selectPeer(nil);status:SetText('Relationship removed.')end end)
  label(rel,'Only you can see these records. They are not exported or sent.',10,-292,560,'GameFontHighlightSmall')
  render=function()
   for k,v in pairs(pane) do if k==mode then v:Show() else v:Hide() end end
   if mode=='Home' then for i,id in ipairs(order) do launch[i]:SetEnabled(H.providers[id]~=nil);launch[i]:SetText(names[id]..(H.providers[id] and '' or ' (not installed)')) end
   elseif mode=='Search' then local rows=H.search(query:GetText());local max=math.max(1,math.ceil(#rows/7));page=math.min(page,max);pageText:SetText(#rows..' matches | Page '..page..' / '..max);for i,b in ipairs(resultButtons) do local r=rows[(page-1)*7+i];b.action=r and r.action;if r then b:SetText(clean(r.source..' / '..r.kind..': '..r.title,105));b:Show()else b:Hide()end end
   elseif mode=='Notices' then local rows=H.notifications();for i,b in ipairs(nbuttons) do local r=rows[i];b.action=r and r.action;if r then b:SetText(clean(r.source..': '..r.title,105));b:Show()else b:Hide()end end;status:SetText(#rows==0 and 'No current review items.' or #rows..' review shortcuts.')
   elseif mode=='Relations' and not H.relationships then status:SetText('Install Quiet Horizon to use the relationship journal.') end
  end
  local function fit() local w,h=UIParent:GetWidth(),UIParent:GetHeight();if safe(w) and safe(h) and type(w)=='number' and type(h)=='number' and w>0 and h>0 then f:SetScale(math.max(.2,math.min(1,(w-20)/620,(h-20)/470))) end end
  f:RegisterEvent('UI_SCALE_CHANGED');f:RegisterEvent('DISPLAY_SIZE_CHANGED');f:RegisterEvent('PLAYER_REGEN_DISABLED');f:SetScript('OnEvent',function(_,event)if event=='PLAYER_REGEN_DISABLED' then f:Hide() else fit() end end);f:SetScript('OnShow',function()fit();render()end);f:SetScript('OnHide',function() if dirty then status:SetText('Unsaved relationship edit retained until you reopen this window.') end;query:ClearFocus();note:ClearFocus()end)
  if type(UISpecialFrames)=='table' then table.insert(UISpecialFrames,'BrokenCompassConnectedWindow') end;fit()
 end
 if view and ({Home=true,Search=true,Notices=true,Relations=true})[view] then if f.bcSwitch then f.bcSwitch(view) else mode=view end end
 f:Show();render();return true
end
G.SLASH_BROKENCOMPASSCONNECTED1='/bc';G.SLASH_BROKENCOMPASSCONNECTED2='/brokencompass'
G.SlashCmdList=G.SlashCmdList or {};G.SlashCmdList.BROKENCOMPASSCONNECTED=function(msg)local key=clean(msg,30):lower();local map={search='Search',notices='Notices',relations='Relations'};H.open(map[key] or 'Home')end
