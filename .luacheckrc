-- Most globals go through `local G = _G`, which luacheck can't see. These are the ones written or read by name.
std = "lua51"
max_line_length = false
codes = true
exclude_files = { ".release/", "scripts/", "docs/" }
ignore = {
    "212", -- unused argument (event handlers keep their full signatures)
}

-- Written by the addon.
globals = {
    "QuietHorizonDB",
    "QuietHorizonRPBridge",
    "SLASH_QUIETHORIZON1",
    "SLASH_QUIETHORIZON2",
    SlashCmdList = { other_fields = true, read_only = false },
    StaticPopupDialogs = { other_fields = true, read_only = false },
}

-- Read from the game client or the companion addons.
read_globals = {
    "BrokenCompassCampfireBridge",
    "BrokenCompassQuillBridge",
    "C_AddOns",
    "C_CVar",
    "C_Timer",
    "CreateFrame",
    "GetAddOnMetadata",
    "GetBuildInfo",
    "GetCVar",
    "GetCursorPosition",
    "GetTime",
    "InCombatLockdown",
    "Minimap",
    "SetCVar",
    "UIParent",
    "UnitAffectingCombat",
    "UnitExists",
    "UnitName",
}
