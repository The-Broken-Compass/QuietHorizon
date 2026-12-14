-- Optional, brief location typography. No sound, world/quest changes, or tracking.
local _,Q=...
local banner,last,untilTime
local function safe(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and not (type(issecretvalue)=="function" and issecretvalue(v)) then return v end
end
local function ready()
    local d=Q:DB()
    return d and d.enabled and d.zoneTitles and not (Q.PhotoActive and Q:PhotoActive())
        and not (Q.StageActive and Q:StageActive()) and not Q:SafetyActive()
        and not (Q.panel and Q.panel:IsShown() and not Q.panel.qhCompact)
end
local function zone()
    local z=safe(GetZoneText)
    if type(z)~="string" or z=="" then return end
    return z:gsub("|",""):sub(1,120)
end
local function build()
    banner=CreateFrame("Frame",nil,UIParent)
    banner:SetSize(500,72);banner:SetPoint("TOP",UIParent,"TOP",0,-115);banner:SetFrameStrata("HIGH");banner:EnableMouse(false)
    local t=banner:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    t:SetPoint("TOP",banner,"TOP",0,-12);t:SetWidth(480);t:SetTextColor(.88,.92,.86)
    local line=banner:CreateTexture(nil,"ARTWORK");line:SetPoint("TOP",t,"BOTTOM",0,-12);line:SetSize(140,1);line:SetColorTexture(.52,.75,.71,.86)
    banner.text=t;banner:Hide()
end
local f=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED"}) do pcall(f.RegisterEvent,f,e) end
f:SetScript("OnEvent",function(_,e)
    if e=="PLAYER_REGEN_DISABLED" then if banner then banner:Hide() end return end
    local z=zone()
    if not z or z==last then return end
    last=z
    if not ready() then return end
    if not banner then build() end
    banner.text:SetText(z);banner:SetAlpha(1);banner:Show();untilTime=(safe(GetTime) or 0)+3.5
end)
f:SetScript("OnUpdate",function()
    if banner and banner:IsShown() then
        local left=(untilTime or 0)-(safe(GetTime) or 0)
        if not ready() or left<=0 then banner:Hide()
        elseif left<.75 and not Q:DB().reduceMotion then banner:SetAlpha(left/.75) end
    end
end)
