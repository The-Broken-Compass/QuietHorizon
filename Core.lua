local addon, Q = ...
local G = _G
-- The packager replaces @project-version@ with the release tag.
Q.version=("@project-version@"):gsub("^v","")
-- Each edition's TOC names it in ## X-Edition: Retail or Forever.
Q.edition=(C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(addon,"X-Edition") or "Forever"
local abs, min, max = math.abs, math.min, math.max
local defaults = {
    enabled = true, camera = true, shoulder = 1.25, centerCombat = true,
    tracker = 0.13, map = 0.70, utility = 0.28, chat = 1, bars = 0.18,
    preset = "Explore", quickbar = true, graphics = false, minimapButton = true,
    contextual = false, dialogueFocus = false, zoneTitles = false, reduceMotion = false,
    smoothCamera = false, travelView = false, highContrast = false,
}
local presets = {
    Explore = { shoulder = 1.25, tracker = 0.13, map = 0.70, utility = 0.28, chat = 1, bars = 0.18 },
    Roleplay = { shoulder = 1.65, tracker = 0.10, map = 0.45, utility = 0.18, chat = 1, bars = 0 },
    Adventure = { shoulder = 0.85, tracker = 0.55, map = 1, utility = 0.60, chat = 1, bars = 1 },
}
Q.presets, Q.defaults = presets, defaults
local groups = {
    tracker = {"ObjectiveTrackerFrame", "QuestWatchFrame"},
    map = {"MinimapCluster"},
    utility = {"MicroMenuContainer", "BagsBar"},
    chat = {"ChatFrame1", "GeneralDockManager"},
    bars = {"MainActionBar", "MainMenuBar", "MainMenuBarArtFrame", "MainMenuBarArtFrameBackground",
        "MainMenuBarLeftEndCap", "MainMenuBarRightEndCap",
        "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
        "MultiBar5", "MultiBar6", "MultiBar7", "PetActionBar", "StanceBar",
        "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer",
        "MainMenuExpBar", "ReputationWatchBar"},
}
local managed, blocked = {}, {}
local db, initialized, revealUntil, elapsed = nil, false, 0, 0
local shoulderCVar = "test_cameraOverShoulder"
local cameraState, cameraTarget, cameraFailed = nil, nil, false
local cameraConflict, combatOverride = false, false
local cameraDelay, hoverDelay = 0, 1.1
local barsHoverUntil = 0
function Q.safe(v) return not (type(issecretvalue)=="function" and issecretvalue(v)) end
function Q.call(fn,...)
    if not Q.safe(fn) or type(fn)~="function" then return nil end
    for i=1,select("#",...) do if not Q.safe(select(i,...)) then return nil end end
    local ok,a,b=pcall(fn,...)
    if ok and Q.safe(a) and Q.safe(b) then return a,b end
end
function Q.plain(v) return Q.safe(v) and type(v)=="string" and v:gsub("|","||") or "" end
local safe=Q.call
local function number(v, fallback, low, high)
    v = tonumber(v)
    if not v or v ~= v then return fallback end
    return max(low, min(high, v))
end
local function now() return safe(GetTime) or 0 end
function Q:Print(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff83c5bdQuiet Horizon|r  "..tostring(msg)) end
end
local function getCVar(key)
    return safe(C_CVar and C_CVar.GetCVar or GetCVar, key)
end
local function setCVar(key, value)
    local fn = C_CVar and C_CVar.SetCVar or SetCVar
    if type(fn) ~= "function" then return false end
    local ok, result = pcall(fn, key, tostring(value))
    if not ok or not Q.safe(result) or result == false then return false end
    local observed = tonumber(getCVar(key))
    return observed ~= nil and abs(observed - tonumber(value)) < 0.025
end
local function isCombat()
    local active=safe(InCombatLockdown)
    return combatOverride or active==true or (Q.edition=="Retail" and active~=false)
end
function Q:CombatUnsafe() return isCombat() end
local function shown(f)
    return f and safe(f.IsVisible or f.IsShown, f) == true
end
local function emergency()
    local vehicle,dead=safe(UnitInVehicle,"player"),safe(UnitIsDeadOrGhost,"player")
    return isCombat() or vehicle==true or dead==true
        or (Q.edition=="Retail" and (type(UnitInVehicle)=="function" and vehicle==nil or type(UnitIsDeadOrGhost)=="function" and dead==nil))
end
function Q:SafetyActive() return emergency() end
local function uiBusy()
    return shown(G.EditModeManagerFrame) or shown(G.GameMenuFrame) or shown(G.SettingsPanel)
        or shown(G.PetBattleFrame) or shown(G.CinematicFrame) or shown(G.MovieFrame)
        or shown(G.LootFrame) or shown(G.GossipFrame) or shown(G.QuestFrame)
        or shown(G.OverrideActionBar) or shown(G.PossessActionBar)
        or safe(HasOverrideActionBar)==true or safe(HasVehicleActionBar)==true
end
-- Opt-in contextual presentation without changing saved base profiles. Resting
-- is a conservative proxy for cities/inns; instance detection is native.
local function dialogueActive()
    return db.dialogueFocus and (shown(G.GossipFrame) or shown(G.QuestFrame))
        and not (shown(G.EditModeManagerFrame) or shown(G.GameMenuFrame) or shown(G.SettingsPanel) or shown(G.LootFrame)
            or shown(G.CinematicFrame) or shown(G.MovieFrame) or shown(G.PetBattleFrame) or shown(G.OverrideActionBar) or shown(G.PossessActionBar)
            or safe(HasOverrideActionBar)==true or safe(HasVehicleActionBar)==true)
end
local dialogueOpacity={tracker=.1,map=.3,utility=.15,chat=1,bars=0}
local function contextualView()
    if db.travelView and (safe(IsMounted)==true or safe(IsSwimming)==true or safe(UnitOnTaxi,"player")==true) then
        return {shoulder=0,tracker=.10,map=.6,utility=.15,chat=1,bars=.35},"Travel view"
    end
    if not db.contextual then return db,nil end
    if safe(IsInInstance)==true then return presets.Adventure,"Instance"
    elseif safe(IsResting)==true then return presets.Roleplay,"Resting area" end
    return db,"Base view"
end
function Q:ContextLabel()
    if not db or not db.enabled then return "Default" end
    if emergency() then return "Combat / safety" end
    if dialogueActive() then return "Dialogue focus" end
    local _,name=contextualView()
    return name or Q:Mode()
end
local function mouseOver(f)
    return safe(f.IsMouseOver, f) == true
end
local function chatActive()
    return not not safe(ChatEdit_GetActiveWindow)
end
local function restoreFrame(f, state)
    local a = safe(f.GetAlpha, f)
    if type(a) ~= "number" then return false end
    if state.last and abs(a - state.last) > 0.025 then return true end
    local ok = pcall(f.SetAlpha, f, state.base)
    local observed = safe(f.GetAlpha,f)
    return ok and type(observed) == "number" and abs(observed-state.base)<0.025
end
local function restoreAll()
    for f,s in pairs(managed) do
        if restoreFrame(f,s) then managed[f] = nil end
    end
end
local function collect()
    local found = {}
    for key, names in pairs(groups) do
        if key ~= "tracker" then
            for _, name in ipairs(names) do if G[name] then found[G[name]] = key end end
        else
            local f = G[names[1]] or G[names[2]]
            if f then found[f] = key end
        end
    end
    if not G.MicroMenuContainer and not G.BagsBar and G.MicroButtonAndBagsBar then
        found[G.MicroButtonAndBagsBar] = "utility"
    end
    -- Modern bar artwork usually inherits the main frame alpha. Account for
    -- standalone regions in clients/layouts that ignore their parent alpha.
    for _,bar in ipairs({G.MainActionBar or false, G.MainMenuBar or false}) do
        if bar then
            for _,field in ipairs({"EndCaps","BorderArt","BackgroundArt","ActionBarPageNumber"}) do
                local part=bar[field]
                if part and type(part.SetAlpha)=="function" then found[part]="bars" end
            end
        end
    end
    -- Avoid compounding alpha if an alternative HUD nests known frames.
    for f in pairs(found) do
        local p = safe(f.GetParent, f)
        local limit = 0
        while p and limit < 16 do
            if found[p] then
                if safe(f.IsIgnoringParentAlpha,f) ~= true then found[f] = nil end
                break
            end
            p = safe(p.GetParent,p)
            limit = limit + 1
        end
    end
    return found
end
local function updateHUD(dt, instant)
    if Q.PhotoActive and Q:PhotoActive() then return end
    if not db.enabled then restoreAll(); return end
    local dialog=dialogueActive()
    local full = emergency() or (uiBusy() and not dialog) or now() < revealUntil or shown(Q.panel)
    local effective=contextualView()
    if dialog then effective=dialogueOpacity end
    local found = collect()
    for f,key in pairs(found) do
        if key=="bars" and shown(f) and mouseOver(f) then barsHoverUntil=now()+hoverDelay; break end
    end
    for f,s in pairs(managed) do
        if not found[f] or effective[s.group] == 1 or blocked[f] then
            if restoreFrame(f,s) then managed[f] = nil end
        end
    end
    for f,key in pairs(found) do
        if effective[key] < 1 and not blocked[f] and type(f.SetAlpha) == "function" then
            local a = safe(f.GetAlpha,f)
            if type(a) == "number" then
                local s = managed[f]
                -- SetAlpha is visual only; do not alter secure Show/Hide,
                -- keybinds, mouse input, or attributes on action buttons.
                if not s and a > 0.01 and shown(f) and not full then
                    s = {base=a, last=a, group=key, hoverUntil=0}
                    managed[f] = s
                end
                if s then
                    if abs(a-s.last) > 0.025 then
                        -- A separate UI owns this alpha now; leave it alone for this session.
                        managed[f],blocked[f] = nil,true
                    else
                        if mouseOver(f) or (key == "chat" and chatActive()) then s.hoverUntil = now()+hoverDelay end
                        local reveal = full or now() < s.hoverUntil or (key=="bars" and now()<barsHoverUntil)
                        local wanted = s.base * (reveal and 1 or effective[key])
                        local nextAlpha = (instant or reveal or db.reduceMotion) and wanted or a+(wanted-a)*min(1,dt*8)
                        if abs(nextAlpha-wanted) < 0.008 then nextAlpha = wanted end
                        if abs(nextAlpha-a) > 0.002 then
                            local ok = pcall(f.SetAlpha,f,nextAlpha)
                            local observed = safe(f.GetAlpha,f)
                            if ok and type(observed) == "number" and abs(observed-nextAlpha) < 0.025 then
                                s.last = observed
                            elseif not full then
                                if restoreFrame(f,s) then managed[f] = nil end
                                blocked[f] = true
                            end
                        end
                    end
                end
            end
        end
    end
end
local function backupCamera()
    local current = getCVar(shoulderCVar)
    if tonumber(current) == nil then return false end
    if not db.cameraBackup then db.cameraBackup = {offset=tostring(current)} end
    return true
end
local function restoreCamera()
    cameraTarget, cameraState, cameraFailed = nil,nil,false
    if not db.cameraBackup then return true end
    if isCombat() then return false end
    local old = db.cameraBackup.offset
    if tonumber(old) == nil then db.cameraBackup=nil; return true end
    if setCVar(shoulderCVar, old) then db.cameraBackup=nil; return true end
    cameraFailed = true
    return false
end
local function cameraMode()
    if not db.enabled or not db.camera then return "off" end
    if emergency() and (db.centerCombat or not isCombat()) then return "center" end
    if safe(IsMounted) == true or safe(UnitOnTaxi, "player") == true or (db.contextual and safe(IsSwimming)==true) or uiBusy() then return "center" end
    return "shoulder"
end
local function updateCamera(instant,dt)
    if Q.PhotoActive and Q:PhotoActive() then return end
    if cameraConflict then return end
    if Q.edition=="Retail" and safe(InCombatLockdown)==nil then return end
    local mode = cameraMode()
    if mode == "off" then
        if db.cameraBackup and not isCombat() and not cameraFailed then restoreCamera() end
        return
    end
    if not backupCamera() then cameraFailed = true; return end
    local zoom = safe(GetCameraZoom)
    -- Fade the offset near first person, never force a zoom or move the character.
    local scale = type(zoom) == "number" and max(0,min(1,(zoom-1)/4)) or 1
    local effective=contextualView()
    local target = mode == "center" and 0 or effective.shoulder*scale
    target = math.floor(target*100+0.5)/100
    if mode == cameraState and cameraTarget and abs(cameraTarget-target) < 0.045 then return end
    local current = tonumber(getCVar(shoulderCVar))
    if current == nil then cameraFailed=true; return end
    if not instant and isCombat() and mode ~= "center" then return end
    -- Smooth only ordinary profile transitions. Safety centering/restoration is immediate.
    local desired=target
    local smooth=db.smoothCamera and not db.reduceMotion and not instant and not isCombat()
        and mode=="shoulder" and getCVar("CameraReduceUnexpectedMovement")~="1"
    if smooth and abs(current-target)>.025 then
        desired=current+(target-current)*min(1,(dt or .05)*6)
        if abs(desired-target)<.025 then desired=target end
    end
    if abs(current-desired) < .023 and abs(current-target)>.025 then desired=target end
    if abs(current-desired) < 0.023 or setCVar(shoulderCVar,desired) then
        cameraTarget,cameraState,cameraFailed = (abs(desired-target)<.025 and target or nil),mode,false
    else
        -- Avoid retrying every frame if the client blocks a write.
        cameraTarget,cameraState,cameraFailed = target,mode,true
    end
end
function Q:Changed()
    if not initialized then return end
    if Q.RestorePhotoCamera then Q:RestorePhotoCamera() end
    cameraState,cameraTarget,cameraFailed = nil,nil,false
    updateHUD(0,true)
    updateCamera(not db.smoothCamera or db.reduceMotion or cameraMode()~="shoulder" or not db.cameraBackup,.05)
    if Q.UpdateGraphics then Q:UpdateGraphics() end
    if Q.RefreshPanel then Q:RefreshPanel() end
    if Q.RefreshQuickBar then Q:RefreshQuickBar() end
    if Q.RefreshMinimap then Q:RefreshMinimap() end
end
function Q:Set(key,value)
    if not db or defaults[key] == nil then return end
    if key=="enabled" then
        if Q.PhotoActive and Q:PhotoActive() then Q:ExitPhoto(nil,true) end
        if Q.CloseActorStage then Q:CloseActorStage() end
    end
    if key == "shoulder" then value = number(value,defaults[key],-3,3)
    elseif groups[key] then value = number(value,defaults[key],key=="bars" and 0 or 0.1,1)
    elseif type(defaults[key]) == "boolean" then value = value == true end
    db[key]=value
    if key ~= "enabled" and key ~= "camera" and key ~= "centerCombat" and key ~= "quickbar" and key ~= "graphics" and key ~= "minimapButton" and key ~= "contextual" and key ~= "dialogueFocus" and key ~= "zoneTitles" and key ~= "reduceMotion" and key ~= "smoothCamera" and key ~= "travelView" and key ~= "highContrast" then db.preset="Custom" end
    self:Changed()
end
function Q:Mode()
    if not db then return nil end
    return db.enabled and db.preset or "Default"
end
function Q:Preset(name)
    if not db then return end
    if Q.CloseActorStage then Q:CloseActorStage() end
    if Q.PhotoActive and Q:PhotoActive() then Q:ExitPhoto(nil,true) end
    if name == "Default" then
        revealUntil=0
        self:Set("enabled",false)
        return
    end
    if not presets[name] then return end
    for k,v in pairs(presets[name]) do db[k]=v end
    db.preset,db.enabled=name,true
    revealUntil=0
    self:Changed()
end
function Q:Toggle()
    if not initialized then return end
    self:Set("enabled",not db.enabled)
    self:Print(db.enabled and "Immersion enabled." or "Immersion disabled. Original HUD and camera restored when permitted.")
end
function Q:Reveal()
    revealUntil=now()+12
    updateHUD(0,true)
    self:Print("Full HUD for 12 seconds.")
end
function Q:Status()
    if not db.enabled then
        if db.cameraBackup and isCombat() then return "Default selected. Camera restores after combat." end
        if db.cameraBackup and not cameraConflict then return "Default selected. Camera restoration pending; try /qh off again." end
        return "Default view. Immersion disabled."
    end
    if cameraConflict then return "Camera conflict: disable other camera addon and reload." end
    if getCVar(shoulderCVar)==nil then return "Shoulder camera not exposed by this client." end
    if cameraFailed then return "Camera update unavailable or blocked; try outside combat." end
    if getCVar("CameraKeepCharacterCentered")=="1" or getCVar("CameraReduceUnexpectedMovement")=="1" then
        return "Camera accessibility settings may override shoulder offset."
    end
    return db.enabled and (db.camera and "Camera and HUD active." or "HUD active; camera unchanged.") or "Immersion disabled."
end
function Q:DB() return db end
function Q:PhotoCameraAllowed() return not cameraConflict end
function Q:RestoreHUDForPhoto() restoreAll() end
function Q:Reset()
    for k,v in pairs(defaults) do db[k]=v end
    for f in pairs(blocked) do blocked[f]=nil end
    self:Changed()
end
local function slash(msg)
    if not initialized then return end
    msg=(msg or ""):match("^%s*(.-)%s*$"):lower()
    if msg=="on" then Q:Set("enabled",true)
    elseif msg=="off" or msg=="default" then Q:Preset("Default")
    elseif msg=="toggle" then Q:Toggle()
    elseif msg=="reveal" then Q:Reveal()
    elseif msg=="left" then Q:Set("shoulder",-max(0.8,abs(db.shoulder)))
    elseif msg=="right" then Q:Set("shoulder",max(0.8,abs(db.shoulder)))
    elseif msg=="center" then Q:Set("shoulder",0)
    elseif msg=="context on" then Q:Set("contextual",true)
    elseif msg=="context off" then Q:Set("contextual",false)
    elseif msg=="dialogue" then Q:Set("dialogueFocus",not db.dialogueFocus)
    elseif msg=="zonetitles" then Q:Set("zoneTitles",not db.zoneTitles)
    elseif msg=="motion" then Q:Set("reduceMotion",not db.reduceMotion)
    elseif msg=="smoothcam" then Q:Set("smoothCamera",not db.smoothCamera)
    elseif msg=="travel" then Q:Set("travelView",not db.travelView)
    elseif msg=="contrast" then Q:Set("highContrast",not db.highContrast)
    elseif msg=="cycle" then Q:CycleMode()
    elseif msg=="capture" then Q:Capture()
    elseif msg=="status" then Q:Print(Q:Status().." Context: "..Q:ContextLabel())
    elseif msg=="bars hide" then Q:Set("bars",0)
    elseif msg=="bars show" then Q:Set("bars",1)
    elseif msg=="graphics" then Q:Set("graphics",not db.graphics)
    elseif msg=="graphics on" then Q:Set("graphics",true)
    elseif msg=="graphics off" then Q:Set("graphics",false)
    elseif msg=="graphics status" and Q.GraphicsStatus then Q:Print(Q:GraphicsStatus())
    elseif msg=="stage" and Q.ToggleActorStage then Q:ToggleActorStage()
    elseif msg=="photo" and Q.TogglePhoto then Q:TogglePhoto()
    elseif msg=="photo exit" and Q.ExitPhoto then Q:ExitPhoto()
    elseif msg=="minimap" then Q:Set("minimapButton",not db.minimapButton)
    elseif msg=="minimapreset" and Q.ResetMinimapPosition then Q:ResetMinimapPosition()
    elseif msg=="bar" then Q:Set("quickbar",not db.quickbar)
    elseif msg=="barreset" and Q.ResetQuickBarPosition then Q:ResetQuickBarPosition()
    elseif msg=="explore" or msg=="roleplay" or msg=="adventure" then
        Q:Preset(msg:sub(1,1):upper()..msg:sub(2))
    elseif msg=="help" then
        Q:Print("/qh opens settings. on, off, toggle, reveal, left, right, center, explore, roleplay, adventure, default, bars hide/show, graphics on/off/status, minimap, minimapreset, bar, barreset, photo, stage, context on/off, dialogue, zonetitles, motion, smoothcam, travel, contrast, cycle, capture, status.")
    elseif Q.OpenPanel then Q:OpenPanel() end
end
SLASH_QUIETHORIZON1="/qh"
SLASH_QUIETHORIZON2="/quiethorizon"
SlashCmdList.QUIETHORIZON=slash
G.BINDING_HEADER_QUIETHORIZON="Quiet Horizon"
G.BINDING_NAME_QUIETHORIZON_TOGGLE="Toggle immersion"
G.BINDING_NAME_QUIETHORIZON_REVEAL="Reveal full HUD"
G.BINDING_NAME_QUIETHORIZON_PHOTO="Toggle photo studio"
G.BINDING_NAME_QUIETHORIZON_STAGE="Toggle actor stage"
G.BINDING_NAME_QUIETHORIZON_CYCLE="Cycle view modes"
G.BINDING_NAME_QUIETHORIZON_CAPTURE="Capture clean screenshot"
G.QuietHorizon_Toggle=function() Q:Toggle() end
G.QuietHorizon_Reveal=function() Q:Reveal() end
G.QuietHorizon_Photo=function() if Q.TogglePhoto then Q:TogglePhoto() end end
G.QuietHorizon_Stage=function() if Q.ToggleActorStage then Q:ToggleActorStage() end end
function Q:CycleMode()
    local order={Explore="Roleplay",Roleplay="Adventure",Adventure="Default",Default="Explore",Custom="Explore"}
    self:Preset(order[self:Mode()] or "Explore")
end
function Q:Capture()
    if self.PhotoActive and self:PhotoActive() then self:CapturePhoto()
    elseif self.StageActive and self:StageActive() then self:CaptureStage()
    else self:Print("Open Photo Studio or Actor Stage before capture.") end
end
G.QuietHorizon_Cycle=function() Q:CycleMode() end
G.QuietHorizon_Capture=function() Q:Capture() end

local function login()
    if initialized then return end
    if type(QuietHorizonDB)~="table" then QuietHorizonDB={} end
    db=QuietHorizonDB
    for k,v in pairs(defaults) do
        if type(db[k])~=type(v) then db[k]=v end
        if groups[k] then db[k]=number(db[k],v,k=="bars" and 0 or 0.1,1) end
    end
    db.shoulder=number(db.shoulder,defaults.shoulder,-3,3)
    if type(db.cameraBackup)~="table" or tonumber(db.cameraBackup.offset)==nil then db.cameraBackup=nil end
    local function loaded(name)
        return safe(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded,name)==true
    end
    cameraConflict=loaded("DynamicCam") or loaded("ForeverCam") or loaded("ControllerCam")
    initialized=true
    Q:Changed()
    if not db.welcome then
        Q:Print("Welcome. Click the minimap icon or type /qh to open settings.")
        db.welcome=true
    end
end
local events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_LOGOUT","ADDON_LOADED"}) do
    pcall(events.RegisterEvent,events,e)
end
events:SetScript("OnEvent",function(_,e,arg)
    if e=="PLAYER_LOGIN" then login(); return end
    if not initialized then return end
    if e=="ADDON_LOADED" then
        if arg=="DynamicCam" or arg=="ForeverCam" or arg=="ControllerCam" then
            -- Do not overwrite another camera addon once it takes ownership.
            cameraConflict=true
        end
        return
    end
    if e=="PLAYER_LOGOUT" then
        if Q.PhotoActive and Q:PhotoActive() then Q:ExitPhoto(nil,true) end
        restoreAll()
        if not cameraConflict then restoreCamera() end
        if Q.UpdateGraphics then Q:UpdateGraphics(true) end
        return
    end
    if e=="PLAYER_REGEN_DISABLED" then combatOverride=true
    elseif e=="PLAYER_REGEN_ENABLED" then combatOverride=false end
    if (e=="PLAYER_REGEN_DISABLED" or e=="PLAYER_ENTERING_WORLD") and Q.PhotoActive and Q:PhotoActive() then
        Q:ExitPhoto(e=="PLAYER_REGEN_DISABLED" and "Combat started." or "World changed.",true)
    end
    Q:Changed()
end)
events:SetScript("OnUpdate",function(_,dt)
    if not initialized then return end
    elapsed=elapsed+dt; cameraDelay=cameraDelay+dt
    if elapsed>=0.09 then
        local slice=elapsed; elapsed=0
        if db.enabled or next(managed) then updateHUD(slice,false) end
    end
    if cameraDelay>=(db.smoothCamera and not db.reduceMotion and .05 or .18) then
        local step=cameraDelay;cameraDelay=0
        if db.enabled or db.cameraBackup then updateCamera(false,step) end
    end
end)
