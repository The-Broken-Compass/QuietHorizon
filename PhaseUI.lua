-- A small, lazy book workspace. No frames or companion dependencies until opened.
local _,A=...
function A.phaseWindow(title,help,actions)
 local f=CreateFrame('Frame',nil,UIParent,'BackdropTemplate');f:SetSize(740,560);if UIParent and UIParent.GetWidth and UIParent.GetHeight then f:SetScale(math.min(1,UIParent:GetWidth()/760,UIParent:GetHeight()/580)) end;if f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(true)end;f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing);f:SetClampedToScreen(true)
 if A.bookWindow then A.bookWindow(f) end
 local function label(text,x,y,w,font) local l=f:CreateFontString(nil,'OVERLAY',font or 'GameFontHighlight');l:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);l:SetWidth(w);l:SetJustifyH('LEFT');l:SetText(text);return l end
 label(title,28,-25,620,'GameFontNormalLarge');label(help,28,-52,670)
 local function edit(x,y,w,h,multi)
  local parent=f;local scroll
  if multi then scroll=CreateFrame('ScrollFrame',nil,f,'UIPanelScrollFrameTemplate');scroll:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);scroll:SetSize(w,h);parent=scroll end
  local e=CreateFrame('EditBox',nil,parent,not multi and 'InputBoxTemplate' or nil);e:SetAutoFocus(false);e:SetFontObject('ChatFontNormal');e:SetSize(w-(multi and 22 or 0),h);if multi then e:SetMultiLine(true);e:SetTextInsets(4,4,4,4) end;e:SetMaxLetters(multi and 200000 or 150);e:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
  if scroll then scroll:SetScrollChild(e);e:SetScript("OnTextChanged",function(self) if self.GetStringHeight then self:SetHeight(math.max(h,self:GetStringHeight()+24)) end end) else e:SetPoint('TOPLEFT',f,'TOPLEFT',x,y) end;return e
 end
 label('Name / title',28,-105,320);label('Selection numbers / second field',375,-105,330)
 local name=edit(30,-125,330,25);local arg=edit(375,-125,330,25);local body=edit(30,-169,675,220,true)
 local status=label('Ready. Use List / help for numbered selections.',30,-410,675)
 local function button(text,x,y,w,fn) local b=CreateFrame('Button',nil,f,'UIPanelButtonTemplate');b:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);b:SetSize(w,25);b:SetText(text);b:SetScript('OnClick',fn);return b end
 button('x',680,-20,28,function()f:Hide()end)
 local state={}
 f:HookScript('OnHide',function()state={};name:ClearFocus();arg:ClearFocus();body:ClearFocus()end)
 BrokenCompassPhaseWindows=BrokenCompassPhaseWindows or {};table.insert(BrokenCompassPhaseWindows,f)
 f.phaseFields={name=name,arg=arg,body=body,status=status}
 for i,item in ipairs(actions) do local action=item;button(action[1],30+((i-1)%4)*170,-448-math.floor((i-1)/4)*31,160,function()
  if InCombatLockdown and InCombatLockdown() then return end
  local ok,msg,out=pcall(action[2],name:GetText(),arg:GetText(),body:GetText(),state)
  if not ok then status:SetText('Action failed: '..tostring(msg));return end
  status:SetText(tostring(msg or 'Done.'):gsub('|','||'));if type(out)=='string' then body:SetText(out);body:SetCursorPosition(0) end
 end) end
 f:RegisterEvent('PLAYER_REGEN_DISABLED');f:RegisterEvent('UI_SCALE_CHANGED');f:RegisterEvent('DISPLAY_SIZE_CHANGED');f:SetScript('OnEvent',function(_,event)if event=='PLAYER_REGEN_DISABLED' then f:Hide() elseif UIParent and UIParent.GetWidth and UIParent.GetHeight then f:SetScale(math.min(1,UIParent:GetWidth()/760,UIParent:GetHeight()/580)) end end);f:Hide();return f
end
