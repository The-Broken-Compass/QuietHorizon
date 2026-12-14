-- Quiet Horizon Photo Studio: world camera controls and cosmetic composition.
-- No actor injection, skeletal edits, game-state manipulation, or third-party libraries.
local _,Q=...
local G=_G
local panel,overlay,driver
local compositionCuts
local state,active,pendingCamera=nil,false,nil
local hiding, syncing=false,false
local buildFailed=false
local capturePhase,deadline=nil,nil
local sequenceLeft,sequenceGap=0,3
local comparison=false
local lastRecipe, personalUndo, personalRedo, suggestedAction
local fineAdjust=false
local history,redo,lastView,locks={}, {}, nil, {}
local snapshot, observeView, syncLocks, updateHistoryButtons
local replaying=false
local zoomObserveUntil=nil
local lockFields={color={"tint","strength","dim","lift","vignette"},guides={"ratio","guide","grid","bars","caption","captionVisible"}}
local function cameraLocked() return active and locks.camera~=nil end
local rotationStop
local pendingAlpha
local tintNames=Q.photoTintNames
local guides={"Thirds","Center","Golden","Safe","Comic 2","Comic 3","Headroom","Portrait lines","Horizon"}
local ratios={"Free","Portrait","Square","Wide","Ultra"}
local aspects={Portrait=.8,Square=1,Wide=16/9,Ultra=21/9}
local tints=Q.photoTints
local compositions={
    Portrait={zoom=4.5,shoulder=1.25,vignette=.34,bars=0,tint="Natural",strength=.08},
    Landscape={zoom=17,shoulder=0,vignette=.12,bars=.08,tint="Natural",strength=.06},
    Detail={zoom=2.3,shoulder=.55,vignette=.20,bars=0,tint="Natural",strength=.08},
}
local recipes={
    {label="Headshot",zoom=3.5,shoulder=.55,ratio="Portrait",guide="Headroom",tint="Natural",strength=0,vignette=.18,bars=0,dim=0,lift=0},
    {label="Full body",zoom=8,shoulder=0,ratio="Portrait",guide="Portrait lines",tint="Natural",strength=0,vignette=.12,bars=0,dim=0,lift=0},
    {label="Group photo",zoom=14,shoulder=0,ratio="Wide",guide="Safe",tint="Natural",strength=0,vignette=.08,bars=0,dim=0,lift=0},
    {label="Tavern",zoom=6,shoulder=.8,ratio="Wide",guide="Thirds",tint="Candlelight",strength=.12,vignette=.30,bars=0,dim=0,lift=.04},
    {label="Campfire",zoom=9,shoulder=0,ratio="Wide",guide="Thirds",tint="Amber",strength=.10,vignette=.25,bars=0,dim=0,lift=.06},
    {label="Night watch",zoom=12,shoulder=1,ratio="Wide",guide="Horizon",tint="Moonlight",strength=.10,vignette=.24,bars=0,dim=0,lift=.08},
    {label="Battlefield",zoom=19,shoulder=0,ratio="Ultra",guide="Horizon",tint="Storm",strength=.12,vignette=.16,bars=0,dim=.08,lift=0},
    {label="Mounted portrait",zoom=12,shoulder=0,ratio="Free",guide="Portrait lines",tint="Natural",strength=0,vignette=.15,bars=0,dim=0,lift=0},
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
    if unsafe() or not cameraAllowed() or cameraLocked() then return false end
    local ok=attempt(amount<0 and CameraZoomIn or CameraZoomOut, math.abs(amount))
    if ok and active and observeView then if not replaying then zoomObserveUntil=clock()+.5 end;observeView() end
    return ok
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
    if panel and panel.qhSimpleStatus then panel.qhSimpleStatus:SetText(text) end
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
    p.dim=bounded(p.dim,0,0,.45);p.lift=bounded(p.lift,0,0,.30)
    p.tint=tints[p.tint] and p.tint or "Natural"
    p.grid=p.grid~=false
    if p.delay~=0 and p.delay~=3 and p.delay~=5 and p.delay~=10 then p.delay=0 end
    if type(p.slots)~="table" then p.slots={} end
    if type(p.bookmarks)~="table" then p.bookmarks={} end
    p.ratio=aspects[p.ratio] and p.ratio or "Free"
    local valid=false;for _,g in ipairs(guides) do if p.guide==g then valid=true end end
    if not valid then p.guide="Thirds" end
    if p.sequenceCount~=3 and p.sequenceCount~=5 then p.sequenceCount=1 end
    if p.sequenceGap~=5 then p.sequenceGap=3 end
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
    local b=(Q.newButton and Q.newButton(parent) or CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"))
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
local gameplaySuppressed=false
local function gameplayEnabled(db)
    if not db or not db.enabled then return false end
    if Q.SceneEffect and Q:SceneEffect() then return true end
    if Q.RoleplayActive and Q:RoleplayActive() then return Q:RoleplayFilm() end
    return db.gameplayEffects
end
local function updateOverlay()
    if not overlay then return end
    local db=Q:DB()
    local p
    if active then if syncLocks then syncLocks() end;if observeView then observeView() end;p=prefs()
    elseif gameplayEnabled(db) and not gameplaySuppressed then
        p=(Q.SceneEffect and Q:SceneEffect()) or {tint=tints[db.gameplayTint] and db.gameplayTint or "Natural",strength=db.gameplayStrength,vignette=db.gameplayVignette,bars=db.gameplayBars,dim=db.gameplayDim,lift=db.gameplayLift,ratio="Free",grid=false,captionVisible=false}
    else overlay:Hide();return end
    overlay:Show()
    local neutral=active and comparison
    local color=tints[p.tint]
    overlay.tint:SetColorTexture(color[1],color[2],color[3],(neutral or p.tint=="Natural") and 0 or p.strength)
    overlay.dim:SetColorTexture(0,0,0,neutral and 0 or (p.dim or 0))
    overlay.lift:SetColorTexture(.75,.75,.75,neutral and 0 or (p.lift or 0))
    overlay.vignette:SetAlpha(neutral and 0 or p.vignette)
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
    elseif p.guide=="Comic 3" then xs,ys={1/3,2/3},{}
    elseif p.guide=="Headroom" then xs,ys={.5},{.75}
    elseif p.guide=="Portrait lines" then xs,ys={.25,.75},{.67}
    elseif p.guide=="Horizon" then xs,ys={},{.5} end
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
    overlay.dim=solid(overlay,"BORDER",0,0,0,0);overlay.dim:SetAllPoints(overlay)
    overlay.lift=solid(overlay,"ARTWORK",.75,.75,.75,0);overlay.lift:SetAllPoints(overlay)
    -- ADD is an optical brightening approximation, not a luminance-aware filter.
    attempt(overlay.lift.SetBlendMode,overlay.lift,"ADD")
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
function Q:ValidGameplayTint(value) return type(value)=="string" and tints[value]~=nil end
function Q:NextGameplayTint() return cycle(tintNames,Q:DB().gameplayTint) end
local gameplayVisible,overlayBuildFailed=false,false
function Q:RefreshGameplayOverlay(suppress,force)
    if active then return end
    gameplaySuppressed=suppress==true
    local db=Q:DB()
    local visible=gameplayEnabled(db) and not gameplaySuppressed or false
    if visible and not overlay then
        if overlayBuildFailed then return end
        local ok=pcall(buildOverlay)
        if not ok then if overlay then attempt(overlay.Hide,overlay) end;overlay=nil;overlayBuildFailed=true;self:Print("Cosmetic overlay unavailable. Reload to retry.");return end
    end
    if force or visible~=gameplayVisible then updateOverlay() end
    gameplayVisible=visible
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
        if active and not syncing then
            callback(v)
            if observeView then observeView() end
            if locks.color and (key=="dim" or key=="lift" or key=="vignette" or key=="strength") or locks.guides and key=="bars" or cameraLocked() and (key=="shoulder" or key=="framing") then
                local actual=(key=="shoulder" and state.shoulder) or (key=="framing" and (state.framing or .4)) or prefs()[key]
                if actual~=nil then local old=syncing;syncing=true;s:SetValue(actual);val:SetText(formatter(actual));syncing=old end
            end
        end
    end)
    parent.sliders[key]={widget=s,label=val,format=formatter,step=step}
end
local function pct(x) return ("%d%%"):format(math.floor(x*100+.5)) end
local function shoulderText(x)
    if math.abs(x)<.05 then return "Centered" end
    return ("%.2f %s"):format(math.abs(x),x<0 and "L" or "R")
end
local function updateControls()
    if not panel or not active then return end
    if syncLocks then syncLocks() end
    local p=prefs()
    syncing=true
    local values={shoulder=state.shoulder,vignette=p.vignette,bars=p.bars,strength=p.strength,dim=p.dim,lift=p.lift,framing=state.framing or .4}
    for k,s in pairs(panel.sliders) do
        s.widget:SetValue(values[k]);s.label:SetText(s.format(values[k]))
    end
    for name,b in pairs(panel.tints) do
        if p.tint==name then b:LockHighlight() else b:UnlockHighlight() end
    end
    panel.grid:SetText(p.grid and "Grid: On" or "Grid: Off")
    panel.delay:SetText("Timer: "..p.delay.."s")
    panel.ratio:SetText("Frame: "..p.ratio);panel.guide:SetText("Guide: "..p.guide);panel.film:SetText("Film choices >");panel.tintLabel:SetText("Film: "..p.tint.." >")
    if panel.sliders.framing then
        if state.framing and state.cameraAllowed and cameraAllowed() then panel.sliders.framing.widget:Enable() else panel.sliders.framing.widget:Disable() end
    end
    panel.captionToggle:SetText(p.captionVisible and "Hide caption" or "Show caption")
    local idx=panel.bookmarkIndex
    local b=p.bookmarks[idx];panel.bookmark:SetText("Bookmark "..idx)
    if panel.lastBookmark~=idx then panel.bookmarkName:SetText(type(b)=="table" and plain(b.name) or "");panel.lastBookmark=idx end
    if panel.lastCaption~=p.caption then panel.caption:SetText(p.caption);panel.lastCaption=p.caption end
    for i,b in ipairs(panel.loadSlots) do
        if type(p.slots[i])=="table" then b:Enable() else b:Disable() end
    end
    if panel.qhSimpleFilm then panel.qhSimpleFilm:SetText("Film: "..p.tint.." >");panel.qhSimpleTimer:SetText("Timer: "..p.delay.."s");panel.qhSimpleLight:SetText("Light: "..Q:LightChoice(p.dim,p.lift).label.." >") end
    syncing=false
    updateOverlay()
end
local function setShoulder(v)
    if not active or unsafe() or cameraLocked() then return end
    if not state.cameraAllowed or not cameraAllowed() or not state.originalShoulder then report("Shoulder control unavailable. Use mouse camera controls.");return end
    local desired=bounded(v,0,-3,3)
    if setCVar("test_cameraOverShoulder",desired) then state.shoulder=desired
    else report("Client refused shoulder adjustment.") end
end
local framePad="test_cameraDynamicPitchBaseFovPad"
local frameEnable="test_cameraDynamicPitch"
local function restoreFraming()
    local db=Q:DB();local b=db and db.photoFramingBackup
    if type(b)~="table" then if db then db.photoFramingBackup=nil end;return end
    if unsafe() or not cameraAllowed() then return end
    for _,key in ipairs({frameEnable,framePad}) do
        local e=b[key]
        if type(e)=="table" and tonumber(e.original) and tonumber(e.applied) then
            local current=tonumber(getCVar(key))
            if current and math.abs(current-tonumber(e.applied))>.035 then b[key]=nil
            elseif current and setCVar(key,e.original) then b[key]=nil end
        else b[key]=nil end
    end
    if not next(b) then db.photoFramingBackup=nil end
end
local function setFraming(v)
    if not active or unsafe() or not state.cameraAllowed or not cameraAllowed() or cameraLocked() then return false end
    local originalPad,originalEnable=getCVar(framePad),getCVar(frameEnable)
    if not originalPad or not originalEnable then report("Vertical framing is not exposed by this client.");return false end
    local db=Q:DB();local b=type(db.photoFramingBackup)=="table" and db.photoFramingBackup or {};db.photoFramingBackup=b
    local function write(key,value)
        local old=getCVar(key)
        if not old then return false end
        if b[key] and (type(b[key])~="table" or not tonumber(b[key].applied) or math.abs(tonumber(old)-tonumber(b[key].applied))>.035) then return false end
        local ok=setCVar(key,value);local new=getCVar(key)
        if new and math.abs(tonumber(new)-tonumber(old))>.001 then
            b[key]={original=b[key] and b[key].original or old,applied=new}
        end
        return ok
    end
    if write(framePad,bounded(v,.4,0,.90)) and write(frameEnable,1) then state.framing=tonumber(getCVar(framePad));state.framingUsed=true;return true end
    restoreFraming();state.framing=tonumber(getCVar(framePad));state.framingUsed=false;report("Client refused vertical framing; original settings restored when safe.");return false
end
local function applyComposition(c)
    if not active or type(c)~="table" then return end
    local previousReplay=replaying;replaying=true
    local p=prefs()
    p.vignette=bounded(c.vignette,p.vignette,0,1)
    p.bars=bounded(c.bars,p.bars,0,.2)
    p.strength=bounded(c.strength,p.strength,0,.25)
    p.dim=bounded(c.dim,0,0,.45);p.lift=bounded(c.lift,0,0,.30)
    p.tint=tints[c.tint] and c.tint or p.tint
    if c.grid~=nil then p.grid=c.grid==true end
    if c.ratio then p.ratio=c.ratio end
    if c.guide then p.guide=c.guide end
    if c.caption~=nil then p.caption=plain(c.caption);p.captionVisible=c.captionVisible==true end
    if state.cameraAllowed and not cameraLocked() then
        if c.zoom~=nil then setZoom(c.zoom) end
        if c.shoulder~=nil then setShoulder(c.shoulder) end
        if c.framing~=nil then setFraming(c.framing) elseif state.framingUsed then restoreFraming();state.framingUsed=false;state.framing=tonumber(getCVar(framePad)) end
    end
    replaying=previousReplay
    updateControls()
end
snapshot=function()
    local p=prefs()
    return {zoom=zoom(),shoulder=state.shoulder,vignette=p.vignette,bars=p.bars,tint=p.tint,strength=p.strength,grid=p.grid,dim=p.dim,lift=p.lift,framing=state.framingUsed and state.framing or nil,
        ratio=p.ratio,guide=p.guide,caption=p.caption,captionVisible=p.captionVisible}
end
-- Sequenced, user-selected composition cuts; no arbitrary camera scripts or orbit automation.
function Q:StopCompositionCuts() compositionCuts=nil end
function Q:PlayCompositionCuts(spec)
 if not active or unsafe() or not cameraAllowed() or cameraLocked() or capturePhase then return nil,"Open Photo Studio with an available, unlocked camera first." end
 if type(spec)~="string" or not spec:match("^%s*%d[%d,%s]*$") then return nil,"Enter 2-8 saved bookmark numbers." end
 local cuts={};for n in spec:gmatch("%d+") do local b=prefs().bookmarks[tonumber(n)];if not b or type(b.data)~="table" or #cuts>=8 then return nil,"Use 2-8 saved bookmarks." end;cuts[#cuts+1]=b.data end
 if #cuts<2 then return nil,"Save and choose at least two bookmarks." end
 stopOrbit();compositionCuts={items=cuts,index=1,next=clock()+3};applyComposition(cuts[1]);return true
end
function Q:SetCompositionCaption(text)
 if not active or unsafe() then return nil,"Open Photo Studio first." end
 local p=prefs();p.caption=plain(text);p.captionVisible=p.caption~="";updateControls();return true
end
-- Session-only history: settings controlled by Horizon, not world orbit or game actions.
local function same(a,b)
    if not a or not b then return false end
    for k,v in pairs(a) do if b[k]~=v then return false end end
    for k,v in pairs(b) do if a[k]~=v then return false end end
    return true
end
local function push(stack,value)
    stack[#stack+1]=value;if #stack>30 then table.remove(stack,1) end
end
syncLocks=function()
    if not active then return end
    local p=prefs()
    for group,fields in pairs(lockFields) do
        if locks[group] then for _,k in ipairs(fields) do p[k]=locks[group][k] end end
    end
end
observeView=function()
    if not active or replaying or capturePhase then return end
    syncLocks()
    local current=snapshot()
    if lastView and not same(lastView,current) then push(history,lastView);redo={} end
    lastView=current
    if updateHistoryButtons then updateHistoryButtons() end
end
function Q:TogglePhotoLock(group)
    if not active or capturePhase or unsafe() or (group~="camera" and not lockFields[group]) then return false end
    if locks[group] then locks[group]=nil else locks[group]=snapshot();if group=="camera" then stopOrbit() end end
    if updateHistoryButtons then updateHistoryButtons() end
    report(group..(locks[group] and " locked for Horizon controls." or " unlocked."));return true
end
function Q:PhotoHistory(direction)
    if not active or capturePhase or unsafe() then return false end
    if next(locks) then report("Unlock composition groups before undo or redo.");return false end
    observeView()
    local from,to=history,redo;if direction=="redo" then from,to=redo,history end
    if #from==0 then report("No composition history in this direction.");return false end
    local target=table.remove(from);push(to,snapshot());zoomObserveUntil=nil
    replaying=true;applyComposition(target);replaying=false
    lastView=snapshot();if updateHistoryButtons then updateHistoryButtons() end
    report("Composition "..direction.." requested. Native camera adjustments are best effort.");return true
end
function Q:PhotoHistoryState() return #history,#redo,locks.camera~=nil,locks.color~=nil,locks.guides~=nil end
local function resetHistory()
    history,redo,locks={}, {}, {};lastView=nil;replaying=false;zoomObserveUntil=nil
    if active then lastView=snapshot() end
    if updateHistoryButtons then updateHistoryButtons() end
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
    if not active or unsafe() or not cameraAllowed() or cameraLocked() then return end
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
    sequenceLeft=0
    if panel.qhCompactCapture then panel.qhCompactCapture:SetText("Capture") end
    capturePhase,deadline=nil,nil
    panel:Show()
    updateOverlay()
    report(message)
end
local function beginCapture(single)
    if not active then return end
    compositionCuts=nil
    for _,w in ipairs(BrokenCompassPhaseWindows or {}) do w:Hide() end
    if capturePhase then
        if capturePhase=="between" or (capturePhase=="countdown" and sequenceLeft>1) then screenshotDone("Sequence cancelled; already saved shots remain.") end
        return
    end
    if type(Screenshot)~="function" then report("Screenshot API unavailable. Use your normal screenshot key.");return end
    if Q.Tutorial then Q.Tutorial.hideForCapture() end
    stopOrbit()
    comparison=false
    Q:ClosePhotoPickers(panel);Q:ClosePhotoPickers(panel.qhBasic);if panel.qhHistory then panel.qhHistory:Hide() end;if panel.qhCorrection then panel.qhCorrection:Hide() end
    if panel.qhPhotography then panel.qhPhotography:Hide() end
    if panel.qhPersonalization then panel.qhPersonalization:Hide() end
    sequenceLeft=single==true and 1 or prefs().sequenceCount;sequenceGap=prefs().sequenceGap
    if sequenceLeft>1 and panel.qhCompactCapture then panel.qhCompactCapture:SetText("Cancel") end
    updateOverlay()
    capturePhase="countdown";deadline=clock()+prefs().delay
    report("Preparing clean capture...")
end
local function buildPanel()
    panel=CreateFrame("Frame","QuietHorizonPhotoStudio",UIParent,"BackdropTemplate")
    panel:SetSize(404,849);panel:SetPoint("LEFT",UIParent,"LEFT",26,0)
    local h=UIParent:GetHeight()
    if h<850 then panel:SetScale(math.max(.55,h/850)) end
    panel:SetFrameStrata("DIALOG");panel:SetClampedToScreen(true)
    panel:SetIgnoreParentAlpha(true);panel:EnableMouse(true)
    panel:SetMovable(true);panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart",panel.StartMoving);panel:SetScript("OnDragStop",panel.StopMovingOrSizing)
    panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    panel:SetBackdropColor(.045,.065,.078,.95);panel:SetBackdropBorderColor(.30,.53,.52,1)
    Q.bookWindow(panel,"BookPage")
    panel.sliders={};panel.tints={};panel.loadSlots={}
    local title=label(panel,"PHOTO STUDIO","GameFontNormalLarge",20,-16)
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
        if cameraLocked() then report("Camera controls locked.");return end
        if state.originalZoom then setZoom(state.originalZoom) end
        if state.originalShoulder then setShoulder(tonumber(state.originalShoulder)) end
        restoreFraming();state.framing=tonumber(getCVar(framePad));state.framingUsed=false
        updateControls()
    end)
    slider(panel,"shoulder","Shoulder offset",-175,-3,3,.05,shoulderText,function(v) setShoulder(v) end)
    slider(panel,"framing","Vertical framing (dynamic pitch)",-219,0,.9,.05,pct,function(v) setFraming(v);updateControls() end)
    label(panel,"NATIVE ACTIONS / VISIBLE TO OTHER PLAYERS","GameFontNormalSmall",20,-265)
    local function doAction(e) if not Q:PerformPhotoAction(e) then report("Action unavailable or refused by client.") else report("Native action requested; animation depends on character and client.") end end
    btn(panel,"Sit",20,-283,84,24,function() doAction({token="SIT"}) end)
    btn(panel,"Kneel",112,-283,84,24,function() doAction({token="KNEEL"}) end)
    btn(panel,"Stand",204,-283,84,24,function() doAction({token="STAND"}) end)
    local actions=btn(panel,"Actions >",296,-283,84,24,function() end)
    Q:AttachPhotoPicker(panel,actions,"Native emotes & actions",function() return Q:NativeActions() end,doAction)
    panel.tintLabel=btn(panel,"Film: Natural >",20,-317,196,22,function() prefs().tint=cycle(tintNames,prefs().tint);updateControls() end)
    local light=btn(panel,"Light correction >",224,-317,156,20,function() end)
    local correction=CreateFrame("Frame",nil,panel,"BackdropTemplate")
    correction:SetSize(400,290);correction:SetPoint("CENTER",panel,"CENTER");correction:SetFrameLevel(panel:GetFrameLevel()+30)
    correction:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    correction:SetBackdropColor(.035,.055,.065,1);correction:SetBackdropBorderColor(.48,.72,.69,1);correction:EnableMouse(true)
    correction.sliders={}
    label(correction,"LIGHT CORRECTION","GameFontNormal",20,-15)
    btn(correction,"Close",300,-8,80,23,function() correction:Hide() end)
    local preset=btn(correction,"Choose correction preset >",20,-42,360,25,function() end)
    slider(correction,"dim","Dimming (bright areas)",-82,0,.45,.01,pct,function(v) prefs().dim=v;updateOverlay() end)
    slider(correction,"lift","Light lift (dark areas)",-128,0,.30,.01,pct,function(v) prefs().lift=v;updateOverlay() end)
    local hint=label(correction,"Screen overlays only. Lift adds light across the image; dimming reduces glare. Neither changes native exposure or recovers clipped highlights.","GameFontHighlightSmall",20,-180);hint:SetWidth(360)
    local function syncLight()
        local p=prefs();syncing=true;correction.sliders.dim.widget:SetValue(p.dim);correction.sliders.lift.widget:SetValue(p.lift);syncing=false
    end
    -- Picker is anchored to the main studio to stay inside the window.
    Q:AttachPhotoPicker(panel,preset,"Light correction presets",function() return Q.lightPresets end,function(e) prefs().dim=e.dim;prefs().lift=e.lift;syncLocks();syncLight();updateOverlay() end)
    light:SetScript("OnClick",function() Q:ClosePhotoPickers(panel);if correction:IsShown() then correction:Hide() else syncLight();correction:Show() end end)
    correction:Hide();panel.qhCorrection=correction
    for i,name in ipairs({"Natural","Amber","Moonlight","Dusk"}) do
        local n=name
        panel.tints[n]=btn(panel,n,20+(i-1)*91,-338,88,24,function() prefs().tint=n;updateControls() end)
    end
    slider(panel,"strength","Tint strength",-370,0,.25,.01,pct,function(v) prefs().strength=v;updateOverlay() end)
    slider(panel,"vignette","Vignette",-414,0,1,.05,pct,function(v) prefs().vignette=v;updateOverlay() end)
    slider(panel,"bars","Letterbox",-458,0,.2,.01,pct,function(v) prefs().bars=v;updateOverlay() end)
    panel.grid=btn(panel,"Grid: On",20,-500,116,24,function() local p=prefs();p.grid=not p.grid;updateControls() end)
    panel.delay=btn(panel,"Timer: 0s",142,-500,116,24,function() local p=prefs();p.delay=p.delay==0 and 3 or p.delay==3 and 5 or p.delay==5 and 10 or 0;updateControls() end)
    btn(panel,"Cancel shot",264,-500,116,24,function() if capturePhase then screenshotDone("Capture cancelled.") end end)
    label(panel,"COMPOSITION MEMORY  /  CAMERA ORBIT NOT SAVED","GameFontNormalSmall",20,-537)
    for i=1,3 do
        local slot=i
        btn(panel,"Save "..i,20+(i-1)*122,-555,56,22,function() saveSlot(slot) end)
        panel.loadSlots[i]=btn(panel,"Load "..i,78+(i-1)*122,-555,58,22,function() applyComposition(prefs().slots[slot]);report("Composition "..slot.." loaded.") end)
    end
    label(panel,"ADVANCED FRAMING / NAMED BOOKMARKS", "GameFontNormalSmall",20,-590)
    panel.ratio=btn(panel,"Frame: Free",20,-610,116,24,function() local p=prefs();p.ratio=cycle(ratios,p.ratio);updateControls() end)
    panel.guide=btn(panel,"Guide: Thirds",142,-610,116,24,function() local p=prefs();p.guide=cycle(guides,p.guide);p.grid=true;updateControls() end)
    panel.film=btn(panel,"Film choices >",264,-610,116,24,function() end)
    Q:AttachPhotoPicker(panel,panel.film,"Choose film treatment",function() return Q:FilmChoices() end,function(e) prefs().tint=e.value;updateControls() end)
    local function edit(text,x,y,w,n)
        local e=Q.box(panel,x,y,w,24,n,false)
        e:SetText(text)
        e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end);e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        return e
    end
    panel.caption=edit("",20,-640,244,100)
    panel.captionToggle=btn(panel,"Show caption",270,-640,110,24,function()
        local p=prefs();local v=plain(panel.caption:GetText())
        if v~=p.caption then p.caption=v;p.captionVisible=v~="" else p.captionVisible=not p.captionVisible end
        updateControls()
    end)
    panel.bookmarkIndex=1
    panel.bookmark=btn(panel,"Bookmark 1",20,-672,116,24,function()
        panel.bookmarkIndex=panel.bookmarkIndex%8+1;updateControls()
    end)
    panel.bookmarkName=edit("",142,-672,238,44)
    btn(panel,"Save bookmark",20,-703,116,24,function()
        local p=prefs();local name=plain(panel.bookmarkName:GetText())
        if name=="" then report("Name the bookmark first.");return end
        p.bookmarks[panel.bookmarkIndex]={name=name,data=snapshot()};report("Saved "..name..".");updateControls()
    end)
    btn(panel,"Load bookmark",142,-703,116,24,function()
        local b=prefs().bookmarks[panel.bookmarkIndex]
        if type(b)~="table" or type(b.data)~="table" then report("No saved bookmark.");return end
        applyComposition(b.data);report("Loaded "..plain(b.name)..".")
    end)
    btn(panel,"Reset framing",264,-703,116,24,function()
        local p=prefs();p.ratio="Free";p.guide="Thirds";p.captionVisible=false;updateControls()
    end)
    local tools=btn(panel,"Photo tools >",248,-60,132,20,function() end)
    local toolbox=CreateFrame("Frame",nil,panel,"BackdropTemplate")
    toolbox:SetSize(380,562);toolbox:SetPoint("CENTER",panel,"CENTER");toolbox:SetFrameLevel(panel:GetFrameLevel()+30)
    toolbox:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    toolbox:SetBackdropColor(.035,.055,.065,1);toolbox:SetBackdropBorderColor(.48,.72,.69,1);toolbox:EnableMouse(true)
    label(toolbox,"PHOTOGRAPHY TOOLS","GameFontNormal",14,-14)
    btn(toolbox,"Close",290,-8,76,24,function() toolbox:Hide() end)
    local recipe=btn(toolbox,"Choose scene / portrait >",14,-42,352,24,function() end)
    Q:AttachPhotoPicker(panel,recipe,"Composition recipes",function() return recipes end,function(e)
        lastRecipe=snapshot();comparison=false;toolbox:Hide();local c={};for k,v in pairs(e) do c[k]=v end;c.grid=true;applyComposition(c);report(e.label.." applied; adjust camera manually if needed.")
    end)
    btn(toolbox,"Undo recipe",14,-74,170,24,function()
        if lastRecipe then local c=lastRecipe;lastRecipe=nil;applyComposition(c);report("Previous composition requested.") else report("No recipe to undo this session.") end
    end)
    local compare=btn(toolbox,"Compare: effects on",196,-74,170,24,function() end)
    local function refreshCompare() compare:SetText(comparison and "Compare: neutral" or "Compare: effects on") end
    compare:SetScript("OnClick",function() comparison=not comparison;refreshCompare();updateOverlay() end)
    local hint=label(toolbox,"Compare temporarily removes tint, dim, lift and vignette. Framing masks and guides stay. Capture uses the saved effects.","GameFontHighlightSmall",14,-107);hint:SetWidth(352)
    local reset=btn(toolbox,"Reset color & light",14,-159,170,24,function()
        local p=prefs();p.tint="Natural";p.strength=0;p.dim=0;p.lift=0;p.vignette=0;comparison=false;refreshCompare();updateControls()
    end)
    btn(toolbox,"Reset guides / masks",196,-159,170,24,function()
        local p=prefs();p.guide="Thirds";p.grid=true;p.ratio="Free";p.bars=0;updateControls()
    end)
    label(toolbox,"TIMED SCREENSHOTS  /  NO AUTO EMOTES","GameFontNormalSmall",14,-198)
    local count,gap
    local function refreshSequence()
        local p=prefs();count:SetText("Shots: "..p.sequenceCount);gap:SetText("Gap: "..p.sequenceGap.."s")
    end
    count=btn(toolbox,"Shots: 1",14,-219,170,24,function() local p=prefs();p.sequenceCount=p.sequenceCount==1 and 3 or p.sequenceCount==3 and 5 or 1;refreshSequence() end)
    gap=btn(toolbox,"Gap: 3s",196,-219,170,24,function() local p=prefs();p.sequenceGap=p.sequenceGap==3 and 5 or 3;refreshSequence() end)
    local seqHint=label(toolbox,"One capture click starts 1, 3 or 5 stills. Timer applies to the first. Gap starts after each confirmed screenshot. Cancel shot or Exit stops the rest.","GameFontHighlightSmall",14,-254);seqHint:SetWidth(352)
    btn(toolbox,"Start capture",14,-320,170,26,beginCapture)
    btn(toolbox,"Cancel shot",196,-320,170,26,function() if capturePhase then screenshotDone("Capture cancelled.") end end)
    if Q.AttachPersonalization then
        label(toolbox,"PERSONAL COMPOSITIONS & FAVORITES","GameFontNormalSmall",14,-357)
        local personal=btn(toolbox,"My pose recipes >",14,-375,170,24,function() end)
        local personalFrame=Q:AttachPersonalization(panel,personal,"pose",function()
            local v=snapshot();local p=Q.Personalization.db();v.action=p.recentActions[1];return v
        end,function(v)
            if not active or capturePhase or unsafe() then return false,"Not safe to apply now." end
            personalUndo=snapshot();personalRedo=nil;applyComposition(v);suggestedAction=v.action
            return true,"Pose loaded. Suggested action: "..(v.action and "/"..v.action:lower() or "none")..". Use Actions to perform it yourself."
        end)
        personal:HookScript("OnClick",function() if personalFrame:IsShown() then toolbox:Hide() end end)
        btn(toolbox,"Favorite current film",196,-375,170,24,function() local on=Q.Personalization.favorite("film",prefs().tint);report(on and "Film favorited." or "Film removed from favorites.") end)
        btn(toolbox,"Favorite last emote",14,-405,170,24,function() local token=Q.Personalization.db().recentActions[1];if token then local on=Q.Personalization.favorite("action",token);report(on and "Emote favorited." or "Emote removed from favorites.") else report("Perform an emote first.") end end)
        btn(toolbox,"Suggested action",196,-405,170,24,function() if suggestedAction then report("Suggested: /"..suggestedAction:lower()..". Select it in Actions to perform.") else report("No suggested action in loaded pose.") end end)
        btn(toolbox,"Undo personal load",14,-435,170,24,function() if personalUndo and not capturePhase then personalRedo=snapshot();applyComposition(personalUndo);personalUndo=nil;suggestedAction=nil;report("Previous composition requested.") else report("No personal load to undo.") end end)
        btn(toolbox,"Redo personal load",196,-435,170,24,function() if personalRedo and not capturePhase then personalUndo=snapshot();applyComposition(personalRedo);personalRedo=nil;report("Personal composition requested.") else report("No personal load to redo.") end end)
        local fine=btn(toolbox,"Fine adjustments: Off",14,-465,352,24,function() end)
        fine:SetScript("OnClick",function()
            fineAdjust=not fineAdjust
            for _,group in ipairs({panel.sliders,correction.sliders}) do for _,v in pairs(group) do v.widget:SetValueStep(fineAdjust and v.step/5 or v.step) end end
            fine:SetText(fineAdjust and "Fine adjustments: On" or "Fine adjustments: Off")
        end)
    end
    local historyPanel=CreateFrame("Frame",nil,panel,"BackdropTemplate")
    historyPanel:SetSize(380,294);historyPanel:SetPoint("CENTER",panel,"CENTER");historyPanel:SetFrameLevel(panel:GetFrameLevel()+35)
    historyPanel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    historyPanel:SetBackdropColor(.035,.055,.065,1);historyPanel:SetBackdropBorderColor(.48,.72,.69,1);historyPanel:EnableMouse(true)
    label(historyPanel,"COMPOSITION HISTORY & LOCKS","GameFontNormal",14,-14)
    btn(historyPanel,"Close",290,-8,76,24,function() historyPanel:Hide();toolbox:Show() end)
    local undo=btn(historyPanel,"Undo",14,-47,170,26,function() Q:PhotoHistory("undo") end)
    local again=btn(historyPanel,"Redo",196,-47,170,26,function() Q:PhotoHistory("redo") end)
    local lockButtons={}
    for i,g in ipairs({"camera","color","guides"}) do local group=g;lockButtons[g]=btn(historyPanel,g,14,-82-(i-1)*33,352,26,function() Q:TogglePhotoLock(group) end) end
    label(historyPanel,"Locks protect Horizon adjustments only, not mouse camera or game actions. Unlock all before undo/redo. History clears when Photo Studio closes.","GameFontHighlightSmall",14,-195):SetWidth(352)
    updateHistoryButtons=function()
        undo:SetText("Undo ("..#history..")");again:SetText("Redo ("..#redo..")")
        for g,b in pairs(lockButtons) do b:SetText(g:sub(1,1):upper()..g:sub(2)..": "..(locks[g] and "Locked" or "Unlocked")) end
    end
    btn(toolbox,"History & locks >",14,-505,352,24,function() toolbox:Hide();updateHistoryButtons();historyPanel:Show() end)
    historyPanel:Hide();panel.qhHistory=historyPanel
    toolbox:Hide();panel.qhPhotography=toolbox
    tools:SetScript("OnClick",function()
        Q:ClosePhotoPickers(panel);Q:ClosePhotoPickers(panel.qhBasic);if panel.qhHistory then panel.qhHistory:Hide() end;if panel.qhCorrection then panel.qhCorrection:Hide() end;if panel.qhPersonalization then panel.qhPersonalization:Hide() end
        if toolbox:IsShown() then toolbox:Hide() else refreshCompare();refreshSequence();toolbox:Show() end
    end)
    panel.status=label(panel,"","GameFontHighlightSmall",20,-748)
    panel.status:SetWidth(362);panel.status:SetJustifyH("LEFT")
    label(panel,"Camera orbit: hold buttons or drag the world with your mouse.","GameFontDisableSmall",20,-780)
    btn(panel,"Capture screenshot",20,-810,224,27,beginCapture)
    btn(panel,"Exit Photo",250,-810,130,27,function() Q:ExitPhoto() end)
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton");close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-16,-16)
    close:SetScript("OnClick",function() Q:ExitPhoto() end)
    local detail={};for _,r in ipairs({panel:GetRegions()}) do if r:GetObjectType()=="FontString" and r~=title then detail[#detail+1]=r end end
    for _,w in ipairs({panel:GetChildren()}) do if w~=close then detail[#detail+1]=w end end
    local basic=CreateFrame("Frame",nil,panel);basic:SetAllPoints(panel);panel.qhBasic=basic
    label(basic,"FRAME / drag the world to orbit", "GameFontNormalSmall",20,-50)
    for i,name in ipairs({"Portrait","Landscape","Detail"}) do local c=compositions[name];btn(basic,name,20+(i-1)*122,-72,116,24,function() applyComposition(c) end) end
    btn(basic,"Closer",20,-106,116,24,function() changeZoom(-.8) end)
    btn(basic,"Farther",142,-106,116,24,function() changeZoom(.8) end)
    btn(basic,"Center",264,-106,116,24,function() setShoulder(0);updateControls() end)
    panel.qhSimpleFilm=btn(basic,"Film: Natural >",20,-145,360,28,function() prefs().tint=cycle(tintNames,prefs().tint);updateControls() end)
    panel.qhSimpleLight=btn(basic,"Light: Neutral >",20,-182,360,28,function() local p=prefs();local e=Q:LightChoice(p.dim,p.lift,true);p.dim=e.dim;p.lift=e.lift;updateControls() end)
    local simpleAction=btn(basic,"Emotes & actions >",20,-219,360,28,function() end)
    Q:AttachPhotoPicker(basic,simpleAction,"Native emotes & actions",function() return Q:NativeActions() end,doAction)
    panel.qhSimpleTimer=btn(basic,"Timer: 0s",20,-258,174,26,function() local p=prefs();p.delay=p.delay==0 and 3 or p.delay==3 and 5 or p.delay==5 and 10 or 0;updateControls() end)
    btn(basic,"Cancel shot",206,-258,174,26,function() if capturePhase then screenshotDone("Capture cancelled.") end end)
    local simpleStatus=label(basic,"Click Capture to take a clean screenshot. Advanced includes lighting, guides, actor stage, bookmarks and sequences.","GameFontHighlightSmall",20,-298);simpleStatus:SetWidth(360);panel.qhSimpleStatus=simpleStatus
    btn(basic,"Capture screenshot",20,-364,224,29,function() beginCapture(true) end)
    btn(basic,"Exit Photo",250,-364,130,29,function() Q:ExitPhoto() end)
    local toggle=btn(panel,"Advanced >",20,-328,360,26,function() end);panel.qhAdvancedButton=toggle
    local saved={};local function stash() saved={};for _,w in ipairs(detail) do if w:IsShown() then saved[#saved+1]=w;w:Hide() end end end
    stash()
    local advanced=false
    toggle:SetScript("OnClick",function()
        if panel.qhCompact or capturePhase then return end
        Q:ClosePhotoPickers(panel);Q:ClosePhotoPickers(basic)
        if advanced then
            if panel.qhHistory then panel.qhHistory:Hide() end;if panel.qhCorrection then panel.qhCorrection:Hide() end;if panel.qhPhotography then panel.qhPhotography:Hide() end;if panel.qhPersonalization then panel.qhPersonalization:Hide() end
            if panel.bcPageTurn then panel.bcPageTurn() end;stash();basic:Show();toggle:SetText("Advanced >");toggle:ClearAllPoints();toggle:SetPoint("TOPLEFT",panel,"TOPLEFT",20,-328);toggle:SetWidth(360);panel.qhResizePage(412)
        else
            if panel.bcPageTurn then panel.bcPageTurn() end;basic:Hide();for _,w in ipairs(saved) do w:Show() end;toggle:SetText("< Simple");toggle:ClearAllPoints();toggle:SetPoint("TOPLEFT",panel,"TOPLEFT",20,-39);toggle:SetWidth(95);panel.qhResizePage(849)
            -- Camera status is moved right to avoid the Simple button.
            panel.cameraLabel:ClearAllPoints();panel.cameraLabel:SetPoint("TOPLEFT",panel,"TOPLEFT",122,-42)
        end
        advanced=not advanced;panel.qhAdvanced=advanced;updateControls()
    end)
    basic:HookScript("OnHide",function() Q:ClosePhotoPickers(basic) end)
    Q:AttachWindowTools(panel,"photo",404,849,"Photo Studio",function() beginCapture(not panel.qhAdvanced) end,function() Q:ExitPhoto() end)
    panel.qhResizePage(412)
    panel:SetScript("OnHide",function() if active and not hiding then Q:ExitPhoto() end end)
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonPhotoStudio") end
    panel:Hide()
end
function Q:CyclePhotoFilm()
    if not active or capturePhase or unsafe() then return end
    prefs().tint=cycle(tintNames,prefs().tint);updateControls()
end
function Q:CapturePhoto() beginCapture(panel and not panel.qhAdvanced) end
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
    if not active then restoreFraming() end
    if not pendingCamera or unsafe() then return end
    local b=pendingCamera;pendingCamera=nil
    if b.allowed and cameraAllowed() then
        if b.shoulder then setCVar("test_cameraOverShoulder",b.shoulder) end
        if b.zoom then setZoom(b.zoom) end
    end
end
function Q:ExitPhoto(reason,skipRefresh)
    compositionCuts=nil
    if not active then return end
    stopOrbit()
    active=false;resetHistory();capturePhase,deadline=nil,nil;sequenceLeft=0;comparison=false;lastRecipe=nil;personalUndo=nil;personalRedo=nil;suggestedAction=nil
    if panel and panel.qhCompactCapture then panel.qhCompactCapture:SetText("Capture") end
    Q:SetNativeMapHidden(false)
    hiding=true
    if panel then Q:ClosePhotoPickers(panel);Q:ClosePhotoPickers(panel.qhBasic);if panel.qhHistory then panel.qhHistory:Hide() end;if panel.qhCorrection then panel.qhCorrection:Hide() end;if panel.qhPhotography then panel.qhPhotography:Hide() end;if panel.qhPersonalization then panel.qhPersonalization:Hide() end;panel:Hide() end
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
    if Q.CloseRoleplayControls then Q:CloseRoleplayControls() end
    if active then self:ExitPhoto();return end
    if Q.StopSceneAtmosphere then Q:StopSceneAtmosphere() end
    if not self:DB() then return end
    restoreFraming()
    if not restoreAlpha() then self:Print("HUD restore pending; try Default outside combat.");return end
    if self.CloseActorStage then self:CloseActorStage() end
    if unsafe() then self:Print("Photo Studio is available outside combat and vehicles.");return end
    if not UIParent or not UIParent:IsShown() then self:Print("Show your normal UI before opening Photo Studio.");return end
    local alpha=safe(UIParent.GetAlpha,UIParent)
    if type(alpha)~="number" or alpha<=.02 then self:Print("Restore your visible UI before opening Photo Studio.");return end
    if buildFailed then self:Print("Photo Studio unavailable. Reload the UI to retry.");return end
    if not panel then
        local ok,errorText=pcall(function() if not overlay then buildOverlay() end; buildPanel() end)
        if not ok then
            buildFailed=true;gameplayVisible=false
            if panel then attempt(panel.Hide,panel) end
            if overlay then attempt(overlay.Hide,overlay) end
            self:Print("Photo Studio could not initialize: "..tostring(errorText));return
        end
    end
    local original=getCVar("test_cameraOverShoulder")
    state={alpha=alpha,framing=getCVar(frameEnable) and tonumber(getCVar(framePad)) or nil,cameraAllowed=cameraAllowed(),originalShoulder=original,originalZoom=zoom(),shoulder=bounded(original,0,-3,3)}
    active=true;resetHistory();capturePhase,deadline=nil,nil;sequenceLeft=0;comparison=false;lastRecipe=nil;personalUndo=nil;personalRedo=nil;suggestedAction=nil
    if self.panel and self.panel:IsShown() then self.panel:Hide() end
    if self.RestoreHUDForPhoto then self:RestoreHUDForPhoto() end
    if self.RefreshQuickBar then self:RefreshQuickBar() end
    if self.RefreshMinimap then self:RefreshMinimap() end
    panel:Show();overlay:Show()
    if not self:SetNativeMapHidden(true) then
        self:ExitPhoto("Client could not safely hide the native minimap.");return
    end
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
        if event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then Q:RefreshGameplayOverlay(gameplaySuppressed,true) end
        if pendingCamera and (event=="PLAYER_ALIVE" or event=="PLAYER_UNGHOST" or (event=="UNIT_EXITED_VEHICLE" and unit=="player")) then Q:Changed() end
        return
    end
    if event=="PLAYER_DEAD" or (event=="UNIT_ENTERED_VEHICLE" and unit=="player") then
        Q:ExitPhoto("Player state changed.")
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then updateOverlay()
    elseif capturePhase=="result" and event=="SCREENSHOT_SUCCEEDED" then
        if sequenceLeft>1 then
            sequenceLeft=sequenceLeft-1;capturePhase="between";deadline=clock()+sequenceGap
            panel:Show();updateOverlay();report("Shot saved; "..sequenceLeft.." remaining. Cancel shot to stop.")
        else screenshotDone("Screenshot saved to the WoW Screenshots folder.") end
    elseif capturePhase=="result" and event=="SCREENSHOT_FAILED" then screenshotDone("Screenshot failed; try the native screenshot key.") end
end)
local timer=0
driver:SetScript("OnUpdate",function(_,dt)
    if not active then
        if pendingAlpha and not combat() then restoreAlpha() end
        if Q:DB() and Q:DB().photoFramingBackup and not unsafe() then
            timer=timer+dt;if timer>=1 then timer=0;restoreFraming() end
        end
        return
    end
    if unsafe() then Q:ExitPhoto("Player state changed.");return end
    if rotationStop and type(IsMouseButtonDown)=="function" and not safe(IsMouseButtonDown,"LeftButton") then stopOrbit() end
    if not UIParent:IsShown() or (safe(UIParent.GetAlpha,UIParent) or 1)>.025 then
        Q:ExitPhoto("HUD visibility changed.");return
    end
    local t=clock()
    if compositionCuts then
        if capturePhase or cameraLocked() or not cameraAllowed() then compositionCuts=nil
        elseif t>=compositionCuts.next then local c=compositionCuts;c.index=c.index+1;if c.index>#c.items then compositionCuts=nil else applyComposition(c.items[c.index]);c.next=t+3 end end
    end
    if capturePhase=="countdown" or capturePhase=="between" then
        if t>=deadline then
            Q:ClosePhotoPickers(panel);Q:ClosePhotoPickers(panel.qhBasic);if panel.qhHistory then panel.qhHistory:Hide() end;if panel.qhCorrection then panel.qhCorrection:Hide() end;if panel.qhPhotography then panel.qhPhotography:Hide() end
            if panel.qhPersonalization then panel.qhPersonalization:Hide() end
            comparison=false;stopOrbit()
            capturePhase="settle";deadline=t+.22
            hiding=true;panel:Hide();hiding=false
            updateOverlay()
        else report("Capture in "..math.ceil(deadline-t).."...") end
    elseif capturePhase=="settle" and t>=deadline then
        if not Q:SetNativeMapHidden(true) then screenshotDone("Minimap could not be hidden; capture cancelled.");return end
        capturePhase="result";deadline=t+(sequenceLeft>1 and 8 or 1.2)
        if Q.Tutorial then Q.Tutorial.hideForCapture() end
        if not attempt(Screenshot) then screenshotDone("Screenshot request failed.") end
    elseif capturePhase=="result" and t>=deadline then
        screenshotDone("Capture confirmation timed out; remaining shots cancelled. Check your Screenshots folder.")
    end
    timer=timer+dt
    if timer>=.25 then
        timer=0
        local z=zoom()
        if zoomObserveUntil and t>=zoomObserveUntil then zoomObserveUntil=nil;observeView() end
        panel.cameraLabel:SetText(z and ("CAMERA DISTANCE  %.1f"):format(z) or "CAMERA  |  ESC to exit")
    end
end)
