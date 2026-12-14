-- Scene invitations carry only a fixed recipe identifier and session token.
-- Nothing is applied without a local click; settings never enter SavedVariables.
local _,Q=...
local D={prefix='BC_SCENE1'};Q.SceneDirector=D
local ed=Q.edition=='Retail' and 'R' or 'F'
local recipes={
 tavern={label='Tavern',tint='Candlelight',strength=.12,dim=.02,lift=.03,vignette=.22,shoulder=1.25},
 crypt={label='Abandoned crypt',tint='Deep Night',strength=.12,dim=.08,lift=.04,vignette=.32,shoulder=1.35},
 camp={label='Campfire',tint='Amber',strength=.12,dim=.04,lift=.03,vignette=.25,shoulder=1.2},
 storm={label='Battlefield',tint='Storm',strength=.12,dim=.07,lift=0,vignette=.12,shoulder=0},
 intrigue={label='Intrigue',tint='Dusk',strength=.10,dim=.04,lift=0,vignette=.25,shoulder=1.65},
 finale={label='Finale',tint='Silver',strength=.08,dim=.03,lift=0,vignette=.14,shoulder=0},
 neutral={label='Neutral light',tint='Natural',strength=0,dim=0,lift=0,vignette=0,shoulder=0}}
local order={'tavern','crypt','camp','storm','intrigue','finale','neutral'}
local pending,active,sent,lastSend,lastReceive,serial,panel,refresh=nil,nil,nil,-100,-100,0
local seen={}
local function now() return Q.call(GetTime) or 0 end
local function busy() return (Q.PhotoActive and Q:PhotoActive()) or (Q.StageActive and Q:StageActive()) end
local function allowed() return Q:DB() and Q:DB().enabled and not Q:SafetyActive() and not busy() end
local function chatAllowed()
 local f=C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
 if Q.edition=='Forever' and f==nil then return true end
 return Q.call(f)==false
end
local function channel()
 if Q.call(IsInRaid)==true then return 'RAID' elseif Q.call(IsInGroup)==true then return 'PARTY' end
end
local function key(n)
 if not Q.safe(n) or type(n)~='string' or #n>100 or n=='' or n:find('[%c%s|:]') then return end
 local realm=Q.call(GetNormalizedRealmName) or Q.call(GetRealmName)
 if not n:find('-',1,true) and type(realm)=='string' and realm~='' then n=n..'-'..realm:gsub('%s','') end
 return n:lower()
end
local function unitKey(unit)
 if Q.call(UnitIsPlayer,unit)~=true then return end
 local n,r=Q.call(UnitFullName,unit);if not n then n,r=Q.call(UnitName,unit) end
 if type(n)~='string' then return end
 if type(r)=='string' and r~='' and not n:find('-',1,true) then n=n..'-'..r:gsub('%s','') end
 return key(n)
end
local function member(k)
 if not k or k==unitKey('player') then return false end
 local ch=channel();if not ch then return false end
 for i=1,(ch=='RAID' and math.min(40,tonumber(Q.call(GetNumGroupMembers)) or 40) or 4) do
  if unitKey((ch=='RAID' and 'raid' or 'party')..i)==k then return true end
 end
 return false
end
local function api(name,legacy)
 local f=C_ChatInfo and C_ChatInfo[name];if Q.edition=='Forever' and f==nil then f=legacy end
 return Q.safe(f) and type(f)=='function' and f or nil
end
function D.register()
 local f=api('RegisterAddonMessagePrefix',RegisterAddonMessagePrefix);if not f then return false end
 local ok,r=pcall(f,D.prefix);local verify=api('IsAddonMessagePrefixRegistered',IsAddonMessagePrefixRegistered)
 D.ready=ok and Q.safe(r) and (r==true or r==0 or r==1 or (Q.edition=='Forever' and r==nil and verify and Q.call(verify,D.prefix)==true)) and (not verify or Q.call(verify,D.prefix)==true) or false
 return D.ready
end
local function send(msg,ch)
 local f=api('SendAddonMessage',SendAddonMessage)
 if not D.ready or not f or not chatAllowed() or not ch or not allowed() then return false end
 local ok,r=pcall(f,D.prefix,msg,ch)
 return ok and Q.safe(r) and (r==true or r==0 or (Q.edition=='Forever' and r==nil))
end
function D.choices()
 local t={};for _,id in ipairs(order) do local r=recipes[id];t[#t+1]={id=id,title=r.label,description=r.tint..' | tint '..math.floor(r.strength*100)..'% | dim '..math.floor(r.dim*100)..'% | lift '..math.floor(r.lift*100)..'% | vignette '..math.floor(r.vignette*100)..'% | optional shoulder '..r.shoulder} end;return t
end
function D.invite(id)
 if type(id)~='string' or not recipes[id] then return false,'Choose a known atmosphere.' end
 if now()-lastSend<5 then return false,'Wait five seconds between invitations.' end
 local ch=channel();if not ch then return false,'Join a party or raid first.' end
 if sent and sent.expires>now() and sent.ch==ch then return false,'End the previous invitation first.' end
 serial=serial+1;local token=('%x-%x-%x'):format(math.floor(now()*1000),math.random(1,999999),serial)
 if not send('I:'..ed..':'..token..':'..id,ch) then return false,'Scene invitation unavailable (check immersion, combat and messaging).' end
 sent={token=token,ch=ch,expires=now()+300};lastSend=now();return true,'Invitation sent to your group. Each player chooses locally.'
end
function D.endInvitation()
 if not sent or sent.expires<=now() or channel()~=sent.ch then return false,'No active group invitation to end.' end
 if not send('E:'..ed..':'..sent.token,sent.ch) then return false,'End message unavailable; recipients can restore locally.' end
 sent=nil;return true,'End notice sent to your group.'
end
local function changed() if refresh then refresh() end;if Q:DB() then Q:Changed() end end
function Q:StopSceneAtmosphere(silent)
 local was=active~=nil;active=nil;pending=nil
 if refresh then refresh() end
 if was and not silent then self:Changed() end
end
function D.setReceive(on)
 if not Q:DB() then return false end
 Q:DB().sceneInvites=on==true
 if not on then Q:StopSceneAtmosphere() end
 if refresh then refresh() end;return true
end
function D.status() return pending and pending.id,active and active.id,active and active.camera, Q:DB() and Q:DB().sceneInvites==true end
function D.receive(prefix,msg,ch,sender)
 if not Q.safe(prefix) or not Q.safe(msg) or not Q.safe(ch) or prefix~=D.prefix or not allowed() or not chatAllowed() or ch~=channel() or not Q:DB().sceneInvites or type(msg)~='string' or #msg>100 then return end
 local k=key(sender);if not member(k) then return end
 local typ,e,t,rest=msg:match('^([IE]):([FR]):([%x%-]+)(.*)$');if e~=ed or not t or #t>40 or not t:match('^%x+%-%x+%-%x+$') then return end
 if typ=='E' and rest=='' then
  local hit=active and active.key==k and active.token==t
  if pending and pending.key==k and pending.token==t then pending=nil end
  if hit then active=nil;changed() elseif refresh then refresh() end;return
 end
 local id=rest:match('^:([a-z]+)$');if typ~='I' or not recipes[id] or now()-lastReceive<3 or (seen[k] and seen[k].token==t) then return end
 for name,v in pairs(seen) do if v.expires<=now() or not member(name) then seen[name]=nil end end
 seen[k]={token=t,expires=now()+300};lastReceive=now()
 pending={id=id,key=k,sender=sender,token=t,expires=now()+30}
 Q:Print('Scene atmosphere from '..Q.plain(sender)..': '..recipes[id].label..'. /qh scene to review (30 seconds). Nothing applied.')
 if refresh then refresh() end
end
function D.apply(camera,preview)
 if not allowed() or not pending or pending.expires<=now() or not member(pending.key) then return false,'Invitation expired or unavailable.' end
 if camera and (not Q:DB().camera or not Q:PhotoCameraAllowed()) then return false,'Camera unavailable. Choose effects only.' end
 active={id=pending.id,key=pending.key,token=pending.token,camera=camera==true,preview=preview==true,expires=now()+(preview and 15 or 300)}
 if not preview then pending=nil end
 changed();return true,preview and 'Preview for 15 seconds; Restore ends it sooner.' or 'Atmosphere applied for up to five minutes.'
end
function D.decline() local stop=active and active.preview and pending and active.token==pending.token and active.key==pending.key;pending=nil;if stop then active=nil;changed() elseif refresh then refresh() end end
function D.tick()
 if not Q:DB() then return end
 if pending and (not allowed() or pending.expires<=now() or not member(pending.key)) then pending=nil;if refresh then refresh() end end
 if active and (not allowed() or not Q:DB().sceneInvites or active.expires<=now() or not member(active.key)) then active=nil;changed() end
end
function Q:SceneEffect()
 if not active or not allowed() or active.expires<=now() then return nil end
 local r=recipes[active.id];return {tint=r.tint,strength=r.strength,dim=r.dim,lift=r.lift,vignette=r.vignette,bars=0,ratio='Free',grid=false,captionVisible=false}
end
function Q:SceneShoulder()
 if active and active.camera and allowed() and active.expires>now() then local v=recipes[active.id].shoulder;return self:DB().shoulder<0 and -v or v end
end
function Q:OpenSceneDirector()
 if not self:DB() or self:SafetyActive() or busy() then self:Print('Exit combat and studios first.');return end
 if not panel then
  local f=CreateFrame('Frame','QuietHorizonSceneDirector',UIParent,'BackdropTemplate');panel=f;f:SetSize(420,310);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:SetClampedToScreen(true);f:EnableMouse(true)
  Q.stackWindow(f)
  f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});f:SetBackdropColor(.045,.065,.078,.98);f:SetBackdropBorderColor(.48,.72,.69,1)
  local h=UIParent:GetHeight();if h and h<350 then f:SetScale(math.max(.5,h/350)) end
  local function label(t,x,y) local l=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');l:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);l:SetWidth(388);l:SetJustifyH('LEFT');l:SetText(t);return l end
  local function b(t,x,y,w,fn) local o=(Q.newButton and Q.newButton(f) or CreateFrame('Button',nil,f,'UIPanelButtonTemplate'));o:SetSize(w,26);o:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);o:SetText(t);o:SetScript('OnClick',fn);return o end
  label('SCENE ATMOSPHERE | OPTIONAL',16,-14);label('Receive suggestions from your current party or raid. Nothing changes until you choose Preview or Apply.',16,-38)
  local state=label('',16,-108);local details=label('',16,-139);local feedback=label('',16,-258)
  local toggle=b('',16,-76,388,function() D.setReceive(not Q:DB().sceneInvites) end)
  local function apply(camera,preview) local ok,msg=D.apply(camera,preview);feedback:SetText(msg);if ok then f:Hide() end end
  b('Preview effects (15s)',16,-185,190,function() apply(false,true) end);b('Apply effects only',214,-185,190,function() apply(false,false) end)
  b('Apply effects + camera',16,-217,190,function() apply(true,false) end);b('Decline',214,-217,90,D.decline)
  b('Restore',308,-217,96,function() Q:StopSceneAtmosphere();feedback:SetText('Personal view restored.') end)
  b('Close',308,-276,96,function() f:Hide() end)
  refresh=function() toggle:SetText(Q:DB().sceneInvites and 'Invitations: ON (click to disable)' or 'Invitations: OFF (click to enable)');state:SetText(pending and ('From '..Q.plain(pending.sender)..': '..recipes[pending.id].label) or 'No pending invitation.');details:SetText(pending and ('Film: '..recipes[pending.id].tint..'; optional camera. No HUD changes.') or (active and ('Active: '..recipes[active.id].label) or 'Personal presentation active.')) end
  if type(UISpecialFrames)=='table' then table.insert(UISpecialFrames,'QuietHorizonSceneDirector') end
  f:Hide()
 end
 refresh();panel:Show()
end
local events=CreateFrame('Frame');for _,e in ipairs({'PLAYER_LOGIN','CHAT_MSG_ADDON','PLAYER_REGEN_DISABLED','PLAYER_ENTERING_WORLD','PLAYER_LOGOUT','GROUP_ROSTER_UPDATE'}) do pcall(events.RegisterEvent,events,e) end
events:SetScript('OnEvent',function(_,e,...) if e=='PLAYER_LOGIN' then D.register() elseif e=='CHAT_MSG_ADDON' then D.receive(...) elseif e=='GROUP_ROSTER_UPDATE' then D.tick() else Q:StopSceneAtmosphere(e=='PLAYER_LOGOUT');if panel then panel:Hide() end end end)
local elapsed=0;events:SetScript('OnUpdate',function(_,dt) elapsed=elapsed+dt;if elapsed>=.25 then elapsed=0;D.tick() end end)
BrokenCompassSceneDirector={version=1,edition=Q.edition,choices=D.choices,invite=D.invite,finish=D.endInvitation}
