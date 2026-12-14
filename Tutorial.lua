-- Shared, local-only tutorial engine. No game actions, sharing, or publication occur automatically.
local addon,A=...
local D=A.TutorialData
if not D then return end
local T={};A.Tutorial=T
local G=_G
local function call(fn,...)
 if type(fn)~='function' then return end
 local ok,a=pcall(fn,...);if ok and not (type(issecretvalue)=='function' and issecretvalue(a)) then return a end
end
local function ready()
 if type(InCombatLockdown)=='function' and call(InCombatLockdown)~=false then return false end
 return true
end
local function db()
 local r
 if addon=='QuietHorizon' then r=A.Card and A.Card.library() else r=A.db end
 if type(r)~='table' then return end
 if type(r.tutorialGuide)~='table' then r.tutorialGuide={} end
 local s=r.tutorialGuide
 local n=tonumber(s.lesson);if not n or n~=n or n<1 or n>#D.lessons or n~=math.floor(n) then s.lesson=1 end
 local p=tonumber(s.step);if not p or p~=p or p<1 or p>3 or p~=math.floor(p) then s.step=1 end
 return s
end
T.state=db
function T.needsPrompt() local s=db();return s and s.seen~=A.version or false end
function T.acknowledge() local s=db();if s then s.seen=A.version end end
function T.reset() local s=db();if s then s.lesson=1;s.step=1;s.finished=nil;s.skipped=nil end end
function T.skip() local s=db();if s then T.acknowledge();s.skipped=true end end
function T.jump(n) local s=db();if s and type(n)=='number' and n==math.floor(n) and D.lessons[n] then s.lesson=n;s.step=1;s.finished=nil;s.skipped=nil;return true end end
function T.advance(delta)
 local s=db();if not s then return end
 s.skipped=nil
 if delta==1 then
  if s.step<3 then s.step=s.step+1
  elseif s.lesson<#D.lessons then s.lesson=s.lesson+1;s.step=1
  else s.finished=true end
 elseif delta==-1 then
  s.finished=nil
  if s.step>1 then s.step=s.step-1 elseif s.lesson>1 then s.lesson=s.lesson-1;s.step=3 end
 end
end
function T.search(query)
 if type(query)~='string' then return {} end
 query=query:lower():match('^%s*(.-)%s*$');if query=='' then return {} end
 local out={}
 for i,l in ipairs(D.lessons) do
  if (l.title..' '..table.concat(l.parts,' ')):lower():find(query,1,true) then out[#out+1]=i end
 end
 return out
end
-- Pure lesson state/search is usable in offline model tests.
if type(CreateFrame)~='function' or type(SlashCmdList)~='table' then return end
-- One coordinator across independently installed copies. It queues offers only, never content.
local C=G.BrokenCompassGuideCoordinatorV1
if not C then C={members={},order={}};G.BrokenCompassGuideCoordinatorV1=C end
C.members[addon]=T;C.order[#C.order+1]=addon
local priority={StorytellersToolkit=1,CampfireTales=2,QuietHorizon=3}
table.sort(C.order,function(a,b) return (priority[a] or 99)<(priority[b] or 99) end)
local function safeAuto()
 if not ready() then return false end
 if call(ChatEdit_GetActiveWindow) or call(GetCurrentKeyBoardFocus) then return false end
 for _,name in ipairs({'CinematicFrame','MovieFrame','GameMenuFrame','EditModeManagerFrame','PetBattleFrame','StaticPopup1','StaticPopup2','StaticPopup3','StaticPopup4'}) do
  local f=G[name];if f and call(f.IsShown,f)==true then return false end
 end
 for _,key in ipairs(C.order) do local m=C.members[key];if m.busy and m.busy() then return false end end
 return true
end
function T.busy()
 if addon=='QuietHorizon' then
  return (A.SafetyActive and A:SafetyActive()) or (A.PhotoActive and A:PhotoActive()) or (A.StageActive and A:StageActive())
 end
 return false
end
local offer,guide,search,body,heading,indicator,status,scroll,child,back,nextButton,tool,offerText,offerStart
local readButton,dockButton,baseFont,baseSize,baseFlags
local suppressHide=false
local updateView=false
local function release() if C.active==T then C.active=nil end end
function T.suspend()
 suppressHide=true
 if offer then offer:Hide() end
 if guide then guide:Hide() end
 suppressHide=false;release()
end
function C.suspendAll() if C.active then C.active.suspend() end end
local function acquire()
 if C.active and C.active~=T then C.active.suspend() end
 C.active=T
end
local function btn(f,text,x,y,w,fn)
 local b=(A.newButton and A.newButton(f) or CreateFrame('Button',nil,f,'UIPanelButtonTemplate'));b:SetSize(w,25);b:SetPoint('TOPLEFT',x,y);b:SetText(text);b:SetScript('OnClick',fn);return b
end
local function label(f,text,x,y,w,font)
 local s=f:CreateFontString(nil,'ARTWORK',font or 'GameFontHighlight');s:SetPoint('TOPLEFT',x,y);s:SetWidth(w);s:SetJustifyH('LEFT');s:SetWordWrap(true);s:SetText(text);return s
end
local function window(name,w,h)
 local f=CreateFrame('Frame',name,UIParent,'BackdropTemplate');f:SetSize(w,h);f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',18,-90)
 f:SetFrameStrata('DIALOG');f:SetClampedToScreen(true);f:EnableMouse(true);f:SetMovable(true);f:RegisterForDrag('LeftButton')
 f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing)
 f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=14,insets={left=3,right=3,top=3,bottom=3}})
 f:SetBackdropColor(.055,.075,.085,.98);f:SetBackdropBorderColor(.70,.61,.43,1)
 if A.bookWindow then A.bookWindow(f,"BookPage") end
 if f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(true) end
 if type(UISpecialFrames)=='table' then UISpecialFrames[#UISpecialFrames+1]=name end
 f:Hide();return f
end
local function fit(f,w,h)
 local x,y=call(UIParent.GetWidth,UIParent),call(UIParent.GetHeight,UIParent)
 if type(x)=='number' and type(y)=='number' and x>0 and y>0 then f:SetScale(math.max(.25,math.min(1,(x-32)/w,(y-110)/h))) end
end
-- Guide-only preferences: never resize the game HUD or mutate shared content.
function T.readSize()
 local s=db();local n=s and tonumber(s.readSize);return (n==1 or n==1.25 or n==1.5) and n or 1
end
function T.cycleReadSize()
 local s=db();if not s then return 1 end
 local n=T.readSize();s.readSize=n==1 and 1.25 or n==1.25 and 1.5 or 1;return s.readSize
end
local function reflow()
 if baseFont and baseSize and body.SetFont then body:SetFont(baseFont,baseSize*T.readSize(),baseFlags) end
 if readButton then readButton:SetText('Text: '..math.floor(T.readSize()*100)..'%') end
 local h=call(body.GetStringHeight,body) or 1;child:SetHeight(math.max(128,h+20));scroll:SetVerticalScroll(0)
end
local function dock()
 local s=db();if not s then return end
 if guide.ClearAllPoints then guide:ClearAllPoints() end
 if s.dockRight then guide:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',-18,-90) else guide:SetPoint('TOPLEFT',UIParent,'TOPLEFT',18,-90) end
 if dockButton then dockButton:SetText(s.dockRight and 'Move left' or 'Move right') end
end
local function say(text)
 if addon=='QuietHorizon' then A:Print(text) elseif A.print then A.print(text) end
end
local function render()
 local s=db();if not s then return end
 local l=D.lessons[s.lesson]
 if updateView then
  heading:SetText("What is new in "..A.version);indicator:SetText("Release introduction");body:SetText(D.update.."\n\nYour existing data and tutorial position are preserved. The full guide remains optional. Choose Continue guide to resume, or close this window.");reflow();back:Disable();nextButton:SetText("Continue guide");tool:Hide();status:SetText("Search or replay at any time.");return
 end
 if s.finished then
  heading:SetText('Tutorial complete');indicator:SetText('You are ready to explore');body:SetText('Want more detail? Open README.txt in this addon folder for the full tutorials and examples. You can replay or search the in-game guide anytime.');reflow();back:Enable();nextButton:SetText('Done');tool:Hide();status:SetText('Close when ready.');return
 end
 heading:SetText(l.title)
 indicator:SetText(('Lesson %d / %d  |  %s  (%d/3)'):format(s.lesson,#D.lessons,({'Why','Try','Check'})[s.step],s.step))
 body:SetText((l.parts[s.step]:gsub('^%u+: ',''):gsub('|','||')))
 reflow()
 if s.lesson>1 or s.step>1 then back:Enable() else back:Disable() end
 nextButton:SetText(s.finished and 'Done' or s.lesson==#D.lessons and s.step==3 and 'Finish' or 'Next')
 if l.command and s.step==2 then tool:SetText(l.button or 'Open related tool');tool:Show() else tool:Hide() end
 status:SetText(s.finished and 'Guide finished. More detailed tutorials: README.txt.' or 'Close to resume later. Full details: README / START-HERE.')
end
local function buildGuide()
 guide=window(addon..'BeginnerGuide',480,440)
 label(guide,D.title..' | Guided help',16,-12,448,'GameFontNormalLarge')
 indicator=label(guide,'',16,-39,448,'GameFontHighlightSmall')
 heading=label(guide,'',16,-62,448,'GameFontNormal')
 readButton=btn(guide,'Text: 100%',16,-103,126,function() T.cycleReadSize();reflow() end)
 dockButton=btn(guide,'Move right',148,-103,126,function() local s=db();s.dockRight=not s.dockRight;dock() end)
 if A.setEditorTextSize and A.editorTextSize then
  local editorButton
  editorButton=btn(guide,'Editor: '..A.editorTextSize()..'%',280,-103,183,function()
   local n=A.editorTextSize();n=n==100 and 125 or n==125 and 150 or 100
   if A.setEditorTextSize(n) then editorButton:SetText('Editor: '..n..'%');say('Editor text changed. Short fields may be capped to fit.') end
  end)
  guide:HookScript('OnShow',function() editorButton:SetText('Editor: '..A.editorTextSize()..'%') end)
 else label(guide,'Scroll for more',285,-109,178,'GameFontHighlightSmall') end
 scroll=CreateFrame('ScrollFrame',addon..'GuideScroll',guide,'UIPanelScrollFrameTemplate');scroll:SetPoint('TOPLEFT',16,-141);scroll:SetSize(423,128);scroll:EnableMouseWheel(true)
 child=CreateFrame('Frame',nil,scroll);child:SetSize(423,128);scroll:SetScrollChild(child)
 body=label(child,'',0,0,415,'GameFontHighlight');body:SetJustifyV('TOP')
 if body.SetSpacing then body:SetSpacing(3) end
 if body.GetFont then baseFont,baseSize,baseFlags=body:GetFont() end
 if body.SetTextColor then body:SetTextColor(1,1,1,1) end
 scroll:SetScript('OnMouseWheel',function(self,delta) self:SetVerticalScroll(math.max(0,math.min(self:GetVerticalScrollRange(),self:GetVerticalScroll()-delta*38))) end)
 back=btn(guide,'Back',16,-275,70,function() T.advance(-1);render() end)
 nextButton=btn(guide,'Next',90,-275,138,function() if updateView then updateView=false;render();return end;if db().finished then guide:Hide();return end;T.advance(1);render();if db().finished then say('Tutorial complete. More detailed tutorials are in README.txt.') end end)
 tool=btn(guide,'Open related tool',232,-275,231,function()
  if not ready() then status:SetText('Finish combat before opening a tool.');return end
  local l=D.lessons[db().lesson]
  if l.command then
   local ok,err=pcall(D.open,l.command)
   if not ok or err==false then status:SetText('Tool unavailable or blocked. Save or discard any draft, close open dialogs, then retry.') else status:SetText('Follow the written steps. Move the guide aside or close and resume anytime.') end
  end
 end)
 search=CreateFrame('EditBox',nil,guide,'InputBoxTemplate');search:SetSize(255,25);search:SetPoint('TOPLEFT',20,-311);search:SetAutoFocus(false);search:SetMaxLetters(80);search:SetFontObject('ChatFontNormal')
 label(guide,'Search for a lesson',16,-337,448,'GameFontHighlightSmall')
 local lastQuery,lastMatch='',0
 local function find()
  local query=search:GetText() or '';search:ClearFocus()
  if query~=lastQuery then lastQuery=query;lastMatch=0 end
  local found=T.search(query);if #found==0 then status:SetText('No matching lesson. Try card, save, camera or a lesson ID.');return end
  lastMatch=lastMatch%#found+1;updateView=false;T.jump(found[lastMatch]);render();status:SetText(('Search match %d / %d. Find next to cycle.'):format(lastMatch,#found))
 end
 search:SetScript('OnEnterPressed',find);search:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
 btn(guide,'Find next',282,-311,181,find)
 btn(guide,'Replay',16,-361,86,function() updateView=false;T.reset();render() end)
 btn(guide,'Skip guide',107,-361,106,function() T.skip();guide:Hide();say('Tutorial skipped. Replay anytime with '..D.slash..' tutorial replay.') end)
 btn(guide,'Close / resume later',218,-361,245,function() guide:Hide() end)
 status=label(guide,'',16,-392,448,'GameFontHighlightSmall')
 guide:SetScript('OnHide',function() search:ClearFocus();release() end)
end
function T.open(replay,lesson)
 if not db() then say('Tutorial not ready yet. Try again after loading.');return false end
 if not ready() then say('Open the tutorial outside combat.');return false end
 updateView=false;if replay then T.reset() end;if lesson then T.jump(lesson) end
 T.acknowledge();db().skipped=nil
 if offer and offer:IsShown() then suppressHide=true;offer:Hide();suppressHide=false end
 if not guide then buildGuide();dock() end
 acquire();fit(guide,480,440);guide:Show();render();return true
end
function T.openUpdate() if T.open(false) then updateView=true;render() end end
local function buildOffer()
 offer=window(addon..'TutorialOffer',405,216)
 label(offer,D.title..' | Welcome',15,-12,375,'GameFontNormalLarge')
 offerText=label(offer,'',15,-41,375,'GameFontHighlight')
 offerStart=btn(offer,'Start guide',15,-149,121,function() T.open(db().finished==true) end)
 btn(offer,'What is new?',142,-149,122,T.openUpdate)
 btn(offer,'Later',270,-149,120,function() T.acknowledge();offer:Hide() end)
 btn(offer,'Skip tutorial',15,-180,375,function() T.skip();offer:Hide();say('Use '..D.slash..' tutorial replay whenever you want the guide.') end)
 offer:SetScript('OnHide',function() if not suppressHide then T.acknowledge() end;release() end)
end
function T.showOffer()
 if not T.needsPrompt() or not safeAuto() or C.active then return end
 if not offer then buildOffer() end
 local s=db();local first=s.seen==nil
 offerText:SetText((first and D.welcome or ('Updated to '..A.version..'. See What is new? or resume the guide.'))..'\nOptional. No changes or sharing happen until you choose.')
 offerStart:SetText(s.finished and 'Replay guide' or (s.lesson>1 or s.step>1) and 'Resume guide' or 'Start guide')
 acquire();fit(offer,405,216);offer:Show()
end
-- A single lightweight pump prevents three simultaneous login prompts. Defer in combat/studios.
if not C.pump then
 local pump=CreateFrame('Frame');C.pump=pump;local elapsed=0
 pump:SetScript('OnUpdate',function(_,dt)
  elapsed=elapsed+dt;if elapsed<1.5 then return end;elapsed=0
  if C.active and not ready() then C.active.suspend();return end
  if C.active then return end
  for _,name in ipairs(C.order) do local m=C.members[name];if m.loggedIn and m.needsPrompt() then if safeAuto() then m.showOffer() end;return end end
 end)
end
local event=CreateFrame('Frame');event:RegisterEvent('PLAYER_LOGIN');event:RegisterEvent('PLAYER_REGEN_DISABLED')
pcall(event.RegisterEvent,event,'DISPLAY_SIZE_CHANGED');pcall(event.RegisterEvent,event,'UI_SCALE_CHANGED')
event:SetScript('OnEvent',function(_,e) if e=='PLAYER_LOGIN' then T.loggedIn=true elseif e=='PLAYER_REGEN_DISABLED' then if C.active==T then T.suspend() end elseif C.active==T then if guide and guide:IsShown() then fit(guide,480,440) elseif offer and offer:IsShown() then fit(offer,405,216) end end end)
if call(IsLoggedIn)==true then T.loggedIn=true end
-- Slash entry works even if Horizon hides the minimap. Existing commands are untouched.
local old=SlashCmdList[D.slashKey]
SlashCmdList[D.slashKey]=function(msg)
 local v=type(msg)=='string' and msg:lower():match('^%s*(.-)%s*$') or ''
 if v=='tutorial' or v=='guide' or v=='tutorial resume' then T.open(false)
 elseif v=='tutorial replay' then T.open(true)
 elseif v=='tutorial skip' then T.skip();T.suspend()
 elseif v=='tutorial new' then T.openUpdate()
 elseif v:match('^tutorial%s+%d+$') then T.open(false,tonumber(v:match('%d+$')))
 elseif v=='text' or v:match('^text%s+%d+$') then
  local n=tonumber(v:match('%d+$'))
  local ok=n and A.setEditorTextSize and A.setEditorTextSize(n)
  local message=ok and ('Editor text preference: '..n..'%. Short fields may be capped to fit.') or ('Editor text: '..D.slash..' text 100, 125 or 150. Applies to supported text fields; Tab / Shift-Tab moves between visible editable fields in the same form.')
  if A.Print then A:Print(message) elseif A.print then A.print(message) end
 elseif old then return old(msg) end
end
-- Keep the new guide out of clean Horizon captures, including companion guides.
function T.hideForCapture() C.suspendAll() end
function T.tip(widget,text,lesson)
 if not widget or not widget.HookScript then return end
 widget:HookScript('OnEnter',function(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(text,1,.85,.55,true)
  GameTooltip:AddLine('More help: '..D.slash..' tutorial '..lesson,1,1,1,true);GameTooltip:Show()
 end)
 widget:HookScript('OnLeave',function(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
end
for _,item in ipairs(A.TutorialTargets or {}) do T.tip(item[1],item[2],item[3]) end

