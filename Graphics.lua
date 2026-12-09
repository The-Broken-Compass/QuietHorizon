-- Native rendering options only. No shader injection, file changes or engine restart.
local _, Q=...
local tuning={
    {key="shadowLevel", min=2},
    {key="shadowSoft", min=1},
    {key="sunShafts", min=2},
    {key="SSAO", min=3},
    {key="SSFX", min=1},
    {key="textureFilteringMode", min=5},
    {key="ResampleAlwaysSharpen", min=1},
    {key="ResampleSharpness", max=.5},
}
local allowed={}
for _,entry in ipairs(tuning) do allowed[entry.key]=true end
local appliedSession=nil
local report="Native graphics unchanged."
local activeReport=nil
local function get(key)
    local fn=C_CVar and C_CVar.GetCVar or GetCVar
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,key)
    if not ok or (type(issecretvalue)=="function" and issecretvalue(v)) then return nil end
    if tonumber(v)==nil then return nil end
    return tostring(v)
end
local function write(key,v)
    local fn=C_CVar and C_CVar.SetCVar or SetCVar
    if type(fn)~="function" then return get(key) end
    pcall(fn,key,tostring(v))
    return get(key)
end
local function same(a,b)
    a,b=tonumber(a),tonumber(b)
    return a~=nil and b~=nil and math.abs(a-b)<.001
end
local function inCombat()
    return Q:CombatUnsafe()
end
local function backup(db)
    if type(db.graphicsBackup)~="table" then db.graphicsBackup={} end
    for k,v in pairs(db.graphicsBackup) do
        if not allowed[k] or type(v)~="table" or not tonumber(v.original) or not tonumber(v.applied) then
            db.graphicsBackup[k]=nil
        end
    end
    return db.graphicsBackup
end
function Q:GraphicsStatus() return report end
function Q:UpdateGraphics(forceRestore)
    local db=self:DB()
    if not db then return end
    local desired=not forceRestore and db.enabled and db.graphics
    local saved=backup(db)
    if inCombat() then
        if (desired and appliedSession~=true) or (not desired and next(saved)) then
            report="Graphics change will apply after combat."
        end
        return
    end
    if desired then
        if appliedSession==true then report=activeReport or "Native graphics active."; return end
        local changed,available,failed=0,0,0
        for _,t in ipairs(tuning) do
            local current=get(t.key)
            if current then
                available=available+1
                local previous=saved[t.key]
                if previous then
                    if same(current,previous.applied) then changed=changed+1
                    else saved[t.key]=nil end -- honor settings changed since last session
                else
                    local n=tonumber(current)
                    local wanted=t.min and math.max(n,t.min) or math.min(n,t.max)
                    if not same(n,wanted) then
                        local observed=write(t.key,wanted)
                        if observed and not same(observed,current) then
                            saved[t.key]={original=current,applied=observed}
                            changed=changed+1
                        end
                        if not same(observed,wanted) then failed=failed+1 end
                    end
                end
            end
        end
        report=("Native graphics: %d adjusted, %d available."):format(changed,available)
        if failed>0 then report=report.." Some settings were refused." end
        activeReport=report
        appliedSession=true
    else
        local pending=0
        for key,entry in pairs(saved) do
            local current=get(key)
            if not current then pending=pending+1
            elseif not same(current,entry.applied) then
                saved[key]=nil -- user or another addon made a later change
            else
                local observed=write(key,entry.original)
                if same(observed,entry.original) then
                    saved[key]=nil
                else
                    if observed then entry.applied=observed end
                    pending=pending+1
                end
            end
        end
        appliedSession=false
        report=pending>0 and ("Graphics restoration pending (%d settings). Retry /qh graphics off."):format(pending)
            or "Native graphics unchanged / restored."
    end
end
