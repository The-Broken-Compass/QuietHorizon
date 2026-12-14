-- Portable, allowlisted settings only. Never exports captions, names of characters,
-- private story content, backups, current CVars or other addons' saved variables.
local _,Q=...
local P={};Q.Personalization=P
local previousProfile
local schema={profile={},pose={}}
for _,k in ipairs({'camera','centerCombat','contextual','dialogueFocus','zoneTitles','reduceMotion','smoothCamera','travelView','highContrast','playerHidden','gameplayEffects','smartHUD'}) do schema.profile[k]='boolean' end
local ranges={shoulder={-3,3},tracker={.1,1},map={0,1},utility={.1,1},chat={.1,1},bars={0,1},target={0,1},party={0,1},auras={0,1},smartDuration={2,20},playerScale={.5,1.5},gameplayDim={0,.45},gameplayLift={0,.3},gameplayStrength={0,.25},gameplayVignette={0,1},gameplayBars={0,.2}}
for k,v in pairs(ranges) do schema.profile[k]=v end
schema.profile.gameplayTint='tint'
schema.pose={zoom={0,100},shoulder={-3,3},framing={0,.9},vignette={0,1},bars={0,.2},strength={0,.25},dim={0,.45},lift={0,.3},grid='boolean',tint='tint',ratio='ratio',guide='guide',action='action'}
local enums={ratio={Free=true,Portrait=true,Square=true,Wide=true,Ultra=true},guide={Thirds=true,Center=true,Golden=true,Safe=true,['Comic 2']=true,['Comic 3']=true,Headroom=true,['Portrait lines']=true,Horizon=true}}
local function validName(s) return type(s)=='string' and #s>0 and #s<=40 and s:match('^[%w _%-]+$') and s:match('%w') end
local function clean(kind,k,v)
 local rule=schema[kind] and schema[kind][k];if not rule then return nil end
 if type(rule)=='table' then if type(v)=='number' and v==v and v>=rule[1] and v<=rule[2] then return v end
 elseif rule=='boolean' then if type(v)=='boolean' then return v end
 elseif rule=='tint' then if type(v)=='string' and Q.photoTints and Q.photoTints[v] then return v end
 elseif rule=='action' then if type(v)=='string' and #v<=48 and v:match('^[A-Z][A-Z0-9_]*$') then return v end
 elseif type(v)=='string' and enums[rule] and enums[rule][v] then return v end
end
function P.project(kind,data,strict)
 if not schema[kind] or type(data)~='table' then return nil end
 local out={};for k,v in pairs(data) do local x=clean(kind,k,v);if x~=nil then out[k]=x elseif strict then return nil end end
 if not next(out) then return nil end;return out
end
function P.db()
 local db=Q:DB();if not db then return nil end
 if type(db.personalization)~='table' then db.personalization={} end
 local p=db.personalization
 for _,k in ipairs({'profile','pose','favoriteActions','favoriteFilms','recentActions'}) do if type(p[k])~='table' then p[k]={} end end
 return p
end
function P.save(kind,name,data)
 if not validName(name) then return false,'Use 1-40 letters, numbers, spaces, hyphens or underscores.' end
 local v=P.project(kind,data,false);if not v then return false,'No supported settings.' end
 local p=P.db();if not p then return false,'Not ready.' end
 local list=p[kind];local n=0;for _ in pairs(list) do n=n+1 end
 if list[name] then return false,'Name already exists; delete it first to replace it.' end
 if n>=30 then return false,'30 saved entries maximum per type.' end
 list[name]=v;return true,'Saved '..name..'.'
end
function P.names(kind)
 local out={};local p=P.db();if not p or not schema[kind] then return out end
 for n in pairs(p[kind]) do if validName(n) then out[#out+1]=n end end;table.sort(out);return out
end
function P.get(kind,name) local p=P.db();return p and schema[kind] and P.project(kind,p[kind][name],true) end
function P.delete(kind,name) local p=P.db();if p and schema[kind] and p[kind][name] then p[kind][name]=nil;return true end end
function P.encode(kind,name,data)
 if not validName(name) then return nil end
 local v=P.project(kind,data,true);if not v then return nil end
 local out={'QHP1',kind,name};local keys={};for k in pairs(v) do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys) do out[#out+1]=k..'='..tostring(v[k]) end
 return table.concat(out,'\n')
end
function P.decode(text)
 if type(text)~='string' or #text>4096 or text:find('[%z]') then return nil,'Invalid transfer.' end
 text=text:gsub('\r\n','\n'):gsub('\n$','');if text:find('\r',1,true) then return nil,'Invalid transfer.' end
 local lines={};for line in (text..'\n'):gmatch('(.-)\n') do lines[#lines+1]=line end
 local kind,name=lines[2],lines[3];if lines[1]~='QHP1' or not schema[kind] or not validName(name) then return nil,'Expected QHP1 profile or pose.' end
 local v={};for i=4,#lines do
  local k,x=lines[i]:match('^([%a]+)=(.+)$');local rule=k and schema[kind][k];if not rule or v[k]~=nil then return nil,'Unknown or duplicate field.' end
  if type(rule)=='table' then x=tonumber(x) elseif rule=='boolean' then if x=='true' then x=true elseif x=='false' then x=false else return nil,'Invalid boolean.' end end
  local value=clean(kind,k,x);if value==nil then return nil,'Invalid setting.' end;v[k]=value
 end
 if not next(v) then return nil,'Empty transfer.' end;return {kind=kind,name=name,data=v}
end
local function actionValid(token) return clean('pose','action',token)~=nil end
function P.recordAction(token)
 local p=P.db();if not p or not actionValid(token) then return end
 for i=#p.recentActions,1,-1 do if p.recentActions[i]==token then table.remove(p.recentActions,i) end end
 table.insert(p.recentActions,1,token);while #p.recentActions>10 do table.remove(p.recentActions) end
end
function P.favorite(kind,key)
 local p=P.db();if not p then return false end
 local field=kind=='action' and 'favoriteActions' or kind=='film' and 'favoriteFilms';if not field or (kind=='action' and not actionValid(key)) or (kind=='film' and not (Q.photoTints and Q.photoTints[key])) then return false end
 if p[field][key] then p[field][key]=nil;return false end
 p[field][key]=true;return true
end
-- One settings transaction, never activates immersion, runs a native action, or changes graphics.
function Q:ApplyPersonalProfile(data)
 if not self:DB() or self:SafetyActive() or (self.PhotoActive and self:PhotoActive()) or (self.StageActive and self:StageActive()) then return false,'Exit photo/stage and combat first.' end
 local v=P.project('profile',data,true);if not v then return false,'Invalid profile.' end
 if self.StopSceneAtmosphere then self:StopSceneAtmosphere(true) end
 if self.RoleplayStop then self:RoleplayStop(true) end
 local db=self:DB();previousProfile=P.project('profile',db,false);for k,x in pairs(v) do db[k]=x end;db.preset='Custom';self:Changed();return true,'Profile applied. Enable immersion separately if needed.'
end
function Q:UndoPersonalProfile()
 if not previousProfile then return false,'No profile load to undo this session.' end
 local v=previousProfile;return self:ApplyPersonalProfile(v)
end
-- UI uses the same shared editor and picker as the rest of Horizon.
function Q:AttachPersonalization(parent,trigger,kind,capture,apply)
 local f=CreateFrame('Frame',nil,parent,'BackdropTemplate');f:SetSize(380,382);f:SetPoint('CENTER',parent,'CENTER');f:SetFrameLevel(parent:GetFrameLevel()+35)
 f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});f:SetBackdropColor(.035,.055,.065,1);f:SetBackdropBorderColor(.48,.72,.69,1);f:EnableMouse(true)
 local function label(t,x,y) local l=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');l:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);l:SetWidth(350);l:SetJustifyH('LEFT');l:SetText(t);return l end
 local function b(t,x,y,w,fn) local o=(Q.newButton and Q.newButton(f) or CreateFrame('Button',nil,f,'UIPanelButtonTemplate'));o:SetSize(w,24);o:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);o:SetText(t);o:SetScript('OnClick',fn);return o end
 label(kind=='profile' and 'PERSONAL HUD & CAMERA PROFILES' or 'PERSONAL POSE RECIPES',14,-14)
 label('Enter a new name, then Save current. Choose a saved entry to load, export or delete.',14,-43)
 local name=Q.box(f,14,-80,352,24,40,false)
 local status=label('Nothing applies until you click Load. Imports save a new entry.',14,-302)
 local function report(ok,msg) status:SetText(msg or (ok and 'Done.' or 'Not available.')) end
 local function chosen() return name:GetText() end
 b('Save current',14,-113,170,function() report(P.save(kind,chosen(),capture())) end)
 local pick=b('Choose saved >',196,-113,170,function() end)
 Q:AttachPhotoPicker(parent,pick,'Saved '..kind..'s',function() local out={};for _,n in ipairs(P.names(kind)) do out[#out+1]={label=n,value=n} end;return out end,function(e) name:SetText(e.value);status:SetText('Selected '..e.value..'.') end)
 b('Load selected',14,-143,170,function() local v=P.get(kind,chosen());if not v then report(false,'Choose a saved entry.') else report(apply(v)) end end)
 local pending
 b('Delete selected',196,-143,170,function() local n=chosen();if pending~=n then pending=n;report(false,'Click Delete selected again to remove '..n..'.');return end;pending=nil;report(P.delete(kind,n),'Delete requested.') end)
 name:HookScript('OnTextChanged',function() pending=nil end)
 local transfer=Q.scrollBox(f,14,-199,352,64,4096,false)
 label('Portable transfer (QHP1): copy or paste data here.',14,-176)
 b('Export selected',14,-268,170,function() local v=P.get(kind,chosen());local s=v and P.encode(kind,chosen(),v);if s then transfer:SetText(s);report(true,'Copy the transfer text. No private notes included.') else report(false,'Choose a saved entry.') end end)
 b('Import as new',196,-268,170,function() local v,err=P.decode(transfer:GetText());if not v or v.kind~=kind then report(false,err or 'Wrong transfer type.');return end;report(P.save(kind,v.name,v.data)) end)
 if kind=='profile' then b('Undo / redo load',14,-331,170,function() report(Q:UndoPersonalProfile()) end) end
 b('Close',286,-7,80,function() Q:ClosePhotoPickers(parent);f:Hide() end)
 f:SetScript('OnHide',function() name:ClearFocus();transfer:ClearFocus();pending=nil end)
 trigger:SetScript('OnClick',function() Q:ClosePhotoPickers(parent);if f:IsShown() then f:Hide() else f:Show() end end)
 f:Hide();parent.qhPersonalization=f;return f
end
