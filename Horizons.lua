local _,Q=...
local C=Q.Card;local H={};Q.Horizons=H
local function mine(key)
 local db=Q:DB();local owner=C.owner();if not db or not owner then return end
 db[key]=db[key] or {};db[key][owner]=db[key][owner] or {};return db[key][owner]
end
function H.presets()return mine('cinemaPresets') or {} end
function H.locations()return mine('cinemaLocations') or {} end
local keys={'theme','angle','zoom','height','pan','pitch','border','light','pose'}
function H.savePreset(name)
 local r=C.record();local list=mine('cinemaPresets');name=C.clean(name,80);if not r or not list or name=='' or #list>=40 then return nil,'Name a preset (40 maximum).' end
 local d=C.decodeDesign(C.exportCard());if not d then return nil,'Invalid card appearance.' end
 local p={name=name};for _,k in ipairs(keys)do p[k]=d[k] end;list[#list+1]=p;return p
end
function H.applyPreset(i)
 local r=C.record();local p=H.presets()[i];if not r or not p then return nil,'Choose preset number.' end
 for _,k in ipairs(keys)do r.draft[k]=p[k] end;C.unpublish();if Q.RefreshCardDraft then Q:RefreshCardDraft() end;return true
end
function H.saveLocation(name,notes)
 local list=mine('cinemaLocations');name=C.clean(name,80);if not list or name=='' or #list>=80 then return nil,'Name a location (80 maximum).' end
 local map=C_Map and Q.call(C_Map.GetBestMapForUnit,'player');local pos=map and Q.call(C_Map.GetPlayerMapPosition,map,'player');local x,y;if pos and pos.GetXY then x,y=Q.call(pos.GetXY,pos) end
 local r={name=name,zone=C.clean(Q.call(GetRealZoneText) or Q.call(GetZoneText) or 'Unknown',100),notes=C.clean(notes,500)}
 if type(map)=='number' and type(x)=='number' and type(y)=='number' and x>=0 and x<=1 and y>=0 and y<=1 then r.map=map;r.x=x;r.y=y end;list[#list+1]=r;return r
end
function H.locationText(r)return r.name..' | '..r.zone..(r.x and (' (%.1f, %.1f)'):format(r.x*100,r.y*100) or ' (coordinates unavailable)')..'\n'..r.notes end
local window
function Q:HideCinematicWindow()if window then window:Hide()end end
function Q:OpenCinematicHorizons()
 if self:SafetyActive() then return end
 if not window then window=Q.phaseWindow('Cinematic Horizons','Save the active card appearance or current location. Photo Studio: save composition bookmarks 1-8, then play cuts in order (e.g. 1,3,2).',{
 {'List / help',function()local a={'PORTRAIT PRESETS'};for i,p in ipairs(H.presets())do a[#a+1]=i..'. '..p.name end;a[#a+1]='LOCATIONS';for i,r in ipairs(H.locations())do a[#a+1]=i..'. '..H.locationText(r)end;return 'Use right field for selection.',table.concat(a,'\n')end},
 {'Save portrait',function(n)local p,e=H.savePreset(n);return p and 'Saved appearance only.' or e end},
 {'Apply portrait',function(_,a)local ok,e=H.applyPreset(tonumber(a));return ok and 'Applied to draft; reopen editor, review and republish.' or e end},
 {'Save location',function(n,_,s)local r,e=H.saveLocation(n,s);return r and 'Saved location locally.' or e end},
 {'Delete preset',function(n,a)local i=tonumber(a);local p=H.presets()[i];if not p or p.name~=n then return 'Enter exact preset name and number.' end;table.remove(H.presets(),i);return 'Preset deleted.'end},
 {'Delete location',function(n,a)local i=tonumber(a);local p=H.locations()[i];if not p or p.name~=n then return 'Enter exact location name and number.' end;table.remove(H.locations(),i);return 'Location deleted.'end},
 {'Photo Studio',function()window:Hide();if not Q:PhotoActive() then Q:TogglePhoto()end;return 'Save bookmarks in Advanced.'end},
 {'Actor Stage',function()window:Hide();if not Q:StageActive() then Q:ToggleActorStage()end;return 'Use existing timeline for local camera tracks.'end},
 {'Play photo cuts',function(_,a)local ok,e=Q:PlayCompositionCuts(a);if ok then window:Hide()end;return ok and 'Playing 3-second composition cuts.' or e end},
 {'Stop photo cuts',function()Q:StopCompositionCuts();return 'Stopped.'end},
 {'Set photo caption',function(n)local ok,e=Q:SetCompositionCaption(n);return ok and 'Caption applied.' or e end},
 {'Capture photo',function()if not Q:PhotoActive() then return 'Open Photo Studio first.' end;window:Hide();Q:CapturePhoto();return 'Capture requested.'end}})end;window:Show()
end
SLASH_BCCINEMA1='/bccinema';SlashCmdList=SlashCmdList or {};SlashCmdList.BCCINEMA=function()Q:OpenCinematicHorizons()end
