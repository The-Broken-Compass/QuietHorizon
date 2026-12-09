local _,Q = ...
local G = _G
local f, syncing
local modes = {"Explore","Roleplay","Adventure","Default"}
local quickbar
local function selectMode(name)
    if f and f:IsShown() then f:Hide() end
    Q:Preset(name)
end
local function markActive(buttons)
    local mode=Q:Mode()
    for name,b in pairs(buttons) do
        if name==mode then b:LockHighlight() else b:UnlockHighlight() end
    end
end
local function label(parent, text, font, x, y)
    local t=parent:CreateFontString(nil,"OVERLAY",font or "GameFontNormal")
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    t:SetJustifyH("LEFT"); t:SetText(text)
    return t
end
local function button(parent,text,x,y,w,h,callback)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,h); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    b:SetText(text); b:SetScript("OnClick",callback)
    return b
end
local function checkbox(parent,text,key,x,y)
    local b=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    local t=b:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    t:SetPoint("LEFT",b,"RIGHT",3,0); t:SetText(text)
    b:SetScript("OnClick",function(self) if not syncing then Q:Set(key,self:GetChecked()==true) end end)
    parent.controls[key]=b
    return b
end
local function slider(parent,key,title,x,y,minV,maxV,step,formatter)
    local t=label(parent,title,"GameFontHighlight",x,y)
    local val=parent:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    val:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-28,y)
    local s=CreateFrame("Slider",nil,parent)
    s:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y-22)
    s:SetSize(416,16); s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(minV,maxV); s:SetValueStep(step); s:SetObeyStepOnDrag(true)
    local track=s:CreateTexture(nil,"BACKGROUND")
    track:SetPoint("LEFT",s,"LEFT",0,0); track:SetPoint("RIGHT",s,"RIGHT",0,0)
    track:SetHeight(5); track:SetColorTexture(.22,.32,.34,1)
    local thumb=s:CreateTexture(nil,"ARTWORK")
    thumb:SetSize(13,17); thumb:SetColorTexture(.47,.78,.75,1)
    s:SetThumbTexture(thumb); s:EnableMouse(true)
    s:SetScript("OnValueChanged",function(_,v)
        val:SetText(formatter(v))
        if not syncing then Q:Set(key,v) end
    end)
    parent.controls[key]={slider=s,value=val,format=formatter}
end
local function pct(v) return ("%d%%"):format(math.floor(v*100+0.5)) end
local function shoulder(v)
    if math.abs(v)<0.01 then return "Centered" end
    return ("%.2f  %s"):format(math.abs(v),v<0 and "Left" or "Right")
end
local function build()
    f=CreateFrame("Frame","QuietHorizonSettings",UIParent,"BackdropTemplate")
    Q.panel=f
    f:SetSize(480,850); f:SetPoint("CENTER")
    local h=UIParent:GetHeight()
    if h and h<900 then f:SetScale(math.max(.60,h/900)) end
    f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true)
    f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",
        edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
    f:SetBackdropColor(.045,.065,.078,.98); f:SetBackdropBorderColor(.24,.42,.43,1)
    f.controls={}
    local heading=label(f,"QUIET HORIZON","GameFontNormalLarge",25,-20)
    heading:SetTextColor(.66,.88,.84)
    label(f,"A clearer view of Azeroth  /  v"..Q.version,"GameFontDisableSmall",26,-48)
    local close=CreateFrame("Button",nil,f,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-5,-5)
    checkbox(f,"Enable immersion","enabled",21,-70)
    checkbox(f,"Shoulder camera","camera",249,-70)
    checkbox(f,"Center camera during combat","centerCombat",21,-99)
    checkbox(f,"Quick mode buttons","quickbar",249,-99)
    label(f,"VIEW MODES  /  CLICK TO APPLY","GameFontNormalSmall",26,-138)
    f.modeButtons={}
    for i,name in ipairs(modes) do
        local mode=name
        f.modeButtons[mode]=button(f,mode,25+(i-1)*109,-158,105,27,function() selectMode(mode) end)
    end
    f.preset=label(f,"","GameFontHighlightSmall",26,-193)
    slider(f,"shoulder","Camera offset",26,-218,-3,3,.05,shoulder)
    slider(f,"tracker","Quest tracker opacity",26,-274,.1,1,.05,pct)
    slider(f,"map","Minimap opacity",26,-330,.1,1,.05,pct)
    slider(f,"utility","Menus and bags opacity",26,-386,.1,1,.05,pct)
    slider(f,"chat","Chat opacity",26,-442,.1,1,.05,pct)
    slider(f,"bars","Action bars and XP opacity (0% hides)",26,-498,0,1,.05,pct)
    checkbox(f,"Enhanced graphics (native effects)","graphics",21,-543)
    checkbox(f,"Minimap button","minimapButton",311,-543)
    checkbox(f,"Contextual views","contextual",21,-573)
    checkbox(f,"Dialogue focus","dialogueFocus",249,-573)
    checkbox(f,"Zone introductions","zoneTitles",21,-602)
    checkbox(f,"Reduce motion","reduceMotion",249,-602)
    checkbox(f,"Smooth shoulder camera","smoothCamera",21,-631)
    checkbox(f,"Travel view","travelView",249,-631)
    checkbox(f,"High-contrast guides","highContrast",21,-660)
    f.graphicsStatus=label(f,"","GameFontHighlightSmall",26,-695)
    f.graphicsStatus:SetWidth(426)
    f.status=label(f,"","GameFontHighlightSmall",26,-725)
    f.status:SetWidth(426); f.status:SetJustifyH("LEFT")
    local hint=label(f,"HUD is revealed while this window is open. Close to preview.\nMouse over controls to reveal them; combat restores the HUD.","GameFontDisableSmall",26,-752)
    hint:SetWidth(426); hint:SetJustifyH("LEFT")
    button(f,"Reset settings",26,-807,130,25,function() Q:Reset() end)
    button(f,"Reveal HUD",166,-807,130,25,function() Q:Reveal(); f:Hide() end)
    button(f,"Photo Studio",306,-807,148,25,function() f:Hide(); if Q.TogglePhoto then Q:TogglePhoto() end end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonSettings") end
    f:Hide()
end
function Q:RefreshPanel()
    if not f then return end
    local db=Q:DB()
    if not db then return end
    syncing=true
    for key, widget in pairs(f.controls) do
        if type(widget)=="table" and widget.slider then
            widget.slider:SetValue(db[key]); widget.value:SetText(widget.format(db[key]))
        else
            widget:SetChecked(db[key])
        end
    end
    f.preset:SetText("Base view: "..Q:Mode().."  /  "..(Q.ContextLabel and Q:ContextLabel() or ""))
    markActive(f.modeButtons)
    f.status:SetText(Q:Status())
    f.graphicsStatus:SetText(Q.GraphicsStatus and Q:GraphicsStatus() or "")
    syncing=false
end
function Q:OpenPanel()
    if Q.CloseActorStage then Q:CloseActorStage() end
    if Q.PhotoActive and Q:PhotoActive() then Q:ExitPhoto() end
    if not f then build() end
    if f:IsShown() then f:Hide() else Q:RefreshPanel(); f:Show() end
end

-- Small, independently draggable mode selector. It never modifies Blizzard frames.
local function placeQuickBar()
    if not quickbar then return end
    local db=Q:DB()
    quickbar:ClearAllPoints()
    local x,y=tonumber(db.barX),tonumber(db.barY)
    if x and y and x==x and y==y and math.abs(x)<10000 and math.abs(y)<10000 then
        quickbar:SetPoint("CENTER",UIParent,"CENTER",x,y)
    else
        quickbar:SetPoint("TOP",UIParent,"TOP",0,-26)
    end
end
local function buildQuickBar()
    quickbar=CreateFrame("Frame","QuietHorizonModeBar",UIParent,"BackdropTemplate")
    quickbar:SetSize(340,30)
    quickbar:SetFrameStrata("MEDIUM")
    quickbar:SetClampedToScreen(true)
    quickbar:SetMovable(true)
    quickbar:EnableMouse(true)
    quickbar:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    quickbar:SetBackdropColor(.045,.065,.078,.92)
    quickbar:SetBackdropBorderColor(.24,.42,.43,1)
    local handle=CreateFrame("Button",nil,quickbar)
    handle:SetPoint("LEFT",quickbar,"LEFT",0,0)
    handle:SetSize(20,28)
    local grip=handle:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    grip:SetPoint("CENTER"); grip:SetText("::"); grip:SetTextColor(.66,.88,.84)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart",function() quickbar:StartMoving() end)
    handle:SetScript("OnDragStop",function()
        quickbar:StopMovingOrSizing()
        local x,y=quickbar:GetCenter()
        local px,py=UIParent:GetCenter()
        if x and y and px and py then
            local db=Q:DB()
            db.barX,db.barY=x-px,y-py
            placeQuickBar()
        end
    end)
    quickbar.modeButtons={}
    for i,name in ipairs(modes) do
        local mode=name
        local b=button(quickbar,mode,20+(i-1)*79,-3,78,24,function() selectMode(mode) end)
        quickbar.modeButtons[mode]=b
    end
    -- Low opacity until hovered, so the selector itself does not become HUD clutter.
    local timer=0
    quickbar:SetScript("OnUpdate",function(self,dt)
        timer=timer+dt
        if timer<.1 then return end
        timer=0
        local active=self:IsMouseOver()
        local target=active and 1 or .38
        if math.abs(self:GetAlpha()-target)>.01 then self:SetAlpha(target) end
    end)
    quickbar:SetAlpha(.38)
    placeQuickBar()
end
function Q:RefreshQuickBar()
    local db=Q:DB()
    if not db then return end
    if Q.PhotoActive and Q:PhotoActive() then if quickbar then quickbar:Hide() end; return end
    if db.quickbar then
        if not quickbar then buildQuickBar() end
        quickbar:Show()
        markActive(quickbar.modeButtons)
    elseif quickbar then quickbar:Hide() end
end
function Q:ResetQuickBarPosition()
    local db=Q:DB()
    db.barX,db.barY=nil,nil
    placeQuickBar()
end
