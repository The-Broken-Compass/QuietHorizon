-- Self-contained minimap launcher. No Ace3 or LibDBIcon dependency.
local _,Q=...
local button, menu
local defaultAngle=225
local modes={"Explore","Roleplay","Adventure","Default"}
local dragging, suppressClick=false,false
local function atan2(y,x)
    if math.atan2 then return math.atan2(y,x) end
    if x>0 then return math.atan(y/x) end
    if x<0 then return math.atan(y/x)+(y>=0 and math.pi or -math.pi) end
    return y>=0 and math.pi/2 or -math.pi/2
end
local function pointButton()
    if not button or not Minimap then return end
    local db=Q:DB()
    local degrees=tonumber(db.minimapAngle)
    if not degrees or degrees~=degrees or math.abs(degrees)>36000 then degrees=defaultAngle end
    local a=math.rad(degrees)
    local x,y=math.cos(a),math.sin(a)
    local w,h=Minimap:GetWidth(),Minimap:GetHeight()
    if not w or not h or w<=0 or h<=0 then w,h=140,140 end
    -- Honor ordinary square replacements as well as the default circular map.
    if type(GetMinimapShape)=="function" and GetMinimapShape()=="SQUARE" then
        local edge=math.max(math.abs(x),math.abs(y))
        if edge>0 then x,y=x/edge,y/edge end
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER",Minimap,"CENTER",x*(w/2+6),y*(h/2+6))
end
local function updateAngle()
    if not Minimap or not button then return end
    local mx,my=Minimap:GetCenter()
    local scale=Minimap:GetEffectiveScale()
    if not mx or not my or not scale or scale<=0 then return end
    local x,y=GetCursorPosition()
    x,y=x/scale-mx,y/scale-my
    if math.abs(x)+math.abs(y)>1 then
        Q:DB().minimapAngle=(math.deg(atan2(y,x))+360)%360
        pointButton()
    end
end
local function closeMenu()
    if menu then menu:Hide() end
end
local function choose(mode)
    closeMenu()
    if Q.panel and Q.panel:IsShown() then Q.panel:Hide() end
    Q:Preset(mode)
end
local function refreshMenu()
    if not menu then return end
    if menu.barToggle then menu.barToggle:SetText(Q:DB().quickbar and "Hide quick bar" or "Show quick bar") end
    local active=Q:Mode()
    for name,b in pairs(menu.modeButtons) do
        if name==active then b:LockHighlight() else b:UnlockHighlight() end
    end
end
local function makeMenu()
    menu=CreateFrame("Frame","QuietHorizonMinimapMenu",UIParent,"BackdropTemplate")
    menu:SetSize(188,Q.Tutorial and 361 or 361)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    menu:SetBackdropColor(.045,.065,.078,.98)
    menu:SetBackdropBorderColor(.24,.42,.43,1)
    local heading=menu:CreateFontString(nil,"OVERLAY","GameFontNormal")
    heading:SetPoint("TOP",menu,"TOP",0,-10)
    heading:SetText("Quiet Horizon")
    heading:SetTextColor(.66,.88,.84)
    menu.modeButtons={}
    for i,name in ipairs(modes) do
        local mode=name
        local item=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
        item:SetSize(164,24)
        item:SetPoint("TOP",menu,"TOP",0,-32-(i-1)*27)
        item:SetText(mode)
        item:SetScript("OnClick",function() choose(mode) end)
        menu.modeButtons[mode]=item
    end
    local photo=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
    photo:SetSize(164,24); photo:SetPoint("TOP",menu,"TOP",0,-140); photo:SetText("Photo Studio")
    photo:SetScript("OnClick",function() closeMenu(); if Q.TogglePhoto then Q:TogglePhoto() end end)
    local stage=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
    stage:SetSize(164,24); stage:SetPoint("TOP",menu,"TOP",0,-167); stage:SetText("Actor Stage")
    stage:SetScript("OnClick",function() closeMenu(); if Q.ToggleActorStage then Q:ToggleActorStage() end end)
    if Q.OpenRoleplayMode then
        local rp=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
        rp:SetSize(164,24);rp:SetPoint("TOP",menu,"TOP",0,-194);rp:SetText("Roleplay session")
        rp:SetScript("OnClick",function() closeMenu();Q:OpenRoleplayMode() end)
    end
    local card=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
    card:SetSize(164,24);card:SetPoint("TOP",menu,"TOP",0,-221);card:SetText("Roleplay Card")
    card:SetScript("OnClick",function() closeMenu();if Q.OpenRoleplayCard then Q:OpenRoleplayCard() end end)
    if Q.Tutorial then
        local help=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
        help:SetSize(164,24);help:SetPoint("TOP",menu,"TOP",0,-248);help:SetText("Help / tutorials")
        help:SetScript("OnClick",function() closeMenu();Q.Tutorial.open(false) end)
    end
    menu.barToggle=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
    menu.barToggle:SetSize(164,24);menu.barToggle:SetPoint("TOP",menu,"TOP",0,-275)
    menu.barToggle:SetScript("OnClick",function() Q:Set("quickbar",not Q:DB().quickbar);refreshMenu() end)
    local config=(Q.newButton and Q.newButton(menu) or CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"))
    config:SetSize(164,24);config:SetPoint("TOP",menu,"TOP",0,-302);config:SetText("Quick bar settings")
    config:SetScript("OnClick",function() closeMenu();Q:OpenQuickBarSettings() end)
    local hint=menu:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
    hint:SetPoint("BOTTOM",menu,"BOTTOM",0,7)
    hint:SetText("Esc to close")
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonMinimapMenu") end
    -- Global mouse notification is optional on older clients.
    pcall(menu.RegisterEvent,menu,"GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent",function(self,event)
        if event=="GLOBAL_MOUSE_DOWN" and self:IsShown() and not self:IsMouseOver() and not button:IsMouseOver() then
            closeMenu()
        end
    end)
    menu:Hide()
end
local function toggleMenu()
    if not menu then makeMenu() end
    if menu:IsShown() then closeMenu(); return end
    if Q.panel and Q.panel:IsShown() then Q.panel:Hide() end
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT",button,"BOTTOMLEFT",-3,-3)
    refreshMenu()
    menu:Show()
end
local function makeButton()
    button=CreateFrame("Button","QuietHorizonMinimapButton",Minimap)
    button:SetSize(31,31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 0)+10)
    if type(button.SetIgnoreParentAlpha)=="function" then pcall(button.SetIgnoreParentAlpha,button,true) end
    button:EnableMouse(true)
    button:RegisterForClicks("LeftButtonUp","RightButtonUp","MiddleButtonUp")
    button:RegisterForDrag("LeftButton")
    local background=button:CreateTexture(nil,"BACKGROUND")
    background:SetSize(25,25)
    background:SetPoint("CENTER",button,"CENTER",0,0)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon=button:CreateTexture(nil,"ARTWORK")
    icon:SetSize(20,20)
    icon:SetPoint("CENTER",button,"CENTER",0,1)
    icon:SetTexture("Interface\\Icons\\Ability_Hunter_EagleEye")
    icon:SetTexCoord(.08,.92,.08,.92)
    button.icon=icon
    local ring=button:CreateTexture(nil,"OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(51,51)
    ring:SetPoint("TOPLEFT",button,"TOPLEFT",0,0)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight","ADD")
    button:SetScript("OnEnter",function(self)
        if not GameTooltip or dragging then return end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:AddLine("Quiet Horizon",.66,.88,.84)
        GameTooltip:AddLine("Current view: "..(Q:Mode() or "Default"),1,1,1)
        GameTooltip:AddLine("Left-click: Settings",1,1,1)
        GameTooltip:AddLine("Shift-left-click: Guided help / tutorials",.85,.85,.75)
        GameTooltip:AddLine("Shift-right-click: Connected Compass",.85,.85,.75)
        GameTooltip:AddLine("Right-click: Modes / Studios",1,1,1)
        GameTooltip:AddLine("Middle-click: Reveal HUD",1,1,1)
        GameTooltip:AddLine("Drag: Move around minimap",.75,.75,.75)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnDragStart",function(self)
        dragging,suppressClick=true,true
        closeMenu()
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        self:SetScript("OnUpdate",updateAngle)
    end)
    button:SetScript("OnDragStop",function(self)
        updateAngle()
        dragging=false
        self:SetScript("OnUpdate",nil)
        -- Clear suppression on the next real mouse-down, not by time.
    end)
    button:SetScript("OnMouseDown",function() if not dragging then suppressClick=false end end)
    button:SetScript("OnClick",function(_,which)
        if dragging or suppressClick then return end
        if which=='RightButton' and BrokenCompassConnected and type(IsShiftKeyDown)=='function' and IsShiftKeyDown() then closeMenu();BrokenCompassConnected.open('Home');return end
        if which=='LeftButton' and Q.Tutorial and type(IsShiftKeyDown)=='function' and IsShiftKeyDown() then closeMenu();Q.Tutorial.open(false);return end
        if which=="RightButton" then toggleMenu()
        elseif which=="MiddleButton" then closeMenu(); Q:Reveal()
        else closeMenu(); Q:OpenPanel() end
    end)
    button:SetScript("OnHide",function()
        closeMenu()
        dragging=false
        button:SetScript("OnUpdate",nil)
    end)
    pointButton()
end
function Q:RefreshMinimap()
    local db=self:DB()
    if not db or not Minimap then return end
    if Q.PhotoActive and Q:PhotoActive() then if button then button:Hide() end; closeMenu(); return end
    if db.minimapButton then
        if not button then makeButton() end
        pointButton()
        button:Show()
        refreshMenu()
    elseif button then button:Hide(); closeMenu() end
end
function Q:ResetMinimapPosition()
    local db=self:DB()
    if not db then return end
    db.minimapAngle=nil
    self:Set("minimapButton",true)
end
