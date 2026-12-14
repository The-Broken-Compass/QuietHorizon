local _,Q=...
local C,N=Q.Card,Q.Card.net
local editor,viewer,reviewed,reviewedStamp,display,displayPeer
local manager
local function label(f,t,x,y,w,font)
 local l=f:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlightSmall');l:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);l:SetWidth(w);l:SetJustifyH('LEFT');l:SetText(t);return l
end
local function button(f,t,x,y,w,fn)
 local b=(Q.newButton and Q.newButton(f) or CreateFrame('Button',nil,f,'UIPanelButtonTemplate'));b:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);b:SetSize(w,24);b:SetText(t);b:SetScript('OnClick',fn);return b
end
local function frame(name,title,w,h)
 local f=CreateFrame('Frame',name,UIParent,'BackdropTemplate');f:SetSize(w,h);f:SetPoint('CENTER');f:SetFrameStrata((name=='QuietHorizonCardEditor' or name=='QuietHorizonCardViewer') and 'DIALOG' or 'FULLSCREEN_DIALOG');f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing)
 f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1});f:SetBackdropColor(.045,.065,.078,.98);f:SetBackdropBorderColor(.45,.65,.62,1)
 Q.bookWindow(f,w>=700 and "BookCard" or "BookPage")
 -- Card subwindows must be above all editor children, including scroll and model widgets.
 if name~='QuietHorizonCardEditor' and name~='QuietHorizonCardViewer' then
  f:SetAlpha(1)
 end
 label(f,title,24,-22,w-180,'GameFontNormalLarge');local b=CreateFrame('Button',nil,f,'UIPanelCloseButton');b:SetPoint('TOPRIGHT',f,'TOPRIGHT',-16,-16)
 -- Dedicated title hit area, left of manager and window controls. Model drag
 -- and text selection remain owned by their respective widgets.
 local handle=CreateFrame('Frame',nil,f);handle:SetPoint('TOPLEFT',f,'TOPLEFT',18,-12);handle:SetSize(math.min(315,w-115),36);handle:SetFrameLevel(f:GetFrameLevel()+2);handle:EnableMouse(true);handle:RegisterForDrag('LeftButton');f.qhCardDragHandle=handle
 local function stop() if f.qhCardMoving then f.qhCardMoving=nil;f:StopMovingOrSizing() end end
 handle:SetScript('OnDragStart',function() f.qhCardMoving=true;f:StartMoving() end);handle:SetScript('OnDragStop',stop);handle:SetScript('OnHide',stop);f:HookScript('OnHide',stop)
 handle:SetScript('OnEnter',function(self) if GameTooltip then GameTooltip:SetOwner(self,'ANCHOR_TOP');GameTooltip:SetText('Drag to move');GameTooltip:Show() end end);handle:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 if type(UISpecialFrames)=='table' then table.insert(UISpecialFrames,name) end
 f:Hide();return f
end
local function method(o,k,...)
 if not o or type(o[k])~='function' then return false end
 local ok,r=pcall(o[k],o,...);return ok and Q.safe(r) and r~=false
end

-- Portrait-only artwork. Keep Actor Stage's original square textures unchanged.
local portraitNames={Studio='Neutral Studio',Forest='Twilight Forest',Hall='Cathedral Hall',Twilight='Moonlit Glade',Stars='Arcane Study',Ember='Warm Tavern',Mist='Storm Coast',Midnight='Moonlit Harbor',Campfire='Campfire Clearing',Wharf='Lantern Wharf',Orgrimmar='Orgrimmar',Undercity='Undercity',Silvermoon='Silvermoon'}
local function portraitBackground(bg,theme,w,h)
 theme=portraitNames[theme] and theme or 'Studio'
 local standard=theme=='Studio' or theme=='Mist' or theme=='Undercity' or theme=='Silvermoon'
 local tw,th,side=683,1024,1024
 if standard then tw,th,side=308,462,512 end
 local cw,ch=tw,th;local ratio=w/h
 if tw/th>ratio then cw=th*ratio else ch=tw/ratio end
 local x,y=(tw-cw)/2,(th-ch)/2
 bg:SetTexture('Interface\\AddOns\\QuietHorizon\\Media\\Portrait-'..theme..'.tga')
 bg:SetTexCoord(x/side,(x+cw)/side,y/side,(y+ch)/side)
end
local function portrait(f,x,y,w,h)
 local p=CreateFrame('Frame',nil,f);p:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);p:SetSize(w,h)
 local bg=p:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(p);portraitBackground(bg,'Studio',w,h)
 local icon=p:CreateTexture(nil,'ARTWORK');icon:SetPoint('CENTER');icon:SetSize(100,100);icon:SetTexture('Interface\\Icons\\INV_Misc_QuestionMark')
 local ok,m=pcall(CreateFrame,'PlayerModel',nil,p);if not ok then m=nil end
 if m then m:SetAllPoints(p);method(m,'EnableMouse',false);method(m,'SetKeepModelOnHide',true);m:Hide() end
 p.model=m;p.icon=icon;p.bg=bg;p.modelReady=false
 function p:setReady(ready) self.modelReady=ready;if self.onReady then self.onReady(ready) end end
 local art=p:CreateTexture(nil,'OVERLAY');art:SetAllPoints(p);art:Hide()
 local rimLayer=CreateFrame('Frame',nil,p);rimLayer:SetAllPoints(p);rimLayer:SetFrameLevel((m and m:GetFrameLevel() or p:GetFrameLevel())+2);rimLayer:EnableMouse(false)
 local rim={};for i=1,4 do rim[i]=rimLayer:CreateTexture(nil,'OVERLAY',nil,7);rim[i]:SetTexture('Interface\\Buttons\\WHITE8X8') end
 rim[1]:SetPoint('TOPLEFT');rim[1]:SetPoint('TOPRIGHT');rim[1]:SetHeight(3)
 rim[2]:SetPoint('BOTTOMLEFT');rim[2]:SetPoint('BOTTOMRIGHT');rim[2]:SetHeight(3)
 rim[3]:SetPoint('TOPLEFT');rim[3]:SetPoint('BOTTOMLEFT');rim[3]:SetWidth(3)
 rim[4]:SetPoint('TOPRIGHT');rim[4]:SetPoint('BOTTOMRIGHT');rim[4]:SetWidth(3)
 local colors={Plain={.35,.45,.46},Gold={.83,.65,.32},Silver={.72,.79,.86},Jade={.27,.67,.49}}
 function p:showArt(id) local path=C.artPath(id);if not path then return false end;art:SetTexture(path);art:Show();if m then m:Hide() end;icon:Hide();self:setReady(false);return true end
 function p:hideArt() art:Hide();art:SetTexture(nil) end
 local lastPose,lastLight
 local function style(v)
  local c=colors[v.border] or colors.Plain;for _,r in ipairs(rim) do method(r,'SetVertexColor',c[1],c[2],c[3],1) end
 end
 local function modelStyle(v)
  local pose=v.pose or 'Stand';if pose~=lastPose then
   local id=C.poseAnimations[pose] or 0
   local supported=true
   if type(m.HasAnimation)=='function' then local ok,has=pcall(m.HasAnimation,m,id);if ok and Q.safe(has) and has==false then supported=false end end
   if not supported and pose=='Draw Weapon' and type(m.HasAnimation)=='function' then local ok,has=pcall(m.HasAnimation,m,90);if ok and Q.safe(has) and has==true then id=90;supported=true end end
   local played=supported and (method(m,'SetAnimation',id,0) or method(m,'SetSequence',id))
   p.poseSupported=played
   if not played then if not method(m,'SetAnimation',0) then method(m,'SetSequence',0) end end
   lastPose=pose
  end
  local light=v.light or 'Natural';if light~=lastLight then
   local c=({Natural={1,1,1,.6},Warm={1,.76,.52,.55},Cool={.57,.76,1,.55},Soft={1,1,1,.85}})[light] or {1,1,1,.6}
   if not method(m,'SetLight',true,{omnidirectional=false,point={x=-1,y=0,z=1},ambientIntensity=c[4],ambientColor={r=c[1],g=c[2],b=c[3]},diffuseIntensity=.8,diffuseColor={r=c[1],g=c[2],b=c[3]}}) then method(m,'SetLight',true,false,-1,0,1,c[4],c[1],c[2],c[3],.8,c[1],c[2],c[3]) end;lastLight=light
  end
 end
 local modelGUID,modelUnit
 function p:render(v,unit,force)
  self:hideArt();style(v);local guid=unit and Q.call(UnitGUID,unit)
  portraitBackground(bg,v.theme,w,h)
  local function fallback(allowPortrait)
   modelGUID=nil;modelUnit=nil;lastPose=nil;lastLight=nil;self.panSupported=false;self.pitchSupported=false;self.poseSupported=false
   if m then m:Hide();method(m,'ClearModel') end
   icon:SetTexture('Interface\\Icons\\INV_Misc_QuestionMark');icon:Show()
   if allowPortrait and type(SetPortraitTexture)=='function' then pcall(SetPortraitTexture,icon,unit) end
   self:setReady(false)
  end
  if not unit or Q:SafetyActive() then fallback(false);return false end
  if not m then fallback(true);return false end
  local reload=force or not self.modelReady or not guid or modelGUID~=guid or modelUnit~=unit
  if reload then
   -- Forever may refuse SetUnit on a hidden widget. Keep the model while hidden
   -- and show our own model before assigning the unit, never borrow Blizzard's frame.
   method(m,'SetKeepModelOnHide',true);m:Show()
   if not method(m,'SetUnit',unit) then fallback(true);return false end
   method(m,'RefreshCamera');method(m,'SetCamera',1)
   lastPose=nil;lastLight=nil
  end
  modelGUID=guid;modelUnit=unit
  method(m,'SetRotation',math.rad(tonumber(v.angle) or 0));self.pitchSupported=method(m,'SetPitch',math.rad(tonumber(v.pitch) or 0));method(m,'SetCamDistanceScale',tonumber(v.zoom) or 1.5);local height=tonumber(v.height) or 0;local pan=tonumber(v.pan) or 0; self.panSupported=method(m,'SetPosition',0,pan,height);icon:Hide();m:Show();modelStyle(v);self:setReady(true);return true
 end
 function p:replayPose(v) if not self.modelReady or Q:SafetyActive() then return false end;lastPose=nil;modelStyle(v);return self.poseSupported end
 function p:interaction(adjust)
  self:EnableMouse(true);self:EnableMouseWheel(true)
  self:SetScript('OnMouseWheel',function(_,delta) if self.modelReady and not Q:SafetyActive() then adjust('zoom',delta>0 and -.1 or .1,.5,2) end end)
  local x,y,held
  local function stop() x=nil;y=nil;held=nil;self:SetScript('OnUpdate',nil) end
  self:SetScript('OnMouseDown',function(_,mouse)
   if (mouse~='LeftButton' and mouse~='RightButton') or not self.modelReady or Q:SafetyActive() then return end
   local cx,cy=Q.call(GetCursorPosition);if not Q.safe(cx) or not Q.safe(cy) or type(cx)~='number' or type(cy)~='number' then return end
   x,y,held=cx,cy,mouse
   self:SetScript('OnUpdate',function()
    if not self.modelReady or Q:SafetyActive() or (type(IsMouseButtonDown)=='function' and Q.call(IsMouseButtonDown,held)~=true) then stop();return end
    local cx,cy=Q.call(GetCursorPosition);if not x or not Q.safe(cx) or not Q.safe(cy) or type(cx)~='number' or type(cy)~='number' then stop();return end
    local dx,dy=cx-x,cy-y
    local scale=Q.call(self.GetEffectiveScale,self) or 1;if type(scale)~='number' or scale<=0 then scale=1 end
    if math.abs(dx)>=2 then x=cx;if held=='LeftButton' then adjust('angle',dx*.7/scale,-180,180) elseif self.panSupported then adjust('pan',dx*.0015/scale,-1,1) end end
    if math.abs(dy)>=2 then y=cy;if self.panSupported then adjust('height',dy*.0015/scale,-1,1) end end
   end)
  end)
  self:SetScript('OnMouseUp',stop);self:HookScript('OnHide',stop)
 end
 return p
end
local function cycle(list,id,step)
 if #list==0 then return nil end
 local index=0;for i,r in ipairs(list) do if r.id==id then index=i;break end end
 local n=(index+step)%(#list+1);return n>0 and list[n] or nil
end
local function buildEditor()
 local f=frame('QuietHorizonCardEditor','ROLEPLAY CARD',782,714);editor=f
 Q.bookGutter(f,258,48,80,12)
 local p=portrait(f,18,-55,230,350);f.portrait=p
 local stat=label(f,'',30,-650,710)
 if stat.SetTextColor then stat:SetTextColor(1,1,1,1) end
 local modelHint=label(f,'Left drag: turn. Right drag: pan. Wheel: zoom.',18,-578,230)
 local function draft() local r=C.record();return r and r.draft end
 local function changed() reviewed=nil;reviewedStamp=nil;C.unpublish();N.cancel();stat:SetText('Private draft saved locally. Review and publish only if you want others to see it.') end
 local function render(force) local d=draft();if d then return p:render(d,'player',force) end end
 local function adjust(k,delta,lo,hi) local d=draft();if not d or not p.modelReady or Q:SafetyActive() or (k=='pitch' and not p.pitchSupported) then return end;local old=tonumber(d[k]) or 0;local v=k=='angle' and ((old+delta+180)%360-180) or math.max(lo,math.min(hi,old+delta));if v~=old then d[k]=v;changed();render() end end
 p:interaction(adjust)
 local modelButtons={}
 modelButtons[#modelButtons+1]=button(f,'Rotate left',18,-412,111,function()adjust('angle',-15,-180,180)end);modelButtons[#modelButtons+1]=button(f,'Rotate right',137,-412,111,function()adjust('angle',15,-180,180)end)
 modelButtons[#modelButtons+1]=button(f,'Zoom in',18,-440,111,function()adjust('zoom',-.1,.5,2)end);modelButtons[#modelButtons+1]=button(f,'Zoom out',137,-440,111,function()adjust('zoom',.1,.5,2)end)
 local raise=button(f,'Move up',18,-496,111,function()adjust('height',.025,-1,1)end);local lower=button(f,'Move down',137,-496,111,function()adjust('height',-.025,-1,1)end)
 local left=button(f,'Move left',18,-524,111,function()adjust('pan',-.025,-1,1)end);local right=button(f,'Move right',137,-524,111,function()adjust('pan',.025,-1,1)end)
 modelButtons[#modelButtons+1]=raise;modelButtons[#modelButtons+1]=lower;modelButtons[#modelButtons+1]=left;modelButtons[#modelButtons+1]=right
 local pitchUp=button(f,'Pitch up',18,-552,111,function()adjust('pitch',5,-45,45)end);local pitchDown=button(f,'Pitch down',137,-552,111,function()adjust('pitch',-5,-45,45)end)
 modelButtons[#modelButtons+1]=pitchUp;modelButtons[#modelButtons+1]=pitchDown
 p.onReady=function(ready)
  for _,b in ipairs(modelButtons) do if ready then b:Enable() else b:Disable() end end
  if not p.panSupported then raise:Disable();lower:Disable();left:Disable();right:Disable() end
  if not p.pitchSupported then pitchUp:Disable();pitchDown:Disable() end
  modelHint:SetText(ready and (p.panSupported and 'Left drag: turn. Right drag: pan. Wheel: zoom.' or 'Drag: turn. Wheel: zoom. Pan unavailable.') or '3D unavailable. Try Full body.')
 end
 button(f,'Full body',18,-468,111,function()
  local d=draft();if not d or Q:SafetyActive() then return end
  if d.angle~=0 or d.zoom~=1.5 or d.height~=0 or (tonumber(d.pan) or 0)~=0 or (tonumber(d.pitch) or 0)~=0 then d.angle=0;d.zoom=1.5;d.height=0;d.pan=0;d.pitch=0;changed() end
  if not render(true) then stat:SetText('3D model unavailable. Try Full body again outside combat. Publishing is not required.') end
 end)
 local styling
 local background=button(f,'Portrait style',137,-468,111,function()
  if Q:SafetyActive() then return end
  if not styling then
   styling=frame('QuietHorizonCardStyle','PORTRAIT STYLE',390,290)
   -- Open over the right page, leaving the portrait visible for live preview.
   styling:ClearAllPoints();styling:SetPoint('TOPLEFT',f,'TOPLEFT',270,-50)
   local poseStatus=label(styling,'Click a setting to change it. Animations affect only this model.',18,-49,354)
   for i,entry in ipairs({{'theme',C.themes,'Background'},{'border',C.borders,'Border'},{'light',C.lights,'Lighting'},{'pose',C.poses,'Model pose'}}) do
    local key,list,caption=entry[1],entry[2],entry[3];local b
    local function refresh() local d=draft();local value=d and d[key] or list[1];b:SetText(caption..': '..(key=='theme' and (portraitNames[value] or value) or value)) end
    b=button(styling,caption,18,-92-(i-1)*32,354,function() local d=draft();if not d then return end;local n=1;for j,t in ipairs(list) do if t==d[key] then n=j end end;d[key]=list[n%#list+1];changed();render();refresh();poseStatus:SetText(key=='pose' and (p.poseSupported and 'Model animation selected. Replay to play it again.' or 'Animation unavailable for this model; standing used.') or 'Preview updated. Review before publishing.') end)
    styling:HookScript('OnShow',refresh)
   end
   button(styling,'Replay animation',18,-228,354,function() local d=draft();if d then poseStatus:SetText(p:replayPose(d) and 'Playing model animation.' or 'Animation unavailable for this model.') end end)
   f:HookScript('OnHide',function()styling:Hide()end)
  end
  styling:Show()
 end)
 local artLabel=label(f,'Optional artwork ID (external sharing only)',18,-603,230)
 local art=Q.box(f,18,-619,230,24,48,false)
 label(f,'Public name',268,-55,440);local name=Q.box(f,268,-72,464,24,80,false)
 label(f,'Public title (optional)',268,-101,440);local title=Q.box(f,268,-118,464,24,80,false)
 label(f,'Invitation to roleplay (optional)',268,-147,440);local hook=Q.box(f,268,-164,464,24,160,false)
 local function items() local out={};for _,r in ipairs({f:GetRegions()}) do if r:GetObjectType()=='FontString' then out[r]=true end end;for _,r in ipairs({f:GetChildren()}) do out[r]=true end;return out end
 local existing=items()
 local sheetLabel=label(f,'',268,-226,460);local toggles={}
 local rumorLabel=label(f,'',268,-311,460);local selectedLabel=label(f,'',268,-368,460)
 local preview=Q.scrollBox(f,268,-432,464,150,5000,true);local previewFrame=preview:GetParent():GetParent();existing[previewFrame]=true
 local rumorCursor
 local function selections()
  local d=draft();if not d then return end
  local sheet='None';for _,s in ipairs(C.sheets()) do if s.id==d.sheet then sheet=C.clean(s.title,80) end end
  sheetLabel:SetText('Optional Quill sheet: '..sheet)
  for k,b in pairs(toggles) do b:SetText((d.fields[k] and '[x] ' or '[ ] ')..k) end
  local rtitle='None';for _,r in ipairs(C.rumors()) do if r.id==rumorCursor then rtitle=C.clean(r.title,80) end end
  rumorLabel:SetText('Eligible Campfire rumor: '..rtitle)
  local list={};for _,id in ipairs(d.rumors) do for _,r in ipairs(C.rumors()) do if r.id==id then list[#list+1]=C.clean(r.title,60) end end end
  selectedLabel:SetText('Selected ('..#d.rumors..'/3): '..table.concat(list,', '))
 end
 button(f,'Next sheet / none',268,-244,160,function()local d=draft();if not d then return end;local r=cycle(C.sheets(),d.sheet,1);d.sheet=r and r.id;d.fields={};changed();selections()end)
 for i,k in ipairs(C.fields) do local key=k;toggles[k]=button(f,k,268+(i-1)*92,-274,90,function()local d=draft();if not d or not d.sheet then stat:SetText('Choose a sheet first.');return end;d.fields[key]=not d.fields[key];changed();selections()end) end
 button(f,'Next rumor',268,-330,115,function()local r=cycle(C.rumors(),rumorCursor,1);rumorCursor=r and r.id;selections()end)
 button(f,'Add / remove',388,-330,130,function()local d=draft();if not d or not rumorCursor then return end;for i,id in ipairs(d.rumors) do if id==rumorCursor then table.remove(d.rumors,i);changed();selections();return end end;if #d.rumors>=3 then stat:SetText('Remove a rumor first (maximum three).');return end;d.rumors[#d.rumors+1]=rumorCursor;changed();selections()end)
 button(f,'Clear rumors',523,-330,130,function()local d=draft();if d then d.rumors={};changed();selections() end end)
 local optional={artLabel,art};for w in pairs(items()) do if not existing[w] then optional[#optional+1]=w end end
 local syncing=false
 for k,box in pairs({name=name,title=title,hook=hook,art=art}) do local key=k;box:HookScript('OnTextChanged',function(self)if syncing then return end;local d=draft();if d then d[key]=self:GetText();changed() end end) end
 local identity=button(f,'Use RP profile identity',440,-244,292,function() local v=Q.RP and Q.RP.identity('player');if not v then stat:SetText('No readable RP profile identity. Type a public name instead.');return end;name:SetText(v.name);title:SetText(v.title) end)
 optional[#optional+1]=identity
 local reviewButton=button(f,'Review exact card',268,-402,170,function()local v,s,stamp=C.preview();reviewed=s;reviewedStamp=stamp;preview:SetText(v and C.text(v) or 'Cannot preview. Enter a name, remove unavailable sources, or correct artwork ID.');if preview.ResetEditorScroll then preview:ResetEditorScroll() end;stat:SetText(v and 'Review the text and portrait, then Publish if you approve.' or 'Card incomplete or source unavailable.');render() end)
 button(f,'Publish',268,-588,145,function()if Q:SafetyActive() then stat:SetText('Publish outside combat.');return end;if C.publish(reviewed,reviewedStamp) then stat:SetText('Published: other players may request this card. Copies may persist.') else stat:SetText('Review the current card first. Check TRP3 identity and sources.') end end)
 button(f,'Unpublish',424,-588,145,function()C.unpublish();N.cancel();stat:SetText('Unpublished. Previously received copies cannot be recalled.')end)
 local more=button(f,'Optional details >',268,-194,464,function() end)
 local advanced=false
 local function layout()
  for _,w in ipairs(optional) do if advanced then w:Show() else if w.ClearFocus then w:ClearFocus() end;w:Hide() end end
  more:SetText(advanced and '< Basic card' or 'Optional details >  (sheet, rumors, styling)')
  reviewButton:ClearAllPoints();reviewButton:SetPoint('TOPLEFT',f,'TOPLEFT',268,advanced and -402 or -238)
  previewFrame:ClearAllPoints();previewFrame:SetPoint('TOPLEFT',268,advanced and -432 or -269);previewFrame:SetSize(464,advanced and 150 or 307)
 end
 more:SetScript('OnClick',function() if f.qhCompact then return end;advanced=not advanced;layout() end)
 button(f,'Request safety',580,-588,152,function() Q:OpenCardBlacklist() end)
 f.qhOptional=more;f.qhOptionalControls=optional;layout()
 local manage=button(f,'My cards',350,-18,260,function() Q:OpenCardManager() end)
 function f:refreshCard() local d=draft();if not d then f:Hide();return end;syncing=true;if d.name==nil then d.name=C.clean(Q.call(UnitName,'player') or Q.call(UnitFullName,'player') or '',80) end;name:SetText(d.name or '');title:SetText(d.title or '');hook:SetText(d.hook or '');art:SetText(d.art or '');syncing=false;reviewed=nil;reviewedStamp=nil;rumorCursor=nil;local l=C.library();manage:SetText('My cards ('..l.active..'/'..#l.cards..')');preview:SetText('Start with your public name. Title and invitation are optional. Review exact card to see what others would receive. You can stop here and keep a private draft.');selections();render(true);stat:SetText(C.public() and 'Published. Editing will unpublish until reviewed again.' or 'Private draft. 1. Enter a name. 2. Review exact card. 3. Publish only if you choose.')end
 f:SetScript('OnShow',function() if f.qhCompact then f.qhToggleCompact() end;f:refreshCard()end)
 Q:AttachWindowTools(f,'cardEditor',782,714,'Roleplay Card',nil,function()f:Hide()end)
end
function Q:OpenCardManager()
 if self:SafetyActive() then return self:Print('Manage cards outside combat.') end
 if not manager then
  local f=frame('QuietHorizonCardManager','MY ROLEPLAY CARDS',540,455);manager=f
  label(f,'Keep up to 30 cards for this character. Only the active card can be published. Switching or creating a card unpublishes it until you review again.',18,-49,504)
  local current=label(f,'',18,-101,250,'GameFontNormal')
  local jump=Q.box(f,280,-97,166,24,80,false);label(f,'Name or slot number',280,-83,166)
  local info=label(f,'',18,-401,504);local confirmID
  local transfer=Q.scrollBox(f,18,-248,504,112,3000,false)
  f.transfer=transfer
  local function refresh() local l=C.library();local r=C.record();if l and r then current:SetText(l.active..' / '..#l.cards..'  |  '..C.cardLabel(r)) end end
  local function action(fn)
   if Q:SafetyActive() then info:SetText('Manage cards outside combat.');return end
   confirmID=nil;local ok,msg=fn();if ok then if editor then editor:refreshCard() end;refresh();info:SetText(C.public() and 'Active card is published.' or 'Active card is private. Review and publish when ready.') else info:SetText(msg or 'Card action unavailable.') end
  end
  button(f,'Go',452,-97,70,function()action(function()local q=C.clean(jump:GetText(),80);local l=C.library();local n=tonumber(q);if n and n%1==0 then return C.switch(n) end;local found;for i,r in ipairs(l.cards) do if C.cardLabel(r):lower()==q:lower() then if found then return false,'Multiple matching names. Enter a slot number.' end;found=i end end;if found then return C.switch(found) end;return false,'Enter an exact card name or slot number.' end)end)
  button(f,'Previous card',18,-132,245,function()action(function()local l=C.library();return C.switch((l.active-2)%#l.cards+1)end)end)
  button(f,'Next card',277,-132,245,function()action(function()local l=C.library();return C.switch(l.active%#l.cards+1)end)end)
  button(f,'New card',18,-164,160,function()action(C.newCard)end)
  button(f,'Duplicate',190,-164,160,function()action(C.duplicate)end)
  button(f,'Delete selected',362,-164,160,function()
   local r=C.record();if not r then return end
   if confirmID~=r.id then confirmID=r.id;info:SetText('Click Delete selected again to permanently remove this card.');return end
   action(C.deleteCard)
  end)
  label(f,'BCP1: portrait design only.',18,-204,245)
  button(f,'Character Exchange',277,-199,245,function() Q:OpenCharacterExchange() end)
  button(f,'Export design',18,-370,245,function()confirmID=nil;local s=C.exportCard();if not s then info:SetText('Enter a valid public name and portrait settings first.');return end;transfer:SetText(s);transfer:SetFocus();transfer:HighlightText();info:SetText('Copy the selected text with Ctrl+C. Keep it somewhere safe.')end)
  button(f,'Import as new card',277,-370,245,function()action(function()return C.importCard(transfer:GetText())end)end)
  f:SetScript('OnShow',function()confirmID=nil;refresh();info:SetText('Choose a card or create a new one. Close to edit the active card.')end)
  f:SetScript('OnHide',function()confirmID=nil;transfer:ClearFocus();jump:ClearFocus()end)
  Q:AttachWindowTools(f,'cardManager',540,455,'My cards',nil,function()f:Hide()end)
 end
 manager:Show();if manager.Raise then manager:Raise() end
end
local exchangeWindow
function Q:OpenCharacterExchange()
 if self:SafetyActive() then return self:Print('Use Character Exchange outside combat.') end
 local X=self.Exchange;if not X then return self:Print('Character Exchange is unavailable.') end
 if not exchangeWindow then
  local f=frame('QuietHorizonCharacterExchange','CHARACTER EXCHANGE',800,720);exchangeWindow=f
  Q.bookGutter(f,358,54,62,12)
  label(f,'1. Select what to export. Card uses the active draft.',24,-57,330)
  local flags={sheet=false,rumors=false,dossier=false};local extras={};local cursor=0
  local function toggle(key,labelText,x,y)
   local b;b=button(f,labelText,x,y,326,function()flags[key]=not flags[key];b:SetText((flags[key] and '[x] ' or '[ ] ')..labelText)end);b:SetText('[ ] '..labelText)
  end
  toggle('sheet','Include linked Quill sheet',24,-82)
  toggle('rumors','Include linked card rumors',24,-110)
  toggle('dossier','Include selected dossier (bundle)',24,-138)
  local extraLabel=label(f,'Extra tales: none selected',24,-171,326)
  local choice=label(f,'',24,-195,326);local picked
  local function showChoice()
   local a=X.entries();if #a==0 then picked=nil;choice:SetText('No eligible saved tales.');return end
   cursor=(math.max(cursor,1)-1)%#a+1;picked=a[cursor];local marked=false;for _,id in ipairs(extras) do if id==picked.id then marked=true end end;choice:SetText(cursor..'/'..#a..' '..(marked and '[x] ' or '[ ] ')..picked.kind..': '..C.clean(picked.title,45))
  end
  button(f,'Next eligible entry',24,-228,158,function()cursor=cursor+1;showChoice()end)
  button(f,'Add / remove',192,-228,158,function()if not picked then return end;for i,id in ipairs(extras) do if id==picked.id then table.remove(extras,i);extraLabel:SetText('Extra entries: '..#extras..'/3');showChoice();return end end;if #extras<3 then extras[#extras+1]=picked.id;extraLabel:SetText('Extra entries: '..#extras..'/3');showChoice() end end)
  button(f,'Clear extra entries',24,-256,326,function()extras={};extraLabel:SetText('Extra entries: none selected');showChoice()end)
  label(f,'2. Author or select a portable dossier.',24,-292,330)
  local dossierStatus=label(f,'',24,-314,326)
  local dn=Q.box(f,24,-346,326,23,80,false);local dt=Q.box(f,24,-388,326,23,80,false)
  label(f,'Name',24,-331,326);label(f,'Title (optional)',24,-373,326)
  label(f,'Background / hooks (plain text, no private notes)',24,-420,326)
  local body=Q.scrollBox(f,24,-439,326,112,8000,false)
  local info=label(f,'',24,-648,750)
  local function refreshDossier()
   local r=X.selected();local active=C.record();local d=active and active.draft or {}
   dossierStatus:SetText(r and ('Selected: '..r.name..(r.guid and ' | linked' or ' | unlinked')) or 'No saved dossier selected.')
   dn:SetText(r and r.name or d.name or '');dt:SetText(r and r.title or d.title or '');body:SetText(r and r.background or '')
  end
  button(f,'Save as new dossier',24,-560,326,function()if Q:SafetyActive() then return end;local ok,msg=X.saveDossier(dn:GetText(),dt:GetText(),body:GetText());info:SetText(msg or 'Saved local dossier.');if ok then refreshDossier() end end)
  button(f,'Next dossier',24,-588,158,function()X.cycle();refreshDossier()end)
  button(f,'Link / unlink target',192,-588,158,function()if Q:SafetyActive() then return end;local ok,msg=X.linkTarget();info:SetText(msg);refreshDossier()end)
  local deleteConfirm
  button(f,'Delete selected dossier',24,-616,326,function()if Q:SafetyActive() then return end;local r=X.selected();if not r then return end;if deleteConfirm~=r then deleteConfirm=r;info:SetText('Click Delete again to remove this local dossier.');return end;deleteConfirm=nil;X.deleteDossier();refreshDossier();info:SetText('Dossier removed.')end)
  local byteCount=label(f,'3. Transfer: 0 bytes',375,-57,401)
  local transfer=Q.scrollBox(f,375,-84,401,132,X.limit,false);f.transfer=transfer
  if transfer.SetMaxBytes then pcall(transfer.SetMaxBytes,transfer,X.limit) end
  local preview=Q.scrollBox(f,375,-349,401,225,X.limit,true);f.preview=preview
  local reviewedCode
  local function resetReview()
   reviewedCode=nil;preview:SetText('');preview:ResetEditorScroll()
  end
  transfer:HookScript('OnTextChanged',function(self)
   local raw=self:GetText();byteCount:SetText('3. Transfer: '..#raw..' bytes / '..X.limit)
   resetReview();info:SetText(#raw==0 and 'Paste a complete transfer, or export a new one.' or 'Transfer changed. Preview import to validate it.')
  end)
  button(f,'Select all',375,-220,196,function()
   transfer:SetFocus();transfer:HighlightText();info:SetText('Selected the whole transfer. Ctrl+C to copy or Ctrl+V to replace.')
  end)
  button(f,'Clear transfer',580,-220,196,function()
   resetReview();transfer:SetText('');transfer:SetCursorPosition(0);transfer:ResetEditorScroll();transfer:SetFocus()
   info:SetText('Transfer cleared. Paste a new string. Saved cards, dossiers, sheets and tales are unchanged.')
  end)
  local function export(kind)
   if Q:SafetyActive() then return end;reviewedCode=nil;flags.extra=extras;local code,msg=X.export(kind,flags)
   if code then transfer:SetText(code);transfer:SetFocus();transfer:HighlightText();local p,e=X.inspect(code);preview:SetText(p and p.summary:gsub('|','||') or (e or 'Transfer created.'));info:SetText('Copy the entire selected string with Ctrl+C. No data was sent.') else info:SetText(msg or 'Export unavailable.') end
  end
  button(f,'Export card (BCP2)',375,-249,196,function()export('BCP2')end)
  button(f,'Export dossier (BCD1)',580,-249,196,function()export('BCD1')end)
  button(f,'Export character bundle (BCC1)',375,-277,401,function()export('BCC1')end)
  button(f,'Preview import',375,-310,196,function()if Q:SafetyActive() then return end;reviewedCode=nil;transfer:ClearFocus();local code=transfer:GetText();local p,msg=X.inspect(code);preview:ResetEditorScroll();preview:SetText(p and p.summary:gsub('|','||') or (msg or 'Invalid transfer.'));if p then reviewedCode=code;info:SetText('Review the preview, then Import local copies.') else info:SetText(msg or 'Invalid transfer.') end end)
  button(f,'Import local copies',580,-310,196,function()if Q:SafetyActive() then return end;local code=transfer:GetText();if not reviewedCode or reviewedCode~=code then info:SetText('Preview the exact string before importing.');return end;transfer:ClearFocus();reviewedCode=nil;local ok,msg=X.import(code);info:SetText(msg or 'Import unavailable.');if ok then if editor then editor:refreshCard() end;refreshDossier();showChoice() end end)
  label(f,'Imports create new local records. Private notes, provider profiles, publication and readiness consent are not transferred. Link an imported dossier to a target only after verifying their identity.',375,-589,401)
  f:SetScript('OnShow',function()resetReview();deleteConfirm=nil;refreshDossier();showChoice();byteCount:SetText('3. Transfer: '..#transfer:GetText()..' bytes / '..X.limit);info:SetText('Select all or Clear transfer before pasting. Preview before importing.')end)
  f:SetScript('OnHide',function()reviewedCode=nil;transfer:ClearFocus();dn:ClearFocus();dt:ClearFocus();body:ClearFocus()end)
  Q:AttachWindowTools(f,'characterExchange',800,720,'Character Exchange',nil,function()f:Hide()end)
 end
 exchangeWindow:Show();if exchangeWindow.Raise then exchangeWindow:Raise() end
end

local function buildViewer()
 local f=frame('QuietHorizonCardViewer','INSPECT ROLEPLAY CARD',864,664);viewer=f
 Q.bookGutter(f,257,48,79,12)
 Q.bookLeaf(f,688,62,84,150)
 Q.bookColophon(f,703,-280,114)
 local p=portrait(f,18,-55,230,350);f.portrait=p
 -- Match the editor viewport and never install model interaction handlers here.
 p:EnableMouse(false);p:EnableMouseWheel(false)
 label(f,"Portrait arranged by its creator.",18,-416,230)
 label(f,"Published framing and style are read-only. Notes are yours to edit.",18,-437,230)
 local text=Q.scrollBox(f,266,-55,416,444,40000,true);f.body=text
 local textPanel=text:GetParent():GetParent()
 local tab='Overview';local tabs={};local requestText='Select a player and inspect their public card.';local previewStyle
 local notePeer,syncingNote,noteOwner,noteGUID
 local notePage=CreateFrame('Frame',nil,f);notePage:SetPoint('TOPLEFT',f,'TOPLEFT',266,-55);notePage:SetSize(416,444);notePage:Hide()
 local noteTitle=label(notePage,'PERSONAL NOTES',12,-7,392,'GameFontNormal')
 noteTitle:SetWordWrap(false)
 local noteInfo=label(notePage,'Private to this character on this client. Never shared.',12,-31,392)
 local note=Q.scrollBox(notePage,0,-66,416,340,C.noteMax,false,true)
 f.noteEditor=note;f.notePage=notePage
 local noteStatus=label(notePage,'',12,-414,392)
 local function bindNote(peer)
  note:ClearFocus();notePeer=peer;noteOwner=C.owner();noteGUID=peer and peer.guid
  syncingNote=true;note:SetText(C.getNote(peer));if note.ResetEditorScroll then note:ResetEditorScroll() end;syncingNote=false
  if peer then note:Enable();noteTitle:SetText('PERSONAL NOTES: '..peer.name);noteStatus:SetText('Changes save locally as you type. Clear text to remove.')
  else note:Disable();noteTitle:SetText('PERSONAL NOTES');noteStatus:SetText('Inspect a player to add a note.') end
 end
 note:HookScript('OnTextChanged',function(self,userInput)
  if syncingNote or userInput~=true or not notePeer or C.owner()~=noteOwner or notePeer.guid~=noteGUID then return end
  if C.setNote(notePeer,self:GetText()) then noteStatus:SetText('Saved locally. Never shared.') else noteStatus:SetText('Note not saved: identity or length unavailable.') end
 end)
 local function drawTab()
  if tab=='Notes' then textPanel:Hide();notePage:Show()
  else note:ClearFocus();notePage:Hide();textPanel:Show();text:SetText(tab=='Dossier' and (Q.RP and Q.RP.dossier and Q.RP.dossier(displayPeer) or 'No profile reference.') or (display and C.section(display,tab) or requestText));if text.ResetEditorScroll then text:ResetEditorScroll() end end
  for k,b in pairs(tabs) do b:SetText(k==tab and '['..k..']' or k);if k==tab then b:LockHighlight() else b:UnlockHighlight() end end
 end
 for i,k in ipairs({'Overview','Character','Dossier','Rumors','Notes'}) do local key=k;tabs[k]=button(f,k,697,-75-(i-1)*34,126,function()if tab~=key and f.bcPageTurn then f.bcPageTurn() end;tab=key;drawTab()end);Q.bookmark(tabs[k]) end
 bindNote(nil)
 function f:noteTarget(peer) displayPeer=peer;bindNote(peer) end
 local stat=label(f,'',30,-596,788);f.status=stat
 local function currentUnit() local u=displayPeer and N.unit(displayPeer.unit);if u and u.guid==displayPeer.guid and u.key==displayPeer.key then return u.unit end end
 local localArt=false;local artToggle
 local art=button(f,'Request artwork',18,-478,230,function()local ok,msg=N.requestArt();if not ok then stat:SetText(msg) end end);art:Hide();f.art=art
 artToggle=button(f,'View local artwork',266,-507,205,function()if not display or not C.artPath(display.art) then return end;localArt=not localArt;if localArt then p:showArt(display.art);stat:SetText('Local artwork only: if blank or incorrect, choose Show model. No file downloaded.') else p:render(display,currentUnit());stat:SetText(p.modelReady and 'Live model.' or '3D unavailable. Retry / inspect target.') end;f.artToggle:SetText(localArt and 'Show model' or 'View local artwork')end);artToggle:Hide();f.artToggle=artToggle
 button(f,'Retry / inspect target',477,-507,205,function()Q:InspectRoleplayCard('target')end)
 button(f,'Block inspected character',266,-543,205,function() if displayPeer then local ok,msg=N.block(displayPeer.name);if ok then f:Hide() else stat:SetText(msg) end end end)
 button(f,'Request safety',477,-543,205,function() Q:OpenCardBlacklist() end)
 function f:clear() bindNote(nil);display=nil;displayPeer=nil;previewStyle=nil;requestText='Select a player and inspect their public card.';self.art:Hide();self.artToggle:Hide();localArt=false;tab='Overview';drawTab();p:render({theme='Studio'},nil) end
 function f:showPending(peer)
  self:clear();displayPeer=peer;bindNote(peer);self.modelLost=false;previewStyle={theme='Studio',zoom=1.5};requestText='Waiting for a published Roleplay Card from '..peer.name..'.\n\nThe model is a local game preview, not a published profile.';drawTab();p:render(previewStyle,currentUnit());self.status:SetText(N.lastStatus or 'Requesting card...')
 end
 function f:showStatus(message)
  stat:SetText(message)
  if not display then
   requestText=message..'\n\nNo published card has been received. The model is a local game preview only.'
   local ref=Q.RP and Q.RP.reference and Q.RP.reference(displayPeer)
   if ref and Q.ProfileReader then requestText=requestText..'\n\n'..Q.ProfileReader.text(ref) else requestText=requestText..'\nOpen Dossier for local character references.' end
   drawTab()
  end
 end
 function f:showCard(v,peer) self:Show();if self.qhCompact then self.qhToggleCompact() end;self.modelLost=false;previewStyle=nil;display=v;displayPeer=peer;if noteGUID~=peer.guid then bindNote(peer) end;if tab~='Notes' then tab='Overview' end;localArt=false;artToggle:SetText('View local artwork');drawTab();p:render(v,currentUnit());if C.artPath(v.art) then art:Show();artToggle:Show() else art:Hide();artToggle:Hide() end;stat:SetText('From '..peer.name..(p.modelReady and ' | Live model; rumors are not verified facts.' or ' | 3D unavailable. Retry / inspect target.'));self:Show() end
 f:SetScript('OnHide',function()f:clear();N.cancelInspect() end)
 local watch=0;f:SetScript('OnUpdate',function(_,dt)watch=watch+dt;if watch<.5 then return end;watch=0;if displayPeer and not currentUnit() and not f.modelLost then f.modelLost=true;p:render(display or previewStyle or {theme='Studio'},nil);localArt=false;artToggle:SetText('View local artwork');art:Hide();f:showStatus('Character no longer accessible. Reinspect for a fresh card.') end end)
 Q:AttachWindowTools(f,'cardViewer',864,664,'Inspect Card',nil,function()f:Hide()end)
end
local blacklistWindow
function Q:OpenCardBlacklist()
 if self:SafetyActive() then return self:Print('Open request safety outside combat.') end
 if not blacklistWindow then
  local f=frame('QuietHorizonCardBlacklist','ROLEPLAY CARD / REQUEST SAFETY',490,315);blacklistWindow=f
  label(f,'Blocked characters cannot inspect your card or request artwork. Blocking is local to this addon, not WoW chat.',16,-54,458)
  local entry=Q.box(f,18,-98,454,24,100,false)
  local info=label(f,'',18,-166,454);local selected=label(f,'',18,-210,454);local cursor=1
  local function draw() local list=N.blacklist();cursor=math.max(1,math.min(cursor,#list));selected:SetText(#list>0 and (cursor..' / '..#list..': '..list[cursor]) or 'No blocked characters.');return list[cursor] end
  button(f,'Block name',18,-130,220,function() local ok,msg=N.block(entry:GetText());info:SetText(msg or 'Blocked.');draw() end)
  button(f,'Block current target',250,-130,222,function() local u=N.unit('target');if not u or u.guid==C.owner() then info:SetText('Target another player first.');return end;local ok,msg=N.block(u.name);info:SetText(msg or 'Blocked.');draw() end)
  button(f,'Next blocked',18,-244,220,function() local list=N.blacklist();if #list>0 then cursor=cursor%#list+1 end;draw() end)
  button(f,'Unblock selected',250,-244,222,function() local k=draw();if k then N.unblock(k);info:SetText('Unblocked '..k);draw() end end)
  f:SetScript('OnShow',function() draw() end);f:SetScript('OnHide',function() entry:ClearFocus() end)
 end
 blacklistWindow:Show()
end
function Q:CardOnboarding()
 if Q.Tutorial then return end -- Shared first-use offer leads with the card lesson.
 local r=C.library();if not r or r.onboarded or Q:SafetyActive() then return end
 if type(StaticPopupDialogs)=='table' and type(StaticPopup_Show)=='function' then
  StaticPopupDialogs.QUIETHORIZON_CARD_START={text='Welcome to Quiet Horizon! A Roleplay Card lets other players inspect your public introduction and full-body character model. It is optional and private until you review and publish. Set up your card now?',button1='Set up card',button2='Later',timeout=0,whileDead=false,hideOnEscape=true,preferredIndex=3,OnAccept=function() r.onboarded=true;if Q.panel then Q.panel:Hide() end;Q:OpenRoleplayCard() end,OnCancel=function() r.onboarded=true end}
  pcall(StaticPopup_Show,'QUIETHORIZON_CARD_START')
 end
end
function Q:OpenRoleplayCard() if self:SafetyActive() then return self:Print('Open Roleplay Card outside combat.') end;local r=C.library();if r then r.onboarded=true end;if not editor then buildEditor() end;editor:Show() end
function Q:InspectRoleplayCard(unit)
 if self:SafetyActive() then return self:Print('Inspect outside combat.') end
 if not viewer then buildViewer() end;viewer:Show();local ok,result=N.inspect(unit);if ok then viewer:showPending(result) else if result~='Wait three seconds between requests.' then viewer:clear();N.cancelInspect();local peer=N.unit(unit or 'target');if peer and peer.guid~=C.owner() then viewer:noteTarget(peer) end end;viewer:showStatus(result..' | '..N.diagnostics()) end
end
N.onStatus=function(s)if viewer and viewer:IsShown() then viewer:showStatus(s) else Q:Print(s) end end
N.onCard=function(v,p)if viewer and viewer:IsShown() then viewer:showCard(v,p) end end
N.onArtwork=function(sender,asset)
 Q:Print(sender..' requests portrait artwork '..asset..'. No file was sent. Share externally only if you choose.')
 if not Q:SafetyActive() and type(StaticPopupDialogs)=='table' and type(StaticPopup_Show)=='function' then
  StaticPopupDialogs.QUIETHORIZON_CARD_ART={text='%s requested your optional artwork. No file was sent. Share externally only if you choose.',button1='Block requester',button2='Dismiss',timeout=0,whileDead=false,hideOnEscape=true,preferredIndex=3,OnAccept=function(_,data) if data then N.block(data) end end}
  pcall(StaticPopup_Show,'QUIETHORIZON_CARD_ART',sender,nil,sender)
 end
end
-- Modern extension or guarded legacy post-hook. Never replace secure handlers.
local function installMenu()
 if type(Menu)~='table' or type(Menu.ModifyMenu)~='function' then
  if type(hooksecurefunc)~='function' or type(UnitPopup_ShowMenu)~='function' or type(UIDropDownMenu_AddButton)~='function' then return end
  pcall(hooksecurefunc,'UnitPopup_ShowMenu',function(dropdown,which,unit)
   if Q:SafetyActive() or not Q.safe(unit) or type(unit)~='string' or not Q.safe(which) or type(which)~='string' or (UIDROPDOWNMENU_MENU_LEVEL or 1)~=1 then return end
   if not ({PLAYER=true,ENEMY_PLAYER=true,PARTY=true,RAID_PLAYER=true,TARGET=true})[which] then return end
   local target=N.unit(unit);if not target or target.guid==C.owner() then return end
   local info={text='Inspect Roleplay Card',notCheckable=true,func=function()local u=N.unit(unit);if u and u.guid==target.guid and u.key==target.key then Q:InspectRoleplayCard(unit) end end}
   pcall(UIDropDownMenu_AddButton,info,1)
  end);return
 end
 for _,tag in ipairs({'MENU_UNIT_PLAYER','MENU_UNIT_ENEMY_PLAYER','MENU_UNIT_PARTY','MENU_UNIT_PARTY1','MENU_UNIT_RAID_PLAYER'}) do
  pcall(Menu.ModifyMenu,tag,function(_,root,context)
   if Q:SafetyActive() or not Q.safe(context) or type(context)~='table' or not Q.safe(context.unit) or type(context.unit)~='string' then return end
   local unit=context.unit;local target=N.unit(unit);if not target or target.guid==C.owner() then return end
   root:CreateButton('Inspect Roleplay Card',function()local u=N.unit(unit);if u and u.guid==target.guid then Q:InspectRoleplayCard(unit) end end)
  end)
 end
end
local e=CreateFrame('Frame');e:RegisterEvent('PLAYER_LOGIN');e:SetScript('OnEvent',installMenu)

function Q:RefreshCardDraft() if editor and editor:IsShown() then editor:refreshCard() end end
