-- Local presentation session. No TRP3 writes, remote queries or network traffic.
local _,Q=...
local mode,active,lastStatus='off',false,'Unknown'
local interval=0
local panel,refresh
local function options()
 local db=Q:DB();if not db then return nil end
 if type(db.rpModeOptions)~='table' then db.rpModeOptions={} end
 local o=db.rpModeOptions
 for k,v in pairs({hideMap=false,film=false,shoulder=true}) do if type(o[k])~='boolean' then o[k]=v end end
 return o
end
local function busy()
 return (Q.PhotoActive and Q:PhotoActive()) or (Q.StageActive and Q:StageActive())
end
local function trpStatus()
 local ok,v=pcall(function()
  local a=_G.TRP3_API
  if not Q.safe(a) or type(a)~='table' then return 'Unavailable' end
  local p=a.profile
  if not Q.safe(p) or type(p)~='table' then return 'Unavailable' end
  local raw=Q.call(p.getPlayerCurrentProfile)
  if not Q.safe(raw) or type(raw)~='table' then return 'Unknown' end
  local player=raw.player
  if not Q.safe(player) then return 'Unknown' end
  if type(player)~='table' then player=raw end
  local ch=player.character
  if not Q.safe(ch) or type(ch)~='table' or not Q.safe(ch.RP) then return 'Unknown' end
  return ch.RP==1 and 'IC' or ch.RP==2 and 'OOC' or 'Unknown'
 end)
 return ok and v or 'Unknown'
end
local function cachedStatus()
 local s=trpStatus();if s=='IC' or s=='OOC' then return s end
 local p=Q.ProfileReader and Q.ProfileReader.read(nil,true);return p and p.status or s
end
function Q:RoleplayActive() return active and self:DB() and self:DB().enabled or false end
function Q:RoleplayControlShown() return panel and panel:IsShown() or false end
function Q:RoleplayStatus() return mode, lastStatus, self:RoleplayActive() end
function Q:RoleplayView()
 if not self:RoleplayActive() then return nil end
 local o=options();local db=self:DB()
 return {shoulder=o.shoulder and (db.shoulder<0 and -1.65 or 1.65) or 0,tracker=.1,map=o.hideMap and 0 or .65,utility=.18,chat=1,bars=0},'Roleplay session'
end
function Q:RoleplayFilm()
 if self:RoleplayActive() then return options().film end
 return nil
end
function Q:RoleplayStop(silent)
 local changed=active or mode~='off';mode,active,lastStatus='off',false,'Unknown';interval=0
 if refresh then refresh() end
 if changed and not silent and not busy() then self:Changed() end
end
function Q:RoleplayTick(dt,force)
 if not self:DB() then return end
 if mode=='off' then return end
 if not self:DB().enabled then self:RoleplayStop(true);return end
 interval=interval+dt
 if not force and interval<1 then return end
 interval=0
 if self:SafetyActive() or busy() then return end
 local before=active
 if mode=='auto' then lastStatus=cachedStatus();active=lastStatus=='IC' else active=true end
 if refresh and (before~=active or self:RoleplayControlShown()) then refresh() end
 if before~=active then self:Changed() end
end
function Q:SetRoleplayMode(value)
 if value=='off' then self:RoleplayStop();return true,'Roleplay session ended. Base view restored.' end
 if value~='manual' and value~='auto' then return false,'Choose manual, auto or off.' end
 if not self:DB() or not self:DB().enabled then return false,'Enable immersion first with /qh on.' end
 if self:SafetyActive() or busy() then return false,'Exit combat, Photo Studio or Actor Stage first.' end
 mode=value;lastStatus='Unknown';self:RoleplayTick(0,true)
 if refresh then refresh() end
 return true,value=='auto' and 'Follow RP status enabled for this session only.' or 'Roleplay session active.'
end
function Q:SetRoleplayOption(key,value)
 local o=options();if not o or o[key]==nil or type(value)~='boolean' then return false end
 if self:SafetyActive() or busy() then return false end
 o[key]=value;if refresh then refresh() end;self:Changed();return true
end
-- Existing companion slash entry points, guarded and explicitly clicked.
function Q:RoleplayOpenCompanion(which)
 if self:SafetyActive() or busy() then return false,'Leave combat or studio first.' end
 if which~='Quill' and which~='Campfire' then return false,'Unknown companion.' end
 local name=which=='Quill' and 'BrokenCompassQuillBridge' or 'BrokenCompassCampfireBridge'
 local bridge=_G[name];local command=which=='Quill' and 'STORYTELLERSTOOLKIT' or 'CAMPFIRETALES'
 if type(bridge)~='table' or bridge.edition~=self.edition or bridge.version~=1 or type(SlashCmdList[command])~='function' then return false,which..' is not available in this edition.' end
 local frame=_G[which=='Quill' and 'StorytellersToolkitFrame' or 'CampfireTalesJournal']
 if frame and Q.call(frame.IsShown,frame)==true then return true,'Companion is already open.' end
 local ok=pcall(SlashCmdList[command],'');return ok,ok and 'Opened companion.' or 'Companion could not open.'
end
function Q:CloseRoleplayControls() if panel then panel:Hide() end end
function Q:OpenRoleplayMode()
 if self:SafetyActive() or busy() then self:Print('Leave combat or studio first.');return end
 if self.panel and self.panel:IsShown() then self.panel:Hide() end
 if not panel then
  local f=CreateFrame('Frame','QuietHorizonRoleplayMode',UIParent,'BackdropTemplate');panel=f
  f:SetSize(420,462);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing)
  Q.stackWindow(f)
  f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});f:SetBackdropColor(.045,.065,.078,.98);f:SetBackdropBorderColor(.48,.72,.69,1)
  local h=UIParent:GetHeight();if h and h<480 then f:SetScale(math.max(.5,h/480)) end
  local function label(t,x,y) local l=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');l:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);l:SetWidth(388);l:SetJustifyH('LEFT');l:SetText(t);return l end
  local function b(t,x,y,w,fn) local o=(Q.newButton and Q.newButton(f) or CreateFrame('Button',nil,f,'UIPanelButtonTemplate'));o:SetSize(w,26);o:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);o:SetText(t);o:SetScript('OnClick',fn);return o end
  label('ROLEPLAY SESSION',16,-15);label('Optional local view. Chat and character frames stay readable. Your original profile is not overwritten.',16,-40)
  local status=label('',16,-86);local feedback=label('',16,-410)
  local function set(v) local ok,msg=Q:SetRoleplayMode(v);feedback:SetText(msg);if ok and v=='manual' then f:Hide() end end
  b('Start manually',16,-118,126,function() set('manual') end);b('Follow RP status',147,-118,126,function() set('auto') end);b('End / stop auto',278,-118,126,function() set('off') end)
  label('Follow RP status reads your local TRP3 or MSP IC/OOC status. Unknown or absent status leaves your base view active. Resets on reload.',16,-153)
  local toggles={}
  for i,row in ipairs({{'hideMap','Hide minimap completely'},{'film','Use my gameplay film and light settings'},{'shoulder','Use roleplay shoulder framing'}}) do
   local key=row[1];local c=CreateFrame('CheckButton',nil,f,'UICheckButtonTemplate');c:SetPoint('TOPLEFT',f,'TOPLEFT',16,-193-(i-1)*29)
   local text=label(row[2],49,-200-(i-1)*29);toggles[key]=c
   c:SetScript('OnClick',function(w) if not Q:SetRoleplayOption(key,w:GetChecked()==true) then refresh() end end)
  end
  b('Open Quill',16,-288,126,function() local ok,msg=Q:RoleplayOpenCompanion('Quill');feedback:SetText(msg);if ok then f:Hide() end end)
  b('Open Campfire',147,-288,126,function() local ok,msg=Q:RoleplayOpenCompanion('Campfire');feedback:SetText(msg);if ok then f:Hide() end end)
  b('Roleplay Card',278,-288,126,function() f:Hide();if Q.OpenRoleplayCard then Q:OpenRoleplayCard() end end)
  b('Inspect target',16,-322,126,function() f:Hide();if Q.InspectRoleplayCard then Q:InspectRoleplayCard('target') end end)
  b('Reveal HUD',147,-322,126,function() f:Hide();Q:Reveal() end)
  b('Done / preview',278,-322,126,function() f:Hide() end)
  if Q.OpenSceneDirector then b('Scene atmosphere >',16,-356,388,function() f:Hide();Q:OpenSceneDirector() end) end
  refresh=function() local m,s,a=Q:RoleplayStatus();status:SetText('Mode: '..m..' | RP status: '..s..' | '..(a and 'Roleplay selected' or 'Base view'));local o=options();for k,c in pairs(toggles) do c:SetChecked(o[k]) end end
  if type(UISpecialFrames)=='table' then table.insert(UISpecialFrames,'QuietHorizonRoleplayMode') end
  f:SetScript('OnHide',function() if Q:DB() and not Q:SafetyActive() and not busy() then Q:Changed() end end)
  f:Hide()
 end
 refresh();panel:Show();self:Changed()
end
