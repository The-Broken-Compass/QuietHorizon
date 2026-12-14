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
    preset = "Explore", quickbar = true,
    quickbarMode="Compact", quickbarSize=1, quickbarOpacity=.85, quickbarLocked=false, quickbarVertical=false, quickbarCombat=false, graphics = false, minimapButton = true,
    contextual = false, dialogueFocus = false, zoneTitles = false, reduceMotion = false,
    smoothCamera = false, travelView = false, highContrast = false,
    playerHidden = false, playerScale = 1, gameplayEffects = false,
    smartHUD = false, smartDuration = 6, target = 1, party = 1, auras = 1,
    gameplayDim=0, gameplayLift=0, gameplayTint = "Natural", gameplayStrength = .08, gameplayVignette = .18, gameplayBars = 0,
}
local presets = {
    Explore = { shoulder = 1.25, tracker = 0.13, map = 0.70, utility = 0.28, chat = 1, bars = 0.18 },
    Roleplay = { shoulder = 1.65, tracker = 0.10, map = 0.45, utility = 0.18, chat = 1, bars = 0 },
    Adventure = { shoulder = 0.85, tracker = 0.55, map = 1, utility = 0.60, chat = 1, bars = 1 },
}
Q.presets, Q.defaults = presets, defaults
local groups = {
    tracker = {"ObjectiveTrackerFrame", "QuestWatchFrame"},
    target = {"TargetFrame", "FocusFrame"},
    party = {"PartyFrame", "CompactPartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4"},
    auras = {"BuffFrame", "DebuffFrame"},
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
local nativeMapHidden = {}
local playerScaleState, playerScaleBlocked
local layoutOwned,layoutBlocked={},{}
local db, initialized, revealUntil, elapsed = nil, false, 0, 0
local shoulderCVar = "test_cameraOverShoulder"
local cameraState, cameraTarget, cameraFailed = nil, nil, false
local cameraConflict, combatOverride = false, false
local cameraDelay, hoverDelay = 0, 1.1
local barsHoverUntil = 0
local smartUntil = {}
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
-- Event-only reveal windows. Never inspect chat contents, health values or aura payloads.
function Q:SmartReveal(group)
    if not db or not db.enabled or not db.smartHUD then return end
    smartUntil[group]=now()+db.smartDuration
end
function Q:SmartRevealed(group)
    return db and db.smartHUD and now()<(smartUntil[group] or 0) or false
end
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
    if Q.RoleplayView then local v,n=Q:RoleplayView();if v then return v,n end end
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
    if not (Q.RoleplayActive and Q:RoleplayActive()) and dialogueActive() then return "Dialogue focus" end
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
-- The native minimap renderer can draw arrows, blips and quest blobs even
-- when its frame (or UIParent) has zero alpha. Suppress visibility instead.
-- Only restore frames we actually hid; never force-show a pre-hidden map.
local function canChangeMapVisibility(f)
    return not isCombat() or safe(f.IsProtected,f)==false
end
function Q:SetNativeMapHidden(hide)
    local complete=true
    if hide then
        -- Both are needed: some layouts reparent the native Minimap.
        for _,f in ipairs({G.Minimap or false,G.MinimapCluster or false}) do
            if f then
                local visible=safe(f.IsShown,f)
                if visible==true then
                    if canChangeMapVisibility(f) and type(f.Hide)=="function" then
                        local ok=pcall(f.Hide,f)
                        if safe(f.IsShown,f)==false then nativeMapHidden[f]=true
                        else complete=false end
                        if not ok then complete=false end
                    else complete=false end
                elseif visible~=false then complete=false end
            end
        end
    else
        for f in pairs(nativeMapHidden) do
            local visible=safe(f.IsShown,f)
            if visible==true then nativeMapHidden[f]=nil
            elseif visible==false and canChangeMapVisibility(f) and type(f.Show)=="function" then
                pcall(f.Show,f)
                if safe(f.IsShown,f)==true then nativeMapHidden[f]=nil else complete=false end
            else complete=false end
        end
    end
    return complete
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
-- Scale the native player frame relative to its original scale. Do not change
-- protected geometry during combat, or fight an external frame owner.
local function updatePlayerScale(full)
    local f=G.PlayerFrame
    if not f or playerScaleBlocked==f then return end
    if not playerScaleState and (not db.enabled or full or db.playerScale==1) then return end
    for _,name in ipairs({"ElvUI","ShadowedUnitFrames","PitBull4","ZPerl"}) do
        if safe(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded,name)==true then playerScaleState=nil;playerScaleBlocked=f;return end
    end
    local s=playerScaleState
    if s and s.frame~=f then playerScaleState=nil;s=nil end
    local scale=safe(f.GetScale,f)
    if type(scale)~="number" or scale<=0 then return end
    if s and abs(scale-s.last)>.005 then playerScaleState=nil;playerScaleBlocked=f;return end
    local factor=(db.enabled and not full) and db.playerScale or 1
    if not s and factor==1 then return end
    if isCombat() or shown(G.EditModeManagerFrame) or type(f.SetScale)~="function" then return end
    if not s then s={frame=f,base=scale,last=scale};playerScaleState=s end
    local wanted=s.base*factor
    if abs(scale-wanted)>.005 then
        local ok=pcall(f.SetScale,f,wanted)
        local observed=safe(f.GetScale,f)
        if not ok or type(observed)~="number" or abs(observed-wanted)>.005 then return end
        s.last=observed
    end
    if factor==1 then playerScaleState=nil end
end
-- Opt-in, relative HUD layouts. Only single UIParent anchors on unprotected
-- native frames are eligible; never take ownership of another addon's layout.
local layoutNames={tracker={"ObjectiveTrackerFrame","QuestWatchFrame"},target={"TargetFrame"},map={"MinimapCluster"},player={"PlayerFrame"}}
local layoutConflicts={tracker={"ElvUI","KalielsTracker","!KalielsTracker","Questie"},target={"ElvUI","ShadowedUnitFrames","PitBull4","ZPerl"},player={"ElvUI","ShadowedUnitFrames","PitBull4","ZPerl"},map={"ElvUI","SexyMap","Chinchilla","BasicMinimap"}}
local function layoutFrame(key)
    for _,name in ipairs(layoutNames[key] or {}) do if G[name] then return G[name] end end
end
local function layoutConflict(key)
    for _,name in ipairs(layoutConflicts[key] or {}) do
        if safe(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded,name)==true then return true end
    end
    return false
end
local function layoutRead(f)
    if not f or safe(f.GetNumPoints,f)~=1 or type(f.GetPoint)~="function" then return end
    local ok,a,b,c,x,y=pcall(f.GetPoint,f,1)
    if not ok or not Q.safe(a) or not Q.safe(b) or not Q.safe(c) or not Q.safe(x) or not Q.safe(y) then return end
    local scale=safe(f.GetScale,f)
    if type(a)~="string" or b~=G.UIParent or type(c)~="string" or type(x)~="number" or type(y)~="number" or type(scale)~="number" or scale<=0 then return end
    return {a=a,b=b,c=c,x=x,y=y,scale=scale}
end
local function layoutSame(a,b,ignoreScale)
    return a and b and a.a==b.a and a.b==b.b and a.c==b.c and abs(a.x-b.x)<.05 and abs(a.y-b.y)<.05 and (ignoreScale or abs(a.scale-b.scale)<.005)
end
local function layoutWritable(f)
    return f and not emergency() and not shown(G.EditModeManagerFrame) and safe(f.IsProtected,f)==false and (not f.IsForbidden or safe(f.IsForbidden,f)==false) and type(f.ClearAllPoints)=="function" and type(f.SetPoint)=="function" and type(f.SetScale)=="function"
end
local function layoutWrite(f,want,ignoreScale,previous)
    if not layoutWritable(f) then return false end
    local function apply(v)
        if not ignoreScale then f:SetScale(v.scale) end
        f:ClearAllPoints();f:SetPoint(v.a,v.b,v.c,v.x,v.y)
    end
    local ok=pcall(apply,want)
    if ok and layoutSame(layoutRead(f),want,ignoreScale) then return true end
    -- Best-effort rollback when a supported client refuses an adjustment.
    if previous then pcall(apply,previous) end
    return false
end
local function layoutSettings(key)
    if type(db.hudLayouts)~="table" then db.hudLayouts={} end
    local v=db.hudLayouts[key]
    if type(v)~="table" then return {scale=1,x=0,y=0} end
    return {scale=key=="player" and 1 or number(v.scale,1,.75,1.25),x=number(v.x,0,-240,240),y=number(v.y,0,-240,240)}
end
local function updateLayouts(full)
    if not db or ((type(db.hudLayouts)~="table" or not next(db.hudLayouts)) and not next(layoutOwned)) then return end
    -- No geometry reads/writes while restricted; restoration remains pending.
    if emergency() or shown(G.EditModeManagerFrame) then return end
    for key in pairs(layoutNames) do
        local f=layoutFrame(key);local s=layoutOwned[key];local ignoreScale=key=="player"
        local v=layoutSettings(key);local configured=v.scale~=1 or v.x~=0 or v.y~=0
        local conflict=(s~=nil or configured) and layoutConflict(key) or false
        local desired=db.enabled and not full and not conflict and (v.scale~=1 or v.x~=0 or v.y~=0)
        if s and s.frame~=f then layoutOwned[key]=nil;s=nil end
        local current=(s or desired) and layoutRead(f) or nil
        if s and (conflict or (current and not layoutSame(current,s.last,ignoreScale))) then
            -- External edit wins; never restore stale anchors over another UI.
            layoutOwned[key]=nil;layoutBlocked[key]=f;s=nil
        end
        if f and current and layoutWritable(f) and layoutBlocked[key]~=f then
            if s and not desired then
                if layoutWrite(f,s.base,ignoreScale,s.last) then layoutOwned[key]=nil end
            elseif desired then
                local base=s and s.base or layoutRead(f)
                if base then
                    local want={a=base.a,b=base.b,c=base.c,x=base.x+v.x,y=base.y+v.y,scale=base.scale*v.scale}
                    if layoutSame(current,want,ignoreScale) or layoutWrite(f,want,ignoreScale,current) then
                        layoutOwned[key]={frame=f,base=base,last=layoutRead(f)}
                    else layoutBlocked[key]=f;layoutOwned[key]=nil end
                end
            end
        end
    end
end
function Q:HUDLayout(key)
    if not db or not layoutNames[key] then return end
    local f=layoutFrame(key);local v=layoutSettings(key)
    local status=not f and "Frame unavailable" or layoutConflict(key) and "Other UI addon detected" or layoutBlocked[key]==f and "External change; reload to retry" or not layoutRead(f) and "Unsupported anchor" or not layoutWritable(f) and "Protected or unsafe" or "Supported outside combat"
    return v,status
end
function Q:SetHUDLayout(key,scale,x,y)
    if not db or not layoutNames[key] then return false end
    local f=layoutFrame(key)
    if not layoutWritable(f) or not layoutRead(f) or layoutConflict(key) or layoutBlocked[key]==f then return false end
    layoutSettings(key)
    db.hudLayouts[key]={scale=key=="player" and 1 or number(scale,1,.75,1.25),x=number(x,0,-240,240),y=number(y,0,-240,240)}
    self:Changed();return true
end
function Q:ResetHUDLayout(key)
    if not db then return end
    layoutSettings("player")
    if key and layoutNames[key] then db.hudLayouts[key]=nil else db.hudLayouts={} end
    self:Changed()
end
local function updateHUD(dt, instant)
    if Q.PhotoActive and Q:PhotoActive() then updateLayouts(true);Q:SetNativeMapHidden(true); return end
    local rp=Q.RoleplayActive and Q:RoleplayActive()
    local rpPanel=Q.RoleplayControlShown and Q:RoleplayControlShown()
    local suppress=emergency() or uiBusy() or now()<revealUntil or rpPanel or (rp and shown(Q.panel) and not Q.panel.qhCompact)
    if Q.RefreshGameplayOverlay then Q:RefreshGameplayOverlay(suppress,instant) end
    if not db.enabled then Q:SetNativeMapHidden(false); restoreAll(); updatePlayerScale(true);updateLayouts(true); return end
    local dialog=not rp and dialogueActive()
    local full = emergency() or (uiBusy() and not dialog) or now() < revealUntil or (shown(Q.panel) and not Q.panel.qhCompact) or rpPanel
    updatePlayerScale(full or rp)
    updateLayouts(full or rp)
    local effective=contextualView()
    if dialog then effective=dialogueOpacity end
    local hideNativeMap=effective.map==0 and not full
    if not hideNativeMap then Q:SetNativeMapHidden(false) end
    local found = collect()
    -- Player frame alpha is visual only; its native unit click behavior is not changed.
    if G.PlayerFrame then found[G.PlayerFrame]="player" end
    local function opacity(key)
        if rp and (key=="player" or key=="target" or key=="party" or key=="auras") then return 1 end
        if key=="player" then return db.playerHidden and 0 or 1 end
        if key=="target" or key=="party" or key=="auras" then return db[key] or 1 end
        return effective[key] or 1
    end
    for f,key in pairs(found) do
        if key=="bars" and shown(f) and mouseOver(f) then barsHoverUntil=now()+hoverDelay; break end
    end
    for f,s in pairs(managed) do
        if not found[f] or opacity(s.group) == 1 or blocked[f] then
            if restoreFrame(f,s) then managed[f] = nil end
        end
    end
    for f,key in pairs(found) do
        if opacity(key) < 1 and not blocked[f] and type(f.SetAlpha) == "function" then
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
                        if (key~="player" and mouseOver(f)) or (key == "chat" and chatActive()) then s.hoverUntil = now()+hoverDelay end
                        local reveal = full or Q:SmartRevealed(key) or now() < s.hoverUntil or (key=="bars" and now()<barsHoverUntil)
                        local wanted = s.base * (reveal and 1 or opacity(key))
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
    if hideNativeMap then Q:SetNativeMapHidden(true) end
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
    if emergency() and (db.centerCombat or not isCombat() or (Q.RoleplayActive and Q:RoleplayActive()) or (Q.SceneShoulder and Q:SceneShoulder())) then return "center" end
    if Q.SceneShoulder and Q:SceneShoulder() and now()<revealUntil then return "center" end
    if Q.RoleplayActive and Q:RoleplayActive() and (now()<revealUntil or (Q.RoleplayControlShown and Q:RoleplayControlShown())) then return "center" end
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
    local sceneShoulder=Q.SceneShoulder and Q:SceneShoulder()
    local target = mode == "center" and 0 or (sceneShoulder or effective.shoulder)*scale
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
    if key:match("^quickbar") then
        if key=="quickbarMode" then
            if value~="Full" and value~="Compact" and value~="Single" then return end
        elseif key=="quickbarSize" then value=number(value,1,.75,1.5)
        elseif key=="quickbarOpacity" then value=number(value,.85,.35,1)
        else value=value==true end
        db[key]=value
        if Q.RefreshPanel then Q:RefreshPanel() end
        if Q.RefreshQuickBar then Q:RefreshQuickBar() end
        if Q.RefreshQuickBarSettings then Q:RefreshQuickBarSettings() end
        return
    end
    if key=="enabled" then
        if not value and Q.StopSceneAtmosphere then Q:StopSceneAtmosphere(true) end
        if not value and Q.RoleplayStop then Q:RoleplayStop(true) end
        if Q.PhotoActive and Q:PhotoActive() then Q:ExitPhoto(nil,true) end
        if Q.CloseActorStage then Q:CloseActorStage() end
    end
    if key == "shoulder" then value = number(value,defaults[key],-3,3)
    elseif groups[key] then value = number(value,defaults[key],(key=="bars" or key=="map" or key=="target" or key=="party" or key=="auras") and 0 or 0.1,1)
    elseif key=="smartDuration" then value=number(value,6,2,20)
    elseif key=="playerScale" then value=number(value,1,.5,1.5)
    elseif key=="gameplayDim" then value=number(value,0,0,.45)
    elseif key=="gameplayLift" then value=number(value,0,0,.30)
    elseif key=="gameplayStrength" then value=number(value,.08,0,.25)
    elseif key=="gameplayVignette" then value=number(value,.18,0,1)
    elseif key=="gameplayBars" then value=number(value,0,0,.2)
    elseif key=="gameplayTint" then
        if not (Q.ValidGameplayTint and Q:ValidGameplayTint(value)) then return end
    elseif type(defaults[key]) == "boolean" then value = value == true end
    db[key]=value
    if key~="smartHUD" and key~="smartDuration" and key~="target" and key~="party" and key~="auras" and not key:match("^gameplay") and key~="playerHidden" and key~="playerScale" and key ~= "enabled" and key ~= "camera" and key ~= "centerCombat" and key ~= "quickbar" and key ~= "graphics" and key ~= "minimapButton" and key ~= "contextual" and key ~= "dialogueFocus" and key ~= "zoneTitles" and key ~= "reduceMotion" and key ~= "smoothCamera" and key ~= "travelView" and key ~= "highContrast" then db.preset="Custom" end
    self:Changed()
end
function Q:Mode()
    if not db then return nil end
    return db.enabled and db.preset or "Default"
end
function Q:Preset(name)
    if not db then return end
    if Q.StopSceneAtmosphere then Q:StopSceneAtmosphere(true) end
    if Q.RoleplayStop then Q:RoleplayStop(true) end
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
function Q:RestoreHUDForPhoto() restoreAll();updatePlayerScale(true);updateLayouts(true) end
function Q:Reset()
    if Q.StopSceneAtmosphere then Q:StopSceneAtmosphere(true) end
    if Q.RoleplayStop then Q:RoleplayStop(true) end
    db.rpModeOptions=nil
    db.hudLayouts={}
    for k,v in pairs(defaults) do db[k]=v end
    for f in pairs(blocked) do blocked[f]=nil end
    playerScaleBlocked=nil
    self:Changed()
    if Q.RefreshQuickBarSettings then Q:RefreshQuickBarSettings() end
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
    elseif msg=="map hide" then Q:Set("map",0)
    elseif msg=="map show" then Q:Set("map",1)
    elseif msg=="player hide" then Q:Set("playerHidden",true)
    elseif msg=="player show" then Q:Set("playerHidden",false)
    elseif msg:match("^player scale %d+%.?%d*$") then Q:Set("playerScale",tonumber(msg:match("[%d.]+$"))/100)
    elseif msg=="smart on" then Q:Set("smartHUD",true)
    elseif msg=="smart off" then Q:Set("smartHUD",false)
    elseif msg=="effects on" then Q:Set("gameplayEffects",true)
    elseif msg=="effects off" then Q:Set("gameplayEffects",false)
    elseif msg=="graphics" then Q:Set("graphics",not db.graphics)
    elseif msg=="graphics on" then Q:Set("graphics",true)
    elseif msg=="graphics off" then Q:Set("graphics",false)
    elseif msg=="graphics status" and Q.GraphicsStatus then Q:Print(Q:GraphicsStatus())
    elseif msg=="rp" and Q.OpenRoleplayMode then Q:OpenRoleplayMode()
    elseif (msg=="rp on" or msg=="rp auto" or msg=="rp off") and Q.SetRoleplayMode then
        local ok,text=Q:SetRoleplayMode(msg=="rp on" and "manual" or msg=="rp auto" and "auto" or "off");Q:Print(text)
    elseif msg=="scene" and Q.OpenSceneDirector then Q:OpenSceneDirector()
    elseif msg=="scene restore" and Q.StopSceneAtmosphere then Q:StopSceneAtmosphere();Q:Print("Personal view restored.")
    elseif msg=="card diagnostics" and Q.Card then Q:Print(Q.Card.net.diagnostics())
    elseif msg=="card blacklist" and Q.OpenCardBlacklist then Q:OpenCardBlacklist()
    elseif msg=="exchange" and Q.OpenCharacterExchange then Q:OpenCharacterExchange()
    elseif msg=="card" and Q.OpenRoleplayCard then Q:OpenRoleplayCard()
    elseif msg=="inspect" and Q.InspectRoleplayCard then Q:InspectRoleplayCard("target")
    elseif msg=="card unpublish" and Q.Card then Q.Card.unpublish();Q.Card.net.cancel();Q:Print("Roleplay Card unpublished.")
    elseif msg=="stage" and Q.ToggleActorStage then Q:ToggleActorStage()
    elseif msg=="photo" and Q.TogglePhoto then Q:TogglePhoto()
    elseif msg=="photo exit" and Q.ExitPhoto then Q:ExitPhoto()
    elseif msg=="photo undo" and Q.PhotoHistory then Q:PhotoHistory("undo")
    elseif msg=="photo redo" and Q.PhotoHistory then Q:PhotoHistory("redo")
    elseif msg=="layout" and Q.OpenHUDLayout then Q:OpenHUDLayout()
    elseif msg=="layout reset" then Q:ResetHUDLayout()
    elseif msg=="minimap" then Q:Set("minimapButton",not db.minimapButton)
    elseif msg=="minimapreset" and Q.ResetMinimapPosition then Q:ResetMinimapPosition()
    elseif msg=="bar" then Q:Set("quickbar",not db.quickbar)
    elseif msg=="bar settings" and Q.OpenQuickBarSettings then Q:OpenQuickBarSettings()
    elseif msg=="bar hidden" then Q:Set("quickbar",false)
    elseif msg=="bar full" or msg=="bar compact" or msg=="bar single" then Q:Set("quickbarMode",msg:sub(5,5):upper()..msg:sub(6));Q:Set("quickbar",true)
    elseif msg=="barreset" and Q.ResetQuickBarPosition then Q:ResetQuickBarPosition()
    elseif msg=="explore" or msg=="roleplay" or msg=="adventure" then
        Q:Preset(msg:sub(1,1):upper()..msg:sub(2))
    elseif msg=="help" then
        Q:Print("/qh opens settings. on, off, toggle, reveal, left, right, center, explore, roleplay, adventure, default, bars hide/show, map hide/show, player hide/show, player scale 50-150, effects on/off, smart on/off, graphics on/off/status, minimap, minimapreset, bar, bar settings, bar full/compact/single/hidden, barreset, photo, stage, context on/off, dialogue, zonetitles, motion, smoothcam, travel, contrast, cycle, capture, card, exchange, inspect, card unpublish, rp, rp on/auto/off, scene, scene restore, photo undo/redo, layout, layout reset, status.")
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
G.BINDING_NAME_QUIETHORIZON_RP="Open Roleplay session controls"
G.QuietHorizon_RoleplayMode=function() if Q.OpenRoleplayMode then Q:OpenRoleplayMode() end end
G.BINDING_NAME_QUIETHORIZON_DEFAULT="Emergency restore normal HUD"
G.BINDING_NAME_QUIETHORIZON_EXPLORE="Select Explore view"
G.BINDING_NAME_QUIETHORIZON_ROLEPLAY="Select Roleplay view"
G.BINDING_NAME_QUIETHORIZON_ADVENTURE="Select Adventure view"
G.BINDING_NAME_QUIETHORIZON_BAR="Show or hide quick bar"
G.QuietHorizon_Explore=function() Q:Preset("Explore") end
G.QuietHorizon_Roleplay=function() Q:Preset("Roleplay") end
G.QuietHorizon_Adventure=function() Q:Preset("Adventure") end
G.QuietHorizon_Bar=function() if db then Q:Set("quickbar",not db.quickbar) end end
G.QuietHorizon_Default=function() Q:Preset("Default") end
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
function Q:CycleFilm()
    if self.PhotoActive and self:PhotoActive() then if self.CyclePhotoFilm then self:CyclePhotoFilm() end
    elseif self:DB() and self.NextGameplayTint then self:Set("gameplayEffects",true);self:Set("gameplayTint",self:NextGameplayTint()) end
end
local extraBindings={CARD={"Open Roleplay Card",function() if Q.OpenRoleplayCard then Q:OpenRoleplayCard() end end},INSPECT={"Inspect target Roleplay Card",function() if Q.InspectRoleplayCard then Q:InspectRoleplayCard("target") end end},FILM={"Cycle film treatment",function() Q:CycleFilm() end},UNDO={"Undo photo composition",function() if Q.PhotoHistory then Q:PhotoHistory("undo") end end},REDO={"Redo photo composition",function() if Q.PhotoHistory then Q:PhotoHistory("redo") end end}}
for key,entry in pairs(extraBindings) do G["BINDING_NAME_QUIETHORIZON_"..key]=entry[1];G["QuietHorizon_"..key]=entry[2] end

local function login()
    if initialized then return end
    if type(QuietHorizonDB)~="table" then QuietHorizonDB={} end
    db=QuietHorizonDB
    for k,v in pairs(defaults) do
        if type(db[k])~=type(v) then db[k]=v end
        if groups[k] then db[k]=number(db[k],v,(k=="bars" or k=="map" or k=="target" or k=="party" or k=="auras") and 0 or 0.1,1) end
    end
    if db.quickbarMode~="Full" and db.quickbarMode~="Compact" and db.quickbarMode~="Single" then db.quickbarMode="Compact" end
    db.quickbarSize=number(db.quickbarSize,1,.75,1.5)
    db.quickbarOpacity=number(db.quickbarOpacity,.85,.35,1)
    db.smartDuration=number(db.smartDuration,6,2,20)
    db.shoulder=number(db.shoulder,defaults.shoulder,-3,3)
    db.playerScale=number(db.playerScale,1,.5,1.5)
    db.gameplayDim=number(db.gameplayDim,0,0,.45)
    db.gameplayLift=number(db.gameplayLift,0,0,.30)
    db.gameplayStrength=number(db.gameplayStrength,.08,0,.25)
    db.gameplayVignette=number(db.gameplayVignette,.18,0,1)
    db.gameplayBars=number(db.gameplayBars,0,0,.2)
    if Q.ValidGameplayTint and not Q:ValidGameplayTint(db.gameplayTint) then db.gameplayTint="Natural" end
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
local eventGroups={PLAYER_TARGET_CHANGED="target",PLAYER_FOCUS_CHANGED="target",QUEST_ACCEPTED="tracker",QUEST_TURNED_IN="tracker",QUEST_LOG_UPDATE="tracker",PLAYER_XP_UPDATE="bars",PLAYER_LEVEL_UP="bars",PLAYER_EQUIPMENT_CHANGED="player",BAG_UPDATE_DELAYED="utility",UPDATE_PENDING_MAIL="map",CHAT_MSG_SAY="chat",CHAT_MSG_WHISPER="chat",CHAT_MSG_PARTY="chat",CHAT_MSG_PARTY_LEADER="chat",CHAT_MSG_RAID="chat",CHAT_MSG_RAID_LEADER="chat",CHAT_MSG_GUILD="chat",CHAT_MSG_EMOTE="chat",CHAT_MSG_TEXT_EMOTE="chat"}
local function smartEvent(event,unit)
    if not db or not db.smartHUD then return end
    local group=eventGroups[event]
    if group then Q:SmartReveal(group);return end
    if event=="GROUP_ROSTER_UPDATE" then Q:SmartReveal("party");return end
    if not Q.safe(unit) or type(unit)~="string" then return end
    if event=="UNIT_AURA" and unit=="player" then Q:SmartReveal("auras")
    elseif event=="UNIT_HEALTH" then
        if unit=="player" then Q:SmartReveal("player")
        elseif unit:match("^party%d+$") then Q:SmartReveal("party")
        elseif unit=="target" or unit=="focus" then Q:SmartReveal("target") end
    end
end
local events=CreateFrame("Frame")
for e in pairs(eventGroups) do pcall(events.RegisterEvent,events,e) end
for _,e in ipairs({"UNIT_HEALTH","UNIT_AURA","GROUP_ROSTER_UPDATE"}) do pcall(events.RegisterEvent,events,e) end
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_LOGOUT","ADDON_LOADED"}) do
    pcall(events.RegisterEvent,events,e)
end
events:SetScript("OnEvent",function(_,e,arg)
    if e=="PLAYER_LOGIN" then login(); return end
    if not initialized then return end
    if eventGroups[e] or e=="UNIT_HEALTH" or e=="UNIT_AURA" or e=="GROUP_ROSTER_UPDATE" then smartEvent(e,arg);return end
    if e=="ADDON_LOADED" then
        if arg=="DynamicCam" or arg=="ForeverCam" or arg=="ControllerCam" then
            -- Do not overwrite another camera addon once it takes ownership.
            cameraConflict=true
        end
        return
    end
    if e=="PLAYER_LOGOUT" then
        if Q.PhotoActive and Q:PhotoActive() then Q:ExitPhoto(nil,true) end
        Q:SetNativeMapHidden(false)
        restoreAll();updatePlayerScale(true);updateLayouts(true)
        if not cameraConflict then restoreCamera() end
        if Q.UpdateGraphics then Q:UpdateGraphics(true) end
        return
    end
    if e=="PLAYER_REGEN_DISABLED" then combatOverride=true
        if Q.CloseRoleplayControls then Q:CloseRoleplayControls() end
    elseif e=="PLAYER_REGEN_ENABLED" then combatOverride=false
        if Q.RoleplayTick then Q:RoleplayTick(0,true) end
    end
    if (e=="PLAYER_REGEN_DISABLED" or e=="PLAYER_ENTERING_WORLD") and Q.PhotoActive and Q:PhotoActive() then
        Q:ExitPhoto(e=="PLAYER_REGEN_DISABLED" and "Combat started." or "World changed.",true)
    end
    Q:Changed()
end)
events:SetScript("OnUpdate",function(_,dt)
    if not initialized then return end
    if Q.RoleplayTick then Q:RoleplayTick(dt) end
    elapsed=elapsed+dt; cameraDelay=cameraDelay+dt
    if elapsed>=0.09 then
        local slice=elapsed; elapsed=0
        if db.enabled or playerScaleState or next(layoutOwned) or next(managed) or next(nativeMapHidden) or (Q.PhotoActive and Q:PhotoActive()) then updateHUD(slice,false) end
    end
    if cameraDelay>=(db.smoothCamera and not db.reduceMotion and .05 or .18) then
        local step=cameraDelay;cameraDelay=0
        if db.enabled or db.cameraBackup then updateCamera(false,step) end
    end
end)



-- Collection-owned button factory: flat surfaces, readable text and native highlight/disabled states.
function Q.styleButton(b)
    if not (b and b.SetNormalTexture and b.SetPushedTexture and b.SetDisabledTexture and b.SetHighlightTexture and b.SetNormalFontObject) then return b end
    local prefix="Interface\\AddOns\\QuietHorizon\\Media\\BCButton"
    b:SetNormalTexture(prefix.."Normal");b:SetPushedTexture(prefix.."Pressed");b:SetDisabledTexture(prefix.."Disabled");b:SetHighlightTexture(prefix.."Hover","BLEND")
    b:SetNormalFontObject("GameFontHighlightSmall")
    if b.SetHighlightFontObject then b:SetHighlightFontObject("GameFontHighlightSmall") end
    if b.SetDisabledFontObject then b:SetDisabledFontObject("GameFontDisableSmall") end
    return b
end
function Q.newButton(parent)
    if type(CreateFrame)~="function" then return end
    local b=CreateFrame("Button",nil,parent)
    if not (b.SetNormalFontObject and b.SetNormalTexture and b.SetPushedTexture and b.SetDisabledTexture and b.SetHighlightTexture) then if b.Hide then b:Hide() end;return CreateFrame("Button",nil,parent,"UIPanelButtonTemplate") end
    if not (b.CreateFontString and b.SetFontString) then if b.Hide then b:Hide() end;return CreateFrame("Button",nil,parent,"UIPanelButtonTemplate") end
    local text=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    text:SetPoint("LEFT",b,"LEFT",4,0);text:SetPoint("RIGHT",b,"RIGHT",-4,0)
    if text.SetDrawLayer then text:SetDrawLayer("OVERLAY",7) end
    if text.SetJustifyH then text:SetJustifyH("CENTER") end
    if text.SetWordWrap then text:SetWordWrap(false) end
    b:SetFontString(text)
    if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp") end
    if b.EnableMouse then b:EnableMouse(true) end
    return Q.styleButton(b)
end

-- Decorative book surfaces and bookmark-shaped navigation. Never capture mouse input.
function Q.bookmark(b)
    if not (b and b.SetNormalTexture and b.SetPushedTexture and b.SetDisabledTexture and b.SetHighlightTexture) then return b end
    local p="Interface\\AddOns\\QuietHorizon\\Media\\BCBookmark"
    b:SetNormalTexture(p.."Normal");b:SetPushedTexture(p.."Pressed");b:SetDisabledTexture(p.."Disabled");b:SetHighlightTexture(p.."Hover","BLEND")
    return b
end
-- Each independent window must composite as a unit. Without native top-level
-- behavior, children of two DIALOG-strata books can render interleaved.
-- Leave parent alpha, camera state, other addons and saved drafts untouched.
function Q.stackWindow(f)
    if not f or f.bcWindowStack then return end
    f.bcWindowStack=true
    local top=false
    if type(f.SetToplevel)=="function" then
        local ok,result=pcall(f.SetToplevel,f,true);top=ok and result~=false
    end
    if type(f.SetFlattensRenderLayers)=="function" then
        pcall(f.SetFlattensRenderLayers,f,true)
    end
    -- SetToplevel raises on click/show and implicitly flattens on supported
    -- clients. Explicit Raise on opening also covers older implementations.
    local function raise(self)
        if type(self.Raise)=="function" then pcall(self.Raise,self) end
    end
    if type(f.HookScript)=="function" then
        f:HookScript("OnShow",raise)
        if not top then f:HookScript("OnMouseDown",raise) end
    end
end
-- Nine-slice leather cover and leaf edges; never stretch the border into the content.
local function fixedBookTrim(f,path)
    if not f.CreateTexture then return end
    local cut={0,40/512,472/512,1};local slices={}
    for y=1,3 do for x=1,3 do
        local t=f:CreateTexture(nil,"BACKGROUND",nil,1)
        t:SetTexture(path);t:SetTexCoord(cut[x],cut[x+1],cut[y],cut[y+1]);slices[#slices+1]=t
    end end
    local function layout()
        local edge=f:GetHeight()<100 and 8 or 16
        local left={{"TOPLEFT",0},{"TOPLEFT",edge},{"TOPRIGHT",-edge}}
        local right={{"TOPLEFT",edge},{"TOPRIGHT",-edge},{"TOPRIGHT",0}}
        local top={{"TOPLEFT",0},{"TOPLEFT",-edge},{"BOTTOMLEFT",edge}}
        local bottom={{"TOPLEFT",-edge},{"BOTTOMLEFT",edge},{"BOTTOMLEFT",0}}
        for y=1,3 do for x=1,3 do
            local t=slices[(y-1)*3+x];t:ClearAllPoints()
            local function anchor(point,h,v)
                local horizontal=h[1]:find("RIGHT",1,true) and "RIGHT" or "LEFT"
                local vertical=v[1]:find("BOTTOM",1,true) and "BOTTOM" or "TOP"
                t:SetPoint(point,f,vertical..horizontal,h[2],v[2])
            end
            anchor("TOPLEFT",left[x],top[y]);anchor("BOTTOMRIGHT",right[x],bottom[y])
        end end
    end
    f.bcTrimLayout=layout;layout()
    if f.HookScript then f:HookScript("OnSizeChanged",layout) end
end
function Q.bookGutter(f,x,top,bottom,width)
    if not f or not f.CreateTexture then return end
    if not f.bcGutter then
        local t=f:CreateTexture(nil,"BACKGROUND",nil,2)
        t:SetTexture("Interface\\AddOns\\QuietHorizon\\Media\\BCBinding.tga")
        t:SetTexCoord(0,1,0,1);f.bcGutter=t
        f:HookScript("OnSizeChanged",function(self,_,h)
            if self.bcGutterConfig and h>self.bcGutterConfig[1]+self.bcGutterConfig[2]+12 then t:Show() else t:Hide() end
        end)
    end
    local t=f.bcGutter
    if not x then f.bcGutterConfig=nil;t:Hide();return end
    f.bcGutterConfig={top,bottom};t:ClearAllPoints();t:SetPoint("TOPLEFT",f,"TOPLEFT",x-width/2,-top)
    t:SetPoint("BOTTOMRIGHT",f,"BOTTOMLEFT",x+width/2,bottom)
    if f:GetHeight()>top+bottom+12 then t:Show() else t:Hide() end
end
-- A dedicated facing leaf for bookmarks, fixed to the real navigation column.
function Q.bookLeaf(f,x,top,bottom,width)
    if not f or not f.CreateTexture then return end
    if not f.bcLeaf then
        local t=f:CreateTexture(nil,"BACKGROUND",nil,2)
        t:SetTexture("Interface\\AddOns\\QuietHorizon\\Media\\BCLeaf.tga");f.bcLeaf=t
        if f.HookScript then f:HookScript("OnSizeChanged",function(self,_,h)
            local b=self.bcLeafBounds;if b and h>b[1]+b[2]+12 then t:Show() else t:Hide() end
        end) end
    end
    local t=f.bcLeaf
    if not x then f.bcLeafBounds=nil;t:Hide();return end
    f.bcLeafBounds={top,bottom};t:ClearAllPoints();t:SetPoint("TOPLEFT",f,"TOPLEFT",x,-top)
    t:SetPoint("BOTTOMRIGHT",f,"BOTTOMLEFT",x+width,bottom)
    if f:GetHeight()>top+bottom+12 then t:Show() else t:Hide() end
end
-- Colophon occupies unused bookmark-leaf space, not the editable page.
function Q.bookColophon(f,x,y,size)
    if not f or not f.CreateTexture then return end
    if not f.bcColophon then
        local t=f:CreateTexture(nil,"BACKGROUND",nil,3)
        t:SetTexture("Interface\\AddOns\\QuietHorizon\\Media\\BCColophon.tga");f.bcColophon=t
        if f.HookScript then f:HookScript("OnSizeChanged",function(self,_,h) if h<100 then t:Hide() elseif self.bcColophonEnabled then t:Show() end end) end
    end
    local t=f.bcColophon;f.bcColophonEnabled=x~=nil
    if not x then t:Hide();return end
    t:ClearAllPoints();t:SetPoint("TOPLEFT",f,"TOPLEFT",x,y);t:SetSize(size,size);t:Show()
end
function Q.bookWindow(f,kind)
    if not f or f.bcBook then return end
    f.bcBook=true
    Q.stackWindow(f)
    local path="Interface\\AddOns\\QuietHorizon\\Media\\".."BookPage.tga"
    if f.SetBackdrop and f.SetBackdropColor then
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",tile=false});f:SetBackdropColor(.045,.065,.075,1)
    end
    -- A solid backdrop avoids a second stretched border beneath the fixed trim.
    pcall(fixedBookTrim,f,path)
    -- On clients exposing animations, a fading page-edge accent suggests turning a page.
    -- No layout or content is animated; no per-frame Lua work or capture interference.
    if not (f.CreateTexture and f.CreateAnimationGroup) then return end
    local ok=pcall(function()
        local t=f:CreateTexture(nil,"BACKGROUND",nil,4)
        t:SetPoint("TOPLEFT",f,"TOPLEFT",17,-17);t:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-17,17)
        t:SetColorTexture(0.565,0.808,0.761,0.12);t:Hide()
        local g=t:CreateAnimationGroup();local a=g:CreateAnimation("Alpha");a:SetFromAlpha(1);a:SetToAlpha(0);a:SetDuration(.18)
        g:SetScript("OnFinished",function() t:Hide();t:SetAlpha(1) end)
        f.bcPageTurn=function()
            if type(GetCVarBool)=="function" then local ok,v=pcall(GetCVarBool,"reducedMotion");if ok and v==true then return end end
            g:Stop();t:SetAlpha(1);t:Show();g:Play()
        end
        f:HookScript("OnShow",function() f.bcPageTurn() end)
        f:HookScript("OnHide",function() g:Stop();t:Hide() end)
    end)
end
