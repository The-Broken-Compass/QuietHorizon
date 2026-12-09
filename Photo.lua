-- Quiet Horizon Photo Studio: world camera controls and cosmetic composition.
-- No actor injection, skeletal edits, game-state manipulation, or third-party libraries.
local _,Q=...
local G=_G
local panel,overlay,driver
local state,active,pendingCamera=nil,false,nil
local hiding, syncing=false,false
local buildFailed=false
local capturePhase,deadline=nil,nil
local rotationStop
local pendingAlpha
local tintNames={"Natural","Amber","Moonlight","Dusk","Sepia","Noir","Dawn","Forest"}
local guides={"Thirds","Center","Golden","Safe","Comic 2","Comic 3"}
local ratios={"Free","Portrait","Square","Wide","Ultra"}
local aspects={Portrait=.8,Square=1,Wide=16/9,Ultra=21/9}
local tints={Natural={0,0,0},Amber={.90,.55,.20},Moonlight={.20,.43,.76},Dusk={.25,.12,.34},Sepia={.52,.32,.13},Noir={.08,.09,.12},Dawn={.96,.36,.31},Forest={.1,.38,.21}}
local compositions={
    Portrait={zoom=4.5,shoulder=1.25,vignette=.34,bars=0,tint="Natural",strength=.08},
    Landscape={zoom=17,shoulder=0,vignette=.12,bars=.08,tint="Natural",strength=.06},
    Detail={zoom=2.3,shoulder=.55,vignette=.20,bars=0,tint="Natural",strength=.08},
}
local function safe(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and not (type(issecretvalue)=="function" and issecretvalue(v)) then return v end
end
local function attempt(fn,...)
    if type(fn)~="function" then return false end
    local ok,result=pcall(fn,...)
    return ok and Q.safe(result) and result~=false
end
local function clock() return safe(GetTime) or 0 end
local function bounded(v,default,low,high)
    v=tonumber(v)
    if not v or v~=v then return default end
    return math.max(low,math.min(high,v))
end
local function combat() return Q:CombatUnsafe() end
local function unsafe()
    return Q:SafetyActive()
        or safe(HasOverrideActionBar)==true or safe(HasVehicleActionBar)==true
end
local function getCVar(k)
    local v=safe(C_CVar and C_CVar.GetCVar or GetCVar,k)
    if tonumber(v) then return tostring(v) end
end
local function setCVar(k,v)
    if v==nil then return false end
    local fn=C_CVar and C_CVar.SetCVar or SetCVar
    if not attempt(fn,k,tostring(v)) then return false end
    local read=tonumber(getCVar(k))
    return read and math.abs(read-tonumber(v))<.035
end
local function cameraAllowed()
    return not Q.PhotoCameraAllowed or Q:PhotoCameraAllowed()
end
local function zoom()
    local n=safe(GetCameraZoom)
    return type(n)=="number" and n or nil
end
local function changeZoom(amount)
    if unsafe() or not cameraAllowed() then return false end
    return attempt(amount<0 and CameraZoomIn or CameraZoomOut, math.abs(amount))
end
local function setZoom(target)
    local current=zoom()
    if not current then return false end
    local delta=bounded(target,current,0,40)-current
    if math.abs(delta)<.15 then return true end
    return changeZoom(delta)
end
local function stopOrbit()
    if rotationStop then attempt(rotationStop); rotationStop=nil end
end
local function report(text)
    if panel and panel.status then panel.status:SetText(text) end
end
local function cycle(list,val)
    for i,v in ipairs(list) do if v==val then return list[i%#list+1] end end
    return list[1]
end
local function plain(v)
    if type(v)~="string" or #v>120 then return "" end
    return v:gsub("[%c|]",""):match("^%s*(.-)%s*$")
end
local function prefs()
    local db=Q:DB()
    if type(db.photo)~="table" then db.photo={} end
    local p=db.photo
    p.vignette=bounded(p.vignette,.18,0,1)
    p.bars=bounded(p.bars,0,0,.2)
    p.strength=bounded(p.strength,.08,0,.25)
    p.tint=tints[p.tint] and p.tint or "Natural"
    p.grid=p.grid~=false
    if p.delay~=0 and p.delay~=3 and p.delay~=5 then p.delay=0 end
    if type(p.slots)~="table" then p.slots={} end
    if type(p.bookmarks)~="table" then p.bookmarks={} end
    p.ratio=aspects[p.ratio] and p.ratio or "Free"
    local valid=false;for _,g in ipairs(guides) do if p.guide==g then valid=true end end
    if not valid then p.guide="Thirds" end
    p.caption=plain(p.caption)
    p.captionVisible=p.captionVisible==true
    return p
end
local function label(parent,text,font,x,y)
    local t=parent:CreateFontString(nil,"OVERLAY",font or "GameFontNormal")
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    t:SetText(text)
    return t
end
local function btn(parent,text,x,y,w,h,callback)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,h); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
    b:SetText(text)
    b:SetScript("OnClick",callback)
    return b
end
local function solid(parent,layer,r,g,b,a)
    local t=parent:CreateTexture(nil,layer)
    t:SetColorTexture(r,g,b,a)
    return t
end
local function showRegion(region,show)
    if show then region:Show() else region:Hide() end
end
local function updateOverlay()
    if not active or not overlay then return end
    local p=prefs()
    local color=tints[p.tint]
    overlay.tint:SetColorTexture(color[1],color[2],color[3],p.tint=="Natural" and 0 or p.strength)
    overlay.vignette:SetAlpha(p.vignette)
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    local cw,ch=width,height*(1-2*p.bars)
    local ratio=aspects[p.ratio]
    if ratio then if cw/ch>ratio then cw=ch*ratio else ch=cw/ratio end end
    local x,y=(width-cw)/2,(height-ch)/2
    overlay.top:SetHeight(math.max(.01,y));overlay.bottom:SetHeight(math.max(.01,y))
    overlay.left:SetWidth(math.max(.01,x));overlay.right:SetWidth(math.max(.01,x))
    showRegion(overlay.top,y>.1);showRegion(overlay.bottom,y>.1)
    showRegion(overlay.left,x>.1);showRegion(overlay.right,x>.1)
    local gridVisible=p.grid and capturePhase~="settle" and capturePhase~="result"
    local xs,ys={1/3,2/3},{1/3,2/3}
    if p.guide=="Center" then xs,ys={.5},{.5}
    elseif p.guide=="Golden" then xs,ys={.382,.618},{.382,.618}
    elseif p.guide=="Safe" then xs,ys={.1,.9},{.1,.9}
    elseif p.guide=="Comic 2" then xs,ys={.5},{}
    elseif p.guide=="Comic 3" then xs,ys={1/3,2/3},{} end
    local i=0
    for _,t in ipairs(overlay.grid) do t:Hide() end
    if gridVisible then
        local contrast=Q:DB().highContrast;local thickness=contrast and 2 or 1
        local function line(a,b,w,h)
            i=i+1;local t=overlay.grid[i];t:ClearAllPoints();t:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT",a,b)
            t:SetSize(w,h);t:SetColorTexture(1,1,contrast and .25 or 1,contrast and .95 or .28);t:Show()
        end
        for _,v in ipairs(xs) do line(x+cw*v,y,thickness,ch) end
        for _,v in ipairs(ys) do line(x,y+ch*v,cw,thickness) end
    end
    overlay.caption:Hide()
    if p.captionVisible and p.caption~="" then
        local w=math.min(cw-16,520)
        if w>40 then
            overlay.caption:SetSize(w,52);overlay.caption:ClearAllPoints()
            overlay.caption:SetPoint("BOTTOM",overlay,"BOTTOMLEFT",width/2,y+14)
            overlay.caption.text:SetWidth(w-20);overlay.caption.text:SetText(p.caption);overlay.caption:Show()
        end
    end
end
local function buildOverlay()
    overlay=CreateFrame("Frame","QuietHorizonViewfinder",UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata("BACKGROUND")
    overlay:EnableMouse(false)
    overlay:SetIgnoreParentAlpha(true)
    overlay.tint=solid(overlay,"BACKGROUND",0,0,0,0)
    overlay.tint:SetAllPoints(overlay)
    overlay.vignette=overlay:CreateTexture(nil,"ARTWORK")
    overlay.vignette:SetTexture("Interface\\AddOns\\QuietHorizon\\Media\\Vignette")
    overlay.vignette:SetAllPoints(overlay)
    overlay.top=solid(overlay,"OVERLAY",0,0,0,1)
    overlay.top:SetPoint("TOPLEFT",overlay,"TOPLEFT");overlay.top:SetPoint("TOPRIGHT",overlay,"TOPRIGHT")
    overlay.bottom=solid(overlay,"OVERLAY",0,0,0,1)
    overlay.bottom:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT");overlay.bottom:SetPoint("BOTTOMRIGHT",overlay,"BOTTOMRIGHT")
    overlay.left=solid(overlay,"OVERLAY",0,0,0,1);overlay.left:SetPoint("TOPLEFT",overlay,"TOPLEFT");overlay.left:SetPoint("BOTTOMLEFT",overlay,"BOTTOMLEFT")
    overlay.right=solid(overlay,"OVERLAY",0,0,0,1);overlay.right:SetPoint("TOPRIGHT",overlay,"TOPRIGHT");overlay.right:SetPoint("BOTTOMRIGHT",overlay,"BOTTOMRIGHT")
    overlay.grid={}
    for i=1,4 do overlay.grid[i]=solid(overlay,"OVERLAY",1,1,1,.28) end
    overlay.caption=CreateFrame("Frame",nil,overlay,"BackdropTemplate")
    overlay.caption:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    overlay.caption:SetBackdropColor(.025,.035,.045,.88);overlay.caption:SetBackdropBorderColor(.58,.7,.67,.8)
    overlay.caption:EnableMouse(false)
    overlay.caption.text=overlay.caption:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    overlay.caption.text:SetPoint("CENTER",overlay.caption,"CENTER");overlay.caption.text:SetJustifyH("CENTER")
    overlay.caption:Hide()
    overlay:Hide()
end
local function slider(parent,key,title,y,low,high,step,formatter,callback)
    label(parent,title,"GameFontHighlight",20,y)
    local val=parent:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    val:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-24,y)
    local s=CreateFrame("Slider",nil,parent)
    s:SetPoint("TOPLEFT",parent,"TOPLEFT",20,y-20)
    s:SetSize(360,15);s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(low,high);s:SetValueStep(step);s:SetObeyStepOnDrag(true)
    local track=solid(s,"BACKGROUND",.25,.34,.35,1)
    track:SetPoint("LEFT",s,"LEFT");track:SetPoint("RIGHT",s,"RIGHT");track:SetHeight(4)
    local thumb=solid(s,"ARTWORK",.58,.82,.77,1)
    thumb:SetSize(11,16);s:SetThumbTexture(thumb)
    s:EnableMouse(true)
    s:SetScript("OnValueChanged",function(_,v)
        val:SetText(formatter(v))
        if active and not syncing then callback(v) end
    end)
    parent.sliders[key]={widget=s,label=val,format=formatter}
end
local function pct(x) return ("%d%%"):format(math.floor(x*100+.5)) end
local function shoulderText(x)
    if math.abs(x)<.05 then return "Centered" end
    return ("%.2f %s"):format(math.abs(x),x<0 and "L" or "R")
end
local function updateControls()
    if not panel or not active then return end
    local p=prefs()
    syncing=true
    local values={shoulder=state.shoulder,vignette=p.vignette,bars=p.bars,strength=p.strength}
    for k,s in pairs(panel.sliders) do
        s.widget:SetValue(values[k]);s.label:SetText(s.format(values[k]))
    end
    for name,b in pairs(panel.tints) do
        if p.tint==name then b:LockHighlight() else b:UnlockHighlight() end
    end
    panel.grid:SetText(p.grid and "Grid: On" or "Grid: Off")
    panel.delay:SetText("Timer: "..p.delay.."s")
    panel.ratio:SetText("Frame: "..p.ratio);panel.guide:SetText("Guide: "..p.guide);panel.film:SetText("Film: "..p.tint)
    panel.captionToggle:SetText(p.captionVisible and "Hide caption" or "Show caption")
    local idx=panel.bookmarkIndex
    local b=p.bookmarks[idx];panel.bookmark:SetText("Bookmark "..idx)
    if panel.lastBookmark~=idx then panel.bookmarkName:SetText(type(b)=="table" and plain(b.name) or "");panel.lastBookmark=idx end
    if panel.lastCaption~=p.caption then panel.caption:SetText(p.caption);panel.lastCaption=p.caption end
    for i,b in ipairs(panel.loadSlots) do
        if type(p.slots[i])=="table" then b:Enable() else b:Disable() end
    end
    syncing=false
    updateOverlay()
end
local function setShoulder(v)
    if not active then return end
    if not state.cameraAllowed or not cameraAllowed() or not state.originalShoulder then report("Shoulder control unavailable. Use mouse camera controls.");return end
    local desired=bounded(v,0,-3,3)
    if setCVar("test_cameraOverShoulder",desired) then state.shoulder=desired
    else report("Client refused shoulder adjustment.") end
end
local function applyComposition(c)
    if not active or type(c)~="table" then return end
    local p=prefs()
    p.vignette=bounded(c.vignette,p.vignette,0,1)
    p.bars=bounded(c.bars,p.bars,0,.2)
    p.strength=bounded(c.strength,p.strength,0,.25)
    p.tint=tints[c.tint] and c.tint or p.tint
    if c.grid~=nil then p.grid=c.grid==true end
    if c.ratio then p.ratio=c.ratio end
    if c.guide then p.guide=c.guide end
    if c.caption~=nil then p.caption=plain(c.caption);p.captionVisible=c.captionVisible==true end
    if state.cameraAllowed then
        if c.zoom~=nil then setZoom(c.zoom) end
        if c.shoulder~=nil then setShoulder(c.shoulder) end
    end
    updateControls()
end
local function snapshot()
    local p=prefs()
    return {zoom=zoom(),shoulder=state.shoulder,vignette=p.vignette,bars=p.bars,tint=p.tint,strength=p.strength,grid=p.grid,
        ratio=p.ratio,guide=p.guide,caption=p.caption,captionVisible=p.captionVisible}
end
local function saveSlot(i)
    if not active then return end
    local p=prefs()
    p.slots[i]=snapshot()
    report("Composition saved in slot "..i..".")
    updateControls()
end
local function startOrbit(start,stop)
    stopOrbit()
    if not active or unsafe() or not cameraAllowed() then return end
    if not start or not stop then report("Camera direction unavailable. Drag the world camera instead.");return end
    if attempt(start,.45) then rotationStop=stop end
end
local function orbitButton(text,x,y,direction)
    local start=G["MoveView"..direction.."Start"]
    local stop=G["MoveView"..direction.."Stop"]
    local b=btn(panel,text,x,y,84,24,function() end)
    b:SetScript("OnMouseDown",function(_,key) if key=="LeftButton" then startOrbit(start,stop) end end)
    b:SetScript("OnMouseUp",stopOrbit);b:SetScript("OnLeave",stopOrbit);b:SetScript("OnHide",stopOrbit)
    if not (type(start)=="function" and type(stop)=="function") then b:Disable() end
end
local function screenshotDone(message)
    if not active then return end
    capturePhase,deadline=nil,nil
    panel:Show()
    updateOverlay()
    report(message)
end
local function beginCapture()
    if not active or capturePhase then return end
    if type(Screenshot)~="function" then report("Screenshot API unavailable. Use your normal screenshot key.");return end
    stopOrbit()
    capturePhase="countdown";deadline=clock()+prefs().delay
    report("Preparing clean capture...")
end
local function buildPanel()
    panel=CreateFrame("Frame","QuietHorizonPhotoStudio",UIParent,"BackdropTemplate")
    panel:SetSize(404,805);panel:SetPoint("LEFT",UIParent,"LEFT",26,0)
    local h=UIParent:GetHeight()
    if h<850 then panel:SetScale(math.max(.55,h/850)) end
    panel:SetFrameStrata("DIALOG");panel:SetClampedToScreen(true)
    panel:SetIgnoreParentAlpha(true);panel:EnableMouse(true)
    panel:SetMovable(true);panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart",panel.StartMoving);panel:SetScript("OnDragStop",panel.StopMovingOrSizing)
    panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    panel:SetBackdropColor(.045,.065,.078,.95);panel:SetBackdropBorderColor(.30,.53,.52,1)
    panel.sliders={};panel.tints={};panel.loadSlots={}
    local title=label(panel,"QUIET HORIZON  /  PHOTO STUDIO","GameFontNormalLarge",20,-16)
    title:SetTextColor(.65,.88,.83)
    panel.cameraLabel=label(panel,"","GameFontHighlightSmall",20,-42)
    btn(panel,"Actor Stage",270,-39,110,21,function() Q:ExitPhoto(); if Q.ToggleActorStage then Q:ToggleActorStage() end end)
    label(panel,"CAMERA & COMPOSITION","GameFontNormalSmall",20,-63)
    for i,name in ipairs({"Portrait","Landscape","Detail"}) do
        local c=compositions[name]
        btn(panel,name,20+(i-1)*122,-80,116,24,function() applyComposition(c) end)
    end
    orbitButton("Orbit L",20,-111,"Left");orbitButton("Orbit R",112,-111,"Right")
    orbitButton("Pitch Up",204,-111,"Up");orbitButton("Pitch Down",296,-111,"Down")
    btn(panel,"Closer",20,-140,84,24,function() changeZoom(-.8) end)
    btn(panel,"Farther",112,-140,84,24,function() changeZoom(.8) end)
    btn(panel,"Center",204,-140,84,24,function() setShoulder(0);updateControls() end)
    btn(panel,"Reset lens",296,-140,84,24,function()
        if state.originalZoom then setZoom(state.originalZoom) end
        if state.originalShoulder then setShoulder(tonumber(state.originalShoulder)) end
        updateControls()
    end)
    slider(panel,"shoulder","Shoulder offset",-175,-3,3,.05,shoulderText,function(v) setShoulder(v) end)
    label(panel,"NATIVE EMOTES  /  VISIBLE TO OTHER PLAYERS","GameFontNormalSmall",20,-221)
    for i,emote in ipairs({"SIT","KNEEL","DANCE","WAVE","SALUTE","LAUGH"}) do
        local e=emote
        btn(panel,e:sub(1,1)..e:sub(2):lower(),20+(i-1)*61,-239,58,24,function()
            if not unsafe() and not attempt(DoEmote,e) then report("Emote unavailable.") end
        end)
    end
    label(panel,"SCENE TREATMENT  /  COSMETIC OVERLAYS","GameFontNormalSmall",20,-276)
    for i,name in ipairs({"Natural","Amber","Moonlight","Dusk"}) do
        local n=name
        panel.tints[n]=btn(panel,n,20+(i-1)*91,-294,88,24,function() prefs().tint=n;updateControls() end)
    end
    slider(panel,"strength","Tint strength",-326,0,.25,.01,pct,function(v) prefs().strength=v;updateOverlay() end)
    slider(panel,"vignette","Vignette",-370,0,1,.05,pct,function(v) prefs().vignette=v;updateOverlay() end)
    slider(panel,"bars","Letterbox",-414,0,.2,.01,pct,function(v) prefs().bars=v;updateOverlay() end)
    panel.grid=btn(panel,"Grid: On",20,-456,116,24,function() local p=prefs();p.grid=not p.grid;updateControls() end)
    panel.delay=btn(panel,"Timer: 0s",142,-456,116,24,function() local p=prefs();p.delay=p.delay==0 and 3 or p.delay==3 and 5 or 0;updateControls() end)
    btn(panel,"Cancel shot",264,-456,116,24,function() if capturePhase then screenshotDone("Capture cancelled.") end end)
    label(panel,"COMPOSITION MEMORY  /  CAMERA ORBIT NOT SAVED","GameFontNormalSmall",20,-493)
    for i=1,3 do
        local slot=i
        btn(panel,"Save "..i,20+(i-1)*122,-511,56,22,function() saveSlot(slot) end)
        panel.loadSlots[i]=btn(panel,"Load "..i,78+(i-1)*122,-511,58,22,function() applyComposition(prefs().slots[slot]);report("Composition "..slot.." loaded.") end)
    end
    label(panel,"ADVANCED FRAMING / NAMED BOOKMARKS", "GameFontNormalSmall",20,-546)
    panel.ratio=btn(panel,"Frame: Free",20,-566,116,24,function() local p=prefs();p.ratio=cycle(ratios,p.ratio);updateControls() end)
    panel.guide=btn(panel,"Guide: Thirds",142,-566,116,24,function() local p=prefs();p.guide=cycle(guides,p.guide);p.grid=true;updateControls() end)
    panel.film=btn(panel,"Film: Natural",264,-566,116,24,function() local p=prefs();p.tint=cycle(tintNames,p.tint);updateControls() end)
    local function edit(text,x,y,w,n)
        local e=Q.box(panel,x,y,w,24,n,false)
        e:SetText(text)
        e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end);e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        return e
    end
    panel.caption=edit("",20,-596,244,100)
    panel.captionToggle=btn(panel,"Show caption",270,-596,110,24,function()
        local p=prefs();local v=plain(panel.caption:GetText())
        if v~=p.caption then p.caption=v;p.captionVisible=v~="" else p.captionVisible=not p.captionVisible end
        updateControls()
    end)
    panel.bookmarkIndex=1
    panel.bookmark=btn(panel,"Bookmark 1",20,-628,116,24,function()
        panel.bookmarkIndex=panel.bookmarkIndex%8+1;updateControls()
    end)
    panel.bookmarkName=edit("",142,-628,238,44)
    btn(panel,"Save bookmark",20,-659,116,24,function()
        local p=prefs();local name=plain(panel.bookmarkName:GetText())
        if name=="" then report("Name the bookmark first.");return end
        p.bookmarks[panel.bookmarkIndex]={name=name,data=snapshot()};report("Saved "..name..".");updateControls()
    end)
    btn(panel,"Load bookmark",142,-659,116,24,function()
        local b=prefs().bookmarks[panel.bookmarkIndex]
        if type(b)~="table" or type(b.data)~="table" then report("No saved bookmark.");return end
        applyComposition(b.data);report("Loaded "..plain(b.name)..".")
    end)
    btn(panel,"Reset framing",264,-659,116,24,function()
        local p=prefs();p.ratio="Free";p.guide="Thirds";p.captionVisible=false;updateControls()
    end)
    panel.status=label(panel,"","GameFontHighlightSmall",20,-704)
    panel.status:SetWidth(362);panel.status:SetJustifyH("LEFT")
    label(panel,"Camera orbit: hold buttons or drag the world with your mouse.","GameFontDisableSmall",20,-736)
    btn(panel,"Capture screenshot",20,-766,224,27,beginCapture)
    btn(panel,"Exit Photo",250,-766,130,27,function() Q:ExitPhoto() end)
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-3,-3)
    close:SetScript("OnClick",function() Q:ExitPhoto() end)
    panel:SetScript("OnHide",function() if active and not hiding then Q:ExitPhoto() end end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonPhotoStudio") end
    panel:Hide()
end
function Q:CapturePhoto() beginCapture() end
function Q:PhotoActive() return active end
local function restoreAlpha()
    if pendingAlpha==nil then return true end
    local current=safe(UIParent.GetAlpha,UIParent)
    if type(current)~="number" then return false end
    if current>.025 then pendingAlpha=nil; return true end
    if attempt(UIParent.SetAlpha,UIParent,pendingAlpha) then
        local observed=safe(UIParent.GetAlpha,UIParent)
        if type(observed)=="number" and math.abs(observed-pendingAlpha)<.025 then pendingAlpha=nil; return true end
    end
    return false
end
function Q:RestorePhotoCamera()
    restoreAlpha()
    if not pendingCamera or unsafe() then return end
    local b=pendingCamera;pendingCamera=nil
    if b.allowed and cameraAllowed() then
        if b.shoulder then setCVar("test_cameraOverShoulder",b.shoulder) end
        if b.zoom then setZoom(b.zoom) end
    end
end
function Q:ExitPhoto(reason,skipRefresh)
    if not active then return end
    stopOrbit()
    active=false;capturePhase,deadline=nil,nil
    hiding=true
    if panel then panel:Hide() end
    if overlay then overlay:Hide() end
    hiding=false
    if state then
        pendingAlpha=state.alpha; restoreAlpha()
        pendingCamera={allowed=state.cameraAllowed,shoulder=state.originalShoulder,zoom=state.originalZoom}
        state=nil
        self:RestorePhotoCamera()
    end
    if not skipRefresh then self:Changed() end
    if reason then self:Print("Photo Studio closed: "..reason) end
end
function Q:TogglePhoto()
    if active then self:ExitPhoto();return end
    if not self:DB() then return end
    if not restoreAlpha() then self:Print("HUD restore pending; try Default outside combat.");return end
    if self.CloseActorStage then self:CloseActorStage() end
    if unsafe() then self:Print("Photo Studio is available outside combat and vehicles.");return end
    if not UIParent or not UIParent:IsShown() then self:Print("Show your normal UI before opening Photo Studio.");return end
    local alpha=safe(UIParent.GetAlpha,UIParent)
    if type(alpha)~="number" or alpha<=.02 then self:Print("Restore your visible UI before opening Photo Studio.");return end
    if buildFailed then self:Print("Photo Studio unavailable. Reload the UI to retry.");return end
    if not panel then
        local ok,errorText=pcall(function() buildOverlay(); buildPanel() end)
        if not ok then
            buildFailed=true
            if panel then attempt(panel.Hide,panel) end
            if overlay then attempt(overlay.Hide,overlay) end
            self:Print("Photo Studio could not initialize: "..tostring(errorText));return
        end
    end
    local original=getCVar("test_cameraOverShoulder")
    state={alpha=alpha,cameraAllowed=cameraAllowed(),originalShoulder=original,originalZoom=zoom(),shoulder=bounded(original,0,-3,3)}
    active=true;capturePhase,deadline=nil,nil
    if self.panel and self.panel:IsShown() then self.panel:Hide() end
    if self.RestoreHUDForPhoto then self:RestoreHUDForPhoto() end
    if self.RefreshQuickBar then self:RefreshQuickBar() end
    if self.RefreshMinimap then self:RefreshMinimap() end
    panel:Show();overlay:Show()
    if not attempt(UIParent.SetAlpha,UIParent,0) or (safe(UIParent.GetAlpha,UIParent) or 1)>.02 or
       (type(panel.GetEffectiveAlpha)=="function" and (safe(panel.GetEffectiveAlpha,panel) or 0)<.1) then
        self:ExitPhoto("Client could not safely hide the HUD.");return
    end
    updateControls()
    report(state.cameraAllowed and "Ready. Capture hides the studio and guides automatically." or "External camera addon detected; use mouse framing.")
end
driver=CreateFrame("Frame")
for _,event in ipairs({"SCREENSHOT_SUCCEEDED","SCREENSHOT_FAILED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_DEAD","UNIT_ENTERED_VEHICLE","UNIT_EXITED_VEHICLE","PLAYER_ALIVE","PLAYER_UNGHOST"}) do
    pcall(driver.RegisterEvent,driver,event)
end
driver:SetScript("OnEvent",function(_,event,unit)
    if not active then
        if pendingCamera and (event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST" or (event=="UNIT_EXITED_VEHICLE" and unit=="player")) then Q:Changed() end
        return
    end
    if event=="PLAYER_DEAD" or (event=="UNIT_ENTERED_VEHICLE" and unit=="player") then
        Q:ExitPhoto("Player state changed.")
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then updateOverlay()
    elseif capturePhase=="result" and event=="SCREENSHOT_SUCCEEDED" then screenshotDone("Screenshot saved to the WoW Screenshots folder.")
    elseif capturePhase=="result" and event=="SCREENSHOT_FAILED" then screenshotDone("Screenshot failed; try the native screenshot key.") end
end)
local timer=0
driver:SetScript("OnUpdate",function(_,dt)
    if not active then
        if pendingAlpha and not combat() then restoreAlpha() end
        return
    end
    if unsafe() then Q:ExitPhoto("Player state changed.");return end
    if rotationStop and type(IsMouseButtonDown)=="function" and not safe(IsMouseButtonDown,"LeftButton") then stopOrbit() end
    if not UIParent:IsShown() or (safe(UIParent.GetAlpha,UIParent) or 1)>.025 then
        Q:ExitPhoto("HUD visibility changed.");return
    end
    local t=clock()
    if capturePhase=="countdown" then
        if t>=deadline then
            capturePhase="settle";deadline=t+.22
            hiding=true;panel:Hide();hiding=false
            updateOverlay()
        else report("Capture in "..math.ceil(deadline-t).."...") end
    elseif capturePhase=="settle" and t>=deadline then
        capturePhase="result";deadline=t+1.2
        if not attempt(Screenshot) then screenshotDone("Screenshot request failed.") end
    elseif capturePhase=="result" and t>=deadline then
        screenshotDone("Capture requested. Check your Screenshots folder.")
    end
    timer=timer+dt
    if timer>=.25 then
        timer=0
        local z=zoom()
        panel.cameraLabel:SetText(z and ("CAMERA DISTANCE  %.1f"):format(z) or "CAMERA  |  ESC to exit")
    end
end)
