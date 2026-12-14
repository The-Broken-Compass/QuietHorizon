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
    local b=(Q.newButton and Q.newButton(parent) or CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"))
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
    val:SetPoint("TOPLEFT",parent,"TOPLEFT",350,y)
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
local function windowItems(frame)
    local items={}
    -- Keep BackdropTemplate textures visible when switching or collapsing.
    for _,r in ipairs({frame:GetRegions()}) do if r:GetObjectType()=="FontString" then items[#items+1]=r end end
    for _,c in ipairs({frame:GetChildren()}) do items[#items+1]=c end
    return items
end
local function clearFocusTree(w)
    if w.HasFocus and w:HasFocus() and w.ClearFocus then w:ClearFocus() end
    if w.GetChildren then for _,c in ipairs({w:GetChildren()}) do clearFocusTree(c) end end
end
local function hideItems(items)
    local visible={}
    for _,w in ipairs(items) do
        if w:IsShown() then visible[#visible+1]=w;clearFocusTree(w);w:Hide() end
    end
    return visible
end
local function showItems(items) for _,w in ipairs(items or {}) do w:Show() end end
-- Shared compact/scale controls. Never hide the actual root to minimize: Photo
-- Studio's OnHide intentionally exits the photo session.
function Q:AttachWindowTools(frame,key,width,height,compactTitle,onCapture,onClose)
    local db=Q:DB()
    if type(db.windowScale)~="table" then db.windowScale={} end
    local original=windowItems(frame)
    local compactWidth=onCapture and 326 or 224
    local compactHeight=36
    local function fit()
        local w=frame.qhCompact and compactWidth or width
        local h=frame.qhCompact and compactHeight or (frame.qhExpandedHeight or height)
        return math.min(1.25,math.max(.15,(UIParent:GetHeight()-32)/h),math.max(.15,(UIParent:GetWidth()-32)/w))
    end
    local function scale(v)
        local cap=fit();v=tonumber(v) or 1
        if v~=v then v=1 end
        v=math.max(.50,math.min(1.25,v))
        frame:SetScale(math.min(cap,frame.qhCompact and 1 or v));db.windowScale[key]=v
    end
    local minus=button(frame,"-",0,0,25,22,function() scale((db.windowScale[key] or 1)-.1) end)
    minus:ClearAllPoints();minus:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-107,-17)
    local plus=button(frame,"+",0,0,25,22,function() scale((db.windowScale[key] or 1)+.1) end)
    plus:ClearAllPoints();plus:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-79,-17)
    local grip=button(frame,"/",0,0,18,18,function() end)
    grip:ClearAllPoints();grip:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-16,16)
    local drag
    local function stopResize() drag=nil;grip:SetScript("OnUpdate",nil) end
    grip:SetScript("OnMouseDown",function(_,mouse)
        if mouse~="LeftButton" then return end
        local x,y=Q.call(GetCursorPosition)
        if type(x)~="number" or type(y)~="number" then return end
        local parentScale=Q.call(UIParent.GetEffectiveScale,UIParent) or 1
        if type(parentScale)~="number" or parentScale<=0 then return end
        drag={x=x,y=y,scale=db.windowScale[key],parentScale=parentScale}
        grip:SetScript("OnUpdate",function()
            if not drag then return end
            if type(IsMouseButtonDown)=="function" and Q.call(IsMouseButtonDown,"LeftButton")~=true then stopResize();return end
            local cx,cy=Q.call(GetCursorPosition)
            if type(cx)~="number" or type(cy)~="number" then stopResize();return end
            local dx=(cx-drag.x)/(width*drag.parentScale)
            local dy=(drag.y-cy)/(height*drag.parentScale)
            scale(drag.scale+(math.abs(dx)>math.abs(dy) and dx or dy))
        end)
    end)
    grip:SetScript("OnMouseUp",stopResize);grip:SetScript("OnHide",stopResize)
    frame.qhResizeGrip=grip
    local function hint(b,text)
        b:HookScript("OnEnter",function(self) if GameTooltip then GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(text);GameTooltip:Show() end end)
        b:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    end
    hint(minus,"Smaller");hint(plus,"Larger");hint(grip,"Drag to resize")
    local compact, saved
    local function toggle()
        if frame.qhCompact then
            frame.qhCompact=false;compact:Hide();frame:SetSize(width,frame.qhExpandedHeight or height)
            showItems(saved);scale(db.windowScale[key]);saved=nil;minus:Show();plus:Show();grip:Show();frame.qhMinimize:Show()
        else
            if Q.ClosePhotoPickers then Q:ClosePhotoPickers(frame);for _,w in ipairs(original) do Q:ClosePhotoPickers(w) end end
            if frame.qhCorrection then frame.qhCorrection:Hide() end
            if frame.qhPhotography then frame.qhPhotography:Hide() end
            if frame.qhPersonalization then frame.qhPersonalization:Hide() end
            frame.qhCompact=true;saved=hideItems(original);minus:Hide();plus:Hide();grip:Hide();frame.qhMinimize:Hide()
            frame:SetSize(compactWidth,compactHeight);compact:Show();scale(db.windowScale[key])
        end
        if key=="settings" then Q:Changed() end
    end
    frame.qhMinimize=button(frame,"_",0,0,25,22,toggle)
    hint(frame.qhMinimize,"Minimize")
    frame.qhMinimize:ClearAllPoints();frame.qhMinimize:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-51,-17)
    compact=CreateFrame("Frame",nil,frame);compact:SetAllPoints(frame)
    local title=compact:CreateFontString(nil,"OVERLAY","GameFontNormal")
    title:SetPoint("CENTER",compact,"CENTER",0,0);title:SetSize(onCapture and 112 or 152,22)
    title:SetJustifyH("CENTER");title:SetJustifyV("MIDDLE");title:SetText(compactTitle)
    if title.GetFont and title.SetFont then
        local face=title:GetFont();if face then title:SetFont(face,13,"OUTLINE") end
    end
    if title.SetWordWrap then title:SetWordWrap(false) end
    if frame.qhCardDragHandle then
        local handle=CreateFrame("Frame",nil,compact);handle:SetPoint("CENTER",compact,"CENTER",0,0);handle:SetSize(onCapture and 112 or 152,compactHeight);handle:EnableMouse(true);handle:RegisterForDrag("LeftButton");frame.qhCompactDragHandle=handle
        local function stop() if frame.qhCardMoving then frame.qhCardMoving=nil;frame:StopMovingOrSizing() end end
        handle:SetScript("OnDragStart",function() frame.qhCardMoving=true;frame:StartMoving() end);handle:SetScript("OnDragStop",stop);handle:SetScript("OnHide",stop);hint(handle,"Drag to move")
    end
    hint(button(compact,"+",9,-7,22,22,toggle),"Expand")
    if onCapture then frame.qhCompactCapture=button(compact,"Capture",35,-7,64,22,onCapture) end
    hint(button(compact,"x",compactWidth-31,-7,22,22,onClose),onCapture and "Exit photo session" or "Close")
    compact:Hide();frame.qhCompactBar=compact;frame.qhToggleCompact=toggle
    frame.qhScale=scale
    frame.qhResizePage=function(h) frame.qhExpandedHeight=h;if not frame.qhCompact then frame:SetSize(width,h);scale(db.windowScale[key]) end end
    scale(db.windowScale[key])
    frame:HookScript("OnShow",function() scale(db.windowScale[key]) end)
    local watcher=CreateFrame("Frame")
    pcall(watcher.RegisterEvent,watcher,"DISPLAY_SIZE_CHANGED");pcall(watcher.RegisterEvent,watcher,"UI_SCALE_CHANGED")
    watcher:SetScript("OnEvent",function() if frame:IsShown() then scale(db.windowScale[key]) end end)
end
local function build()
    f=CreateFrame("Frame","QuietHorizonSettings",UIParent,"BackdropTemplate")
    Q.panel=f
    f:SetSize(620,850); f:SetPoint("CENTER")
    local h=UIParent:GetHeight()
    if h and h<900 then f:SetScale(math.max(.60,h/900)) end
    f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true)
    f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",
        edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
    f:SetBackdropColor(.045,.065,.078,.98); f:SetBackdropBorderColor(.24,.42,.43,1)
    Q.bookWindow(f,"BookPage")
    f.controls={}
    local heading=label(f,"QUIET HORIZON","GameFontNormalLarge",25,-20)
    heading:SetTextColor(.66,.88,.84)
    label(f,"v"..Q.version,"GameFontDisableSmall",26,-48)
    local close=CreateFrame("Button",nil,f,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-16,-16)
    checkbox(f,"Enable immersion","enabled",21,-70)
    checkbox(f,"Shoulder camera","camera",249,-70)
    checkbox(f,"Center camera during combat","centerCombat",21,-99)
    checkbox(f,"Quick mode buttons","quickbar",249,-99)
    button(f,"Quick bar settings",26,-128,244,24,function() Q:OpenQuickBarSettings() end)
    label(f,"VIEW MODE","GameFontNormalSmall",490,-74)
    if Q.OpenRoleplayMode then button(f,"Roleplay session >",290,-128,164,24,function() f:Hide();Q:OpenRoleplayMode() end) end
    f.modeButtons={}
    for i,name in ipairs(modes) do
        local mode=name
        f.modeButtons[mode]=button(f,mode,485,-98-(i-1)*34,126,27,function() selectMode(mode) end);Q.bookmark(f.modeButtons[mode])
    end
    f.preset=label(f,"","GameFontHighlightSmall",26,-193)
    slider(f,"shoulder","Camera offset",26,-218,-3,3,.05,shoulder)
    slider(f,"tracker","Quest tracker opacity",26,-274,.1,1,.05,pct)
    slider(f,"map","Minimap opacity (0% hides)",26,-330,0,1,.05,pct)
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
    local hint=label(f,"HUD is revealed while expanded. Minimize or close to preview.\nMouse over controls to reveal them. /qh reveal restores a hidden map.","GameFontDisableSmall",26,-752)
    hint:SetWidth(426); hint:SetJustifyH("LEFT")
    button(f,"Reset settings",26,-807,130,25,function() Q:Reset() end)
    button(f,"Reveal HUD",166,-807,130,25,function() Q:Reveal(); f:Hide() end)
    button(f,"Photo Studio",306,-807,148,25,function() f:Hide(); if Q.TogglePhoto then Q:TogglePhoto() end end)
    if Q.AttachPersonalization then
        local profiles=button(f,"Profiles >",26,-779,130,24,function() end)
        Q:AttachPersonalization(f,profiles,"profile",function() return Q:DB() end,function(v) return Q:ApplyPersonalProfile(v) end)
    end
    if Q.OpenRoleplayCard then button(f,"Roleplay Card",166,-779,130,24,function() f:Hide();Q:OpenRoleplayCard() end) end
    if Q.InspectRoleplayCard then button(f,"Inspect target",306,-779,148,24,function() f:Hide();Q:InspectRoleplayCard("target") end) end
    local mainItems=windowItems(f)
    -- Appearance is a second primary-menu page, not a Photo Studio dependency.
    local appearance=CreateFrame("Frame",nil,f)
    appearance:SetPoint("TOPLEFT",f,"TOPLEFT",0,0);appearance:SetSize(480,850);appearance.controls=f.controls
    label(appearance,"PLAYER FRAME", "GameFontNormalSmall",26,-88)
    checkbox(appearance,"Hide player frame during immersion","playerHidden",21,-110)
    slider(appearance,"playerScale","Player frame size",26,-154,.5,1.5,.05,pct)
    local frameHint=label(appearance,"Only affects Blizzard's player frame. The HUD returns during combat or Reveal. Scale changes wait until safe.","GameFontDisableSmall",26,-210)
    frameHint:SetWidth(416)
    label(appearance,"GAMEPLAY COSMETICS", "GameFontNormalSmall",26,-270)
    checkbox(appearance,"Enable gameplay overlays","gameplayEffects",21,-293)
    f.gameplayTint=button(appearance,"Film: Natural",26,-331,416,27,function()
        -- picker replaces the cycling callback
    end)
    local browse=button(appearance,"Browse films",326,-331,116,27,function() end)
    f.gameplayTint:SetWidth(290)
    f.gameplayTint:SetScript("OnClick",function() Q:Set("gameplayTint",Q:NextGameplayTint()) end)
    Q:AttachPhotoPicker(appearance,browse,"Choose film treatment",function() return Q:FilmChoices() end,function(e) Q:Set("gameplayTint",e.value) end)
    slider(appearance,"gameplayStrength","Tint strength",26,-377,0,.25,.01,pct)
    slider(appearance,"gameplayVignette","Vignette",26,-433,0,1,.05,pct)
    slider(appearance,"gameplayBars","Letterbox",26,-489,0,.2,.01,pct)
    local correction=button(appearance,"Light correction presets >",26,-540,416,24,function() end)
    Q:AttachPhotoPicker(appearance,correction,"Light correction presets",function() return Q.lightPresets end,function(e) Q:Set("gameplayDim",e.dim);Q:Set("gameplayLift",e.lift) end)
    slider(appearance,"gameplayDim","Dimming (bright areas)",26,-577,0,.45,.01,pct)
    slider(appearance,"gameplayLift","Light lift (dark areas)",26,-633,0,.30,.01,pct)
    if Q.Personalization then button(appearance,"Favorite current film",26,-676,416,20,function() local on=Q.Personalization.favorite("film",Q:DB().gameplayTint);Q:Print(on and "Film favorited." or "Film removed from favorites.") end) end
    local note=label(appearance,"Cosmetic only; separate from Photo Studio. Pauses in combat, safety screens and HUD Reveal.","GameFontDisableSmall",26,-697)
    note:SetWidth(416)
    button(appearance,"Reset appearance",26,-758,190,26,function()
        for _,k in ipairs({"playerHidden","playerScale","gameplayEffects","gameplayTint","gameplayStrength","gameplayVignette","gameplayBars","gameplayDim","gameplayLift"}) do Q:Set(k,Q.defaults[k]) end
    end)
    button(appearance,"Preview HUD",244,-758,198,26,function() f:Hide() end)
    local smart=CreateFrame("Frame",nil,appearance,"BackdropTemplate")
    smart:SetSize(440,530);smart:SetPoint("CENTER",appearance,"CENTER");smart:SetFrameLevel(appearance:GetFrameLevel()+55)
    smart:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});smart:SetBackdropColor(.045,.065,.078,1);smart:SetBackdropBorderColor(.48,.72,.69,1);smart:EnableMouse(true)
    smart.controls=f.controls
    label(smart,"SMART HUD / OPTIONAL", "GameFontNormalLarge",14,-14)
    checkbox(smart,"Reveal relevant HUD on game events","smartHUD",12,-52)
    slider(smart,"smartDuration","Reveal duration",12,-98,2,20,1,function(v) return math.floor(v).."s" end)
    slider(smart,"target","Target and focus opacity",12,-157,0,1,.05,pct)
    slider(smart,"party","Party frame opacity",12,-216,0,1,.05,pct)
    slider(smart,"auras","Buff and debuff opacity",12,-275,0,1,.05,pct)
    local info=label(smart,"Events reveal faded frames briefly. Combat, Default and HUD Reveal still take priority. A fully hidden native minimap stays hidden; use Reveal. Unavailable or third-party frames are left alone.","GameFontHighlightSmall",14,-345);info:SetWidth(408)
    button(smart,"Restore defaults",14,-455,194,27,function() for _,k in ipairs({"smartHUD","smartDuration","target","party","auras"}) do Q:Set(k,Q.defaults[k]) end end)
    button(smart,"Done",228,-455,194,27,function() smart:Hide() end)
    button(smart,"HUD layout >",14,-490,408,25,function() f:Hide();Q:OpenHUDLayout() end)
    smart:Hide();appearance:HookScript("OnHide",function() smart:Hide() end)
    button(appearance,"Smart HUD & frame controls >",26,-798,416,27,function() Q:ClosePhotoPickers(appearance);smart:Show() end)
    appearance:Hide()
    local mainShown, appearanceActive
    local pageButton=button(f,"Appearance",485,-250,126,27,function()
        if appearanceActive then
            appearanceActive=false;Q:ClosePhotoPickers(appearance);appearance:Hide();showItems(mainShown);mainShown=nil;f.pageButton:SetText("Appearance")
        else
            appearanceActive=true;if f.qhPersonalization then f.qhPersonalization:Hide() end;mainShown=hideItems(mainItems);heading:Show();close:Show();appearance:Show();f.pageButton:SetText("HUD & camera")
        end
    end)
    Q.bookmark(pageButton);f.pageButton=pageButton
    -- Header and close must remain accessible on both pages.
    for i=#mainItems,1,-1 do if mainItems[i]==heading or mainItems[i]==close then table.remove(mainItems,i) end end
    -- Simple landing page; original HUD and Appearance are the Advanced workspace.
    local advancedItems=windowItems(f)
    for i=#advancedItems,1,-1 do if advancedItems[i]==heading or advancedItems[i]==close then table.remove(advancedItems,i) end end
    local home=CreateFrame("Frame",nil,f);home:SetAllPoints(f);f.qhHome=home
    label(home,"START HERE / CHOOSE WHAT YOU WANT TO DO","GameFontNormalSmall",26,-62)
    local cardHome=button(home,"Create / edit Roleplay Card",26,-86,428,34,function() f:Hide();Q:OpenRoleplayCard() end)
    if Q.Tutorial then Q.Tutorial.tip(cardHome,"Create your optional public introduction. Review before publishing.",1) end
    button(home,"Inspect target",26,-126,208,27,function() f:Hide();Q:InspectRoleplayCard("target") end)
    button(home,"Roleplay session",246,-126,208,27,function() f:Hide();Q:OpenRoleplayMode() end)
    local photoHome=button(home,"Photo Studio",26,-160,208,29,function() f:Hide();Q:TogglePhoto() end)
    if Q.Tutorial then Q.Tutorial.tip(photoHome,"Compose real screenshots with reversible camera and appearance controls.",5) end
    button(home,"Reveal HUD",246,-160,208,29,function() f:Hide();Q:Reveal() end)
    button(home,"Quick bar settings",26,-201,428,28,function() Q:OpenQuickBarSettings() end)
    label(home,"VIEW MODE","GameFontNormalSmall",490,-74)
    f.qhHomeModes={}
    for i,name in ipairs(modes) do local mode=name;f.qhHomeModes[mode]=button(home,mode,485,-98-(i-1)*34,126,27,function() selectMode(mode) end);Q.bookmark(f.qhHomeModes[mode]) end
    local film=button(home,"Film: Natural",26,-264,315,27,function() Q:Set("gameplayEffects",true);Q:Set("gameplayTint",Q:NextGameplayTint()) end);f.qhHomeFilm=film
    button(home,"Effects off",350,-264,104,27,function() Q:Set("gameplayEffects",false) end)
    f.qhHomeLight=button(home,"Light: Neutral",26,-299,428,27,function()
        local d=Q:DB();local e=Q:LightChoice(d.gameplayDim,d.gameplayLift,true);Q:Set("gameplayEffects",true);Q:Set("gameplayDim",e.dim);Q:Set("gameplayLift",e.lift)
    end)
    if Q.Tutorial then Q.Tutorial.tip(film,"Cycle cosmetic film treatments. Effects off restores neutral presentation.",4);Q.Tutorial.tip(f.qhHomeLight,"Cycle lighting corrections for bright or dark scenes. These are overlays, not shaders.",4) end
    label(home,"Click film or light for the next look. Default restores the normal game view. If the minimap is hidden, type /qh.","GameFontHighlightSmall",26,-336):SetWidth(428)
    local switch=button(f,"Advanced >",26,-382,Q.Tutorial and 305 or 428,28,function() end);f.qhAdvancedButton=switch
    if Q.Tutorial then button(home,"Tutorials",340,-382,114,28,function() Q.Tutorial.open(false) end) end
    local saved=hideItems(advancedItems);local isAdvanced=false
    switch:SetScript("OnClick",function()
        if f.qhCompact then return end
        if isAdvanced then
            Q:ClosePhotoPickers(appearance);if f.qhPersonalization then f.qhPersonalization:Hide() end
            smart:Hide();saved=hideItems(advancedItems);home:Show();switch:SetText("Advanced >");switch:ClearAllPoints();switch:SetPoint("TOPLEFT",f,"TOPLEFT",26,-382);f.qhResizePage(428)
        else
            home:Hide();showItems(saved);switch:SetText("< Home");switch:ClearAllPoints();switch:SetPoint("TOPLEFT",f,"TOPLEFT",26,-43);switch:SetWidth(115);f.qhResizePage(850)
        end
        if f.bcPageTurn then f.bcPageTurn() end
        isAdvanced=not isAdvanced;f.qhAdvanced=isAdvanced
        if not isAdvanced then switch:SetWidth(Q.Tutorial and 305 or 428) end
        Q:RefreshPanel()
    end)
    Q:AttachWindowTools(f,"settings",620,850,"Quiet Horizon",nil,function() f:Hide() end)
    f.qhResizePage(428)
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
    if f.gameplayTint then f.gameplayTint:SetText("Film: "..db.gameplayTint) end
    if f.qhHomeFilm then f.qhHomeFilm:SetText("Film: "..db.gameplayTint.." >");f.qhHomeLight:SetText("Light: "..Q:LightChoice(db.gameplayDim,db.gameplayLift).label.." >") end
    f.preset:SetText("Base view: "..Q:Mode().."  /  "..(Q.ContextLabel and Q:ContextLabel() or ""))
    markActive(f.modeButtons)
    if f.qhHomeModes then markActive(f.qhHomeModes) end
    f.status:SetText(Q:Status())
    f.graphicsStatus:SetText(Q.GraphicsStatus and Q:GraphicsStatus() or "")
    syncing=false
end
function Q:OpenPanel()
    if Q.CloseRoleplayControls then Q:CloseRoleplayControls() end
    if Q.CloseActorStage then Q:CloseActorStage() end
    if Q.PhotoActive and Q:PhotoActive() then Q:ExitPhoto() end
    if not f then build() end
    if f:IsShown() then f:Hide() else Q:RefreshPanel(); f:Show();if Q.CardOnboarding then Q:CardOnboarding() end end
end

-- Quick access is a local, non-secure frame; never reanchors native HUD controls.
local barSettings, modeMenu, settingsSync
local iconPaths={Explore="INV_Misc_Spyglass_03",Roleplay="INV_Misc_Book_09",Adventure="Ability_Warrior_Charge",Default="INV_Misc_PocketWatch_01"}
local function tip(b,title,body)
    b:SetScript("OnEnter",function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM");GameTooltip:AddLine(title, .85,.9,.8);GameTooltip:AddLine(body,1,1,1,true);GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
end
local function placeQuickBar()
    if not quickbar then return end
    local db=Q:DB();quickbar:ClearAllPoints()
    local x,y=tonumber(db.barX),tonumber(db.barY)
    if x and y and x==x and y==y and math.abs(x)<10000 and math.abs(y)<10000 then quickbar:SetPoint("CENTER",UIParent,"CENTER",x,y)
    else quickbar:SetPoint("TOP",UIParent,"TOP",0,-26) end
end
local function closeModeMenu() if modeMenu then modeMenu:Hide() end end
local function toggleModeMenu()
    if not modeMenu then
        modeMenu=CreateFrame("Frame","QuietHorizonQuickModeMenu",UIParent,"BackdropTemplate")
        modeMenu:SetSize(168,154);modeMenu:SetFrameStrata("DIALOG");modeMenu:SetClampedToScreen(true);modeMenu:EnableMouse(true)
        modeMenu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});modeMenu:SetBackdropColor(.045,.065,.078,.98);modeMenu:SetBackdropBorderColor(.24,.42,.43,1)
        modeMenu.modeButtons={}
        for i,name in ipairs(modes) do local mode=name;modeMenu.modeButtons[mode]=button(modeMenu,mode,8,-6-(i-1)*28,152,26,function() closeModeMenu();selectMode(mode) end) end
        button(modeMenu,"Settings",8,-120,152,26,function() closeModeMenu();Q:OpenQuickBarSettings() end)
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonQuickModeMenu") end
        pcall(modeMenu.RegisterEvent,modeMenu,"GLOBAL_MOUSE_DOWN")
        modeMenu:SetScript("OnEvent",function(self) if self:IsShown() and not self:IsMouseOver() and not quickbar:IsMouseOver() then self:Hide() end end)
        modeMenu:Hide()
    end
    if modeMenu:IsShown() then closeModeMenu();return end
    modeMenu:ClearAllPoints();modeMenu:SetPoint("TOPLEFT",quickbar,"BOTTOMLEFT",0,-4);markActive(modeMenu.modeButtons);modeMenu:Show()
end
local function buildQuickBar()
    quickbar=CreateFrame("Frame","QuietHorizonModeBar",UIParent,"BackdropTemplate")
    quickbar:SetFrameStrata("MEDIUM");quickbar:SetClampedToScreen(true);quickbar:SetMovable(true);quickbar:EnableMouse(true)
    quickbar:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});quickbar:SetBackdropColor(.045,.065,.078,.92);quickbar:SetBackdropBorderColor(.24,.42,.43,1)
    local handle=CreateFrame("Button",nil,quickbar);quickbar.handle=handle
    local grip=handle:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");grip:SetPoint("CENTER");grip:SetText("::");grip:SetTextColor(.66,.88,.84)
    handle:EnableMouse(true);handle:RegisterForDrag("LeftButton");handle:RegisterForClicks("RightButtonUp")
    handle:SetScript("OnClick",function() Q:OpenQuickBarSettings() end)
    handle:SetScript("OnDragStart",function() if not Q:DB().quickbarLocked then closeModeMenu();quickbar.dragging=true;quickbar:StartMoving() end end)
    handle:SetScript("OnDragStop",function()
        if not quickbar.dragging then return end
        quickbar.dragging=false;quickbar:StopMovingOrSizing()
        local x,y=quickbar:GetCenter();local px,py=UIParent:GetCenter()
        if x and y and px and py then local db=Q:DB();db.barX,db.barY=x-px,y-py;placeQuickBar() end
    end)
    tip(handle,"Quick bar","Drag to move unless locked. Right-click for settings.")
    quickbar.modeButtons={}
    for _,name in ipairs(modes) do
        local mode=name;local b=button(quickbar,mode,0,0,78,24,function() end);quickbar.modeButtons[mode]=b
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnClick",function(_,which) if which=="RightButton" then Q:OpenQuickBarSettings() else selectMode(mode) end end)
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("CENTER");b.icon:SetTexture("Interface\\Icons\\"..iconPaths[mode]);b.icon:SetTexCoord(.08,.92,.08,.92)
        local txt=b.GetFontString and b:GetFontString();if txt and txt.SetFont and txt.GetFont then local font=txt:GetFont();if font then txt:SetFont(font,12,"OUTLINE") end end
        tip(b,mode,"Left-click to select. Right-click for quick bar settings.")
    end
    quickbar.single=button(quickbar,"Explore >",0,0,112,26,function() end)
    quickbar.single:RegisterForClicks("LeftButtonUp","RightButtonUp")
    quickbar.single:SetScript("OnClick",function(_,which) if which=="RightButton" then Q:OpenQuickBarSettings() else toggleModeMenu() end end)
    tip(quickbar.single,"View mode","Click to choose a view. Right-click for settings.")
    local timer=0
    quickbar:SetScript("OnUpdate",function(self,dt)
        timer=timer+dt;if timer<.1 then return end;timer=0
        local target=(self:IsMouseOver() or self.dragging or (modeMenu and modeMenu:IsShown())) and 1 or Q:DB().quickbarOpacity
        if math.abs(self:GetAlpha()-target)>.01 then self:SetAlpha(target) end
    end)
    quickbar:SetScript("OnHide",function(self) closeModeMenu();if self.dragging then self:StopMovingOrSizing();self.dragging=false end end)
    placeQuickBar()
end
local function layoutQuickBar()
    local db=Q:DB();local layout=db.quickbarMode;local vertical=db.quickbarVertical;local size=db.quickbarSize
    local signature=layout..tostring(vertical)..size..tostring(db.quickbarLocked)
    if quickbar.signature==signature then return end
    quickbar.signature=signature;closeModeMenu()
    local function pos(w,x,y,width,height) w:ClearAllPoints();w:SetPoint("TOPLEFT",quickbar,"TOPLEFT",x,-y);w:SetSize(width,height) end
    local width=math.floor((layout=="Full" and 84 or layout=="Single" and 116 or 30)*size+.5)
    local height=math.floor(30*size+.5);local grip=db.quickbarLocked and 0 or 16
    if layout=="Single" then vertical=false end
    local count=layout=="Single" and 1 or 4
    quickbar:SetSize(vertical and width+6 or 6+grip+count*(width+3)-3,vertical and 6+grip+count*(height+3)-3 or height+6)
    pos(quickbar.handle,3,3,vertical and width or math.max(grip-2,1),vertical and math.max(grip-2,1) or height)
    if db.quickbarLocked then quickbar.handle:Hide() else quickbar.handle:Show() end
    for i,name in ipairs(modes) do
        local b=quickbar.modeButtons[name];pos(b,vertical and 3 or 3+grip+(i-1)*(width+3),vertical and 3+grip+(i-1)*(height+3) or 3,width,height)
        b:SetText(layout=="Compact" and "" or name);b.icon:SetSize(math.min(width,height)-8,math.min(width,height)-8)
        if layout=="Compact" then b.icon:Show() else b.icon:Hide() end
        if layout=="Single" then b:Hide() else b:Show() end
    end
    pos(quickbar.single,3+grip,3,width,height);if layout=="Single" then quickbar.single:Show() else quickbar.single:Hide() end
    placeQuickBar()
end
function Q:RefreshQuickBar()
    local db=Q:DB();if not db then return end
    if not db.quickbar or (Q.PhotoActive and Q:PhotoActive()) or (db.quickbarCombat and Q:CombatUnsafe()) then if quickbar then quickbar:Hide() end;return end
    if not quickbar then buildQuickBar() end
    layoutQuickBar();quickbar:Show();quickbar:SetAlpha(db.quickbarOpacity);markActive(quickbar.modeButtons)
    quickbar.single:SetText((Q:Mode() or "Default").." >");if modeMenu and modeMenu:IsShown() then markActive(modeMenu.modeButtons) end
end
function Q:ResetQuickBarPosition()
    local db=Q:DB();if not db then return end;db.barX,db.barY=nil,nil;placeQuickBar()
end
function Q:RefreshQuickBarSettings()
    if not barSettings then return end
    local db=Q:DB();syncing=true
    for key,widget in pairs(barSettings.controls) do
        if widget.slider then widget.slider:SetValue(db[key]);widget.value:SetText(widget.format(db[key])) else widget:SetChecked(db[key]) end
    end
    for name,b in pairs(barSettings.layouts) do if name==(db.quickbar and db.quickbarMode or "Hidden") then b:LockHighlight() else b:UnlockHighlight() end end
    syncing=false
end
function Q:OpenQuickBarSettings()
    if not Q:DB() then return end;closeModeMenu()
    if not barSettings then
        local w=CreateFrame("Frame","QuietHorizonQuickBarSettings",UIParent,"BackdropTemplate");barSettings=w;w.controls={};w.layouts={}
        w:SetSize(462,386);w:SetPoint("CENTER");w:SetFrameStrata("DIALOG");w:SetClampedToScreen(true);w:EnableMouse(true);w:SetMovable(true);w:RegisterForDrag("LeftButton");w:SetScript("OnDragStart",w.StartMoving);w:SetScript("OnDragStop",w.StopMovingOrSizing)
        w:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});w:SetBackdropColor(.045,.065,.078,.98);w:SetBackdropBorderColor(.48,.72,.69,1)
        label(w,"QUICK BAR SETTINGS","GameFontNormalLarge",22,-18)
        for i,name in ipairs({"Full","Compact","Single","Hidden"}) do local layout=name;w.layouts[layout]=button(w,layout,22+(i-1)*106,-51,100,28,function() if layout=="Hidden" then Q:Set("quickbar",false) else Q:Set("quickbarMode",layout);Q:Set("quickbar",true) end end) end
        slider(w,"quickbarSize","Button size",22,-95,.75,1.5,.05,pct)
        slider(w,"quickbarOpacity","Idle opacity (hover reveals)",22,-151,.35,1,.05,pct)
        checkbox(w,"Lock position","quickbarLocked",19,-202)
        checkbox(w,"Vertical (Full / Compact)","quickbarVertical",205,-202)
        checkbox(w,"Hide during combat","quickbarCombat",19,-235)
        label(w,"Drag :: to move. Right-click buttons for settings. Assign shortcuts in WoW Key Bindings > Quiet Horizon.","GameFontHighlightSmall",22,-275):SetWidth(416)
        button(w,"Reset position",22,-329,134,28,function() Q:ResetQuickBarPosition() end)
        button(w,"Reset style",164,-329,134,28,function() for _,key in ipairs({"quickbarMode","quickbarSize","quickbarOpacity","quickbarLocked","quickbarVertical","quickbarCombat"}) do Q:Set(key,Q.defaults[key]) end;Q:Set("quickbar",true) end)
        button(w,"Done",306,-329,134,28,function() w:Hide() end)
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonQuickBarSettings") end
        w:Hide()
    end
    if barSettings:IsShown() then barSettings:Hide() else Q:RefreshQuickBarSettings();barSettings:Show() end
end

-- Specialist workspace, not a permanent Home control.
local layoutPanel,layoutSelection,layoutRefresh=nil,1,nil
function Q:OpenHUDLayout()
    if not Q:DB() or Q:SafetyActive() or (Q.PhotoActive and Q:PhotoActive()) then Q:Print("HUD layout is available outside combat and Photo Studio.");return end
    if f then f:Hide() end
    if not layoutPanel then
        local keys={"player","target","tracker","map"}
        local names={player="Player (position)",target="Target",tracker="Quest tracker",map="Minimap cluster"}
        local w=CreateFrame("Frame","QuietHorizonHUDLayout",UIParent,"BackdropTemplate");layoutPanel=w
        w:SetSize(390,306);w:SetPoint("CENTER");w:SetFrameStrata("DIALOG");w:SetClampedToScreen(true);w:EnableMouse(true);w:SetMovable(true);w:RegisterForDrag("LeftButton");w:SetScript("OnDragStart",w.StartMoving);w:SetScript("OnDragStop",w.StopMovingOrSizing)
        Q.stackWindow(w)
        w:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1});w:SetBackdropColor(.045,.065,.078,1);w:SetBackdropBorderColor(.48,.72,.69,1)
        label(w,"HUD LAYOUT / OPTIONAL","GameFontNormalLarge",14,-14)
        local selector,readout,status
        local function key() return keys[layoutSelection] end
        layoutRefresh=function()
            local v,info=Q:HUDLayout(key());if not v then return end
            selector:SetText(names[key()].." >");readout:SetText(("Scale %d%%  |  X %+d  Y %+d"):format(math.floor(v.scale*100+.5),math.floor(v.x),math.floor(v.y)));status:SetText(info)
        end
        local function adjust(ds,dx,dy)
            local v=Q:HUDLayout(key());if not v then return end
            if not Q:SetHUDLayout(key(),v.scale+ds,v.x+dx,v.y+dy) then Q:Print("Layout not changed: unsupported, protected, or another addon owns this frame.") end;layoutRefresh()
        end
        selector=button(w,"Player (position) >",14,-45,362,25,function() layoutSelection=layoutSelection%#keys+1;layoutRefresh() end)
        readout=label(w,"","GameFontHighlight",14,-80);status=label(w,"","GameFontHighlightSmall",14,-100);status:SetWidth(362)
        button(w,"Left",14,-129,84,25,function() adjust(0,-10,0) end);button(w,"Right",106,-129,84,25,function() adjust(0,10,0) end)
        button(w,"Up",198,-129,84,25,function() adjust(0,0,10) end);button(w,"Down",290,-129,86,25,function() adjust(0,0,-10) end)
        button(w,"Smaller",14,-162,174,25,function() adjust(-.05,0,0) end);button(w,"Larger",202,-162,174,25,function() adjust(.05,0,0) end)
        label(w,"Only unprotected native frames with one UIParent anchor can move. Player size uses Appearance. Default/Reveal restore when safe; other UI addons take priority.","GameFontHighlightSmall",14,-199):SetWidth(362)
        button(w,"Reset selected",14,-265,174,25,function() Q:ResetHUDLayout(key());layoutRefresh() end);button(w,"Done",202,-265,174,25,function() w:Hide() end)
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonHUDLayout") end
    end
    layoutPanel:Show();layoutRefresh()
end
