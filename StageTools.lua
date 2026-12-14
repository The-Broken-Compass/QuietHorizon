-- Advanced stage pages. Uses only the isolated actor scene bridge.
local _,Q=...
local D=Q.StageData
local function label(p,text,x,y,w,font)
    local f=p:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT",p,"TOPLEFT",x,y);f:SetWidth(w or 330);f:SetJustifyH("LEFT");f:SetText(text)
    return f
end
local function btn(p,text,x,y,w,fn)
    local b=(Q.newButton and Q.newButton(p) or CreateFrame("Button",nil,p,"UIPanelButtonTemplate"))
    b:SetPoint("TOPLEFT",p,"TOPLEFT",x,y);b:SetSize(w,24);b:SetText(text);b:SetScript("OnClick",fn)
    return b
end
local function edit(p,text,x,y,w,maxlen)
    local e=Q.box(p,x,y,w,24,maxlen or 60,false)
    e:SetText(text or "")
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    return e
end
local function header(p,t,y) return label(p,t,8,y,330,"GameFontNormalSmall") end
function Q:BuildStageTools(window,actorPage,B)
    local T={pages={Actors=actorPage},tabs={},page="Actors",sliders={},lists={},active=true}
    local function lib() return D.library(Q:DB()) end
    local function page(name)
        local p=CreateFrame("Frame",nil,window);p:SetSize(350,650);p:SetPoint("TOPRIGHT",window,"TOPRIGHT",-12,-88)
        T.pages[name]=p
        return p
    end
    local tray=CreateFrame("Frame",nil,window)
    tray:SetPoint("TOPLEFT",window,"TOPLEFT",14,-44);tray:SetSize(1092,34)
    T.tray=tray
    local names={"Actors","Cast","Poses","Props","Scenes","Lighting","Backdrops","Director","Edit","Effects","Cards","Story","Share","Tracks","Lens"}
    for i,name in ipairs(names) do
        local n=name
        local width=math.floor(1092/#names)
        T.tabs[n]=btn(tray,n,(i-1)*width,0,width-2,function() T:Switch(n) end)
    end
    local footer=CreateFrame("Frame",nil,window)
    footer:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",-12,9);footer:SetSize(350,65)
    T.footer=footer
    T.status=label(footer,"",8,-1,330)
    btn(footer,"Capture clean stage",8,-35,165,B.capture)
    btn(footer,"Close stage",181,-35,156,B.close)
    local function selector(p)
        p.actorLabel=header(p,"SELECT ACTOR",0)
        p.slots={}
        for i=1,D.MAX_ACTORS do
            local j=i
            p.slots[i]=btn(p,tostring(i),8+(i-1)*41.5,-21,40,function() B.select(j) end)
        end
    end
    local function slider(p,title,key,x,y,lo,hi,step,get,set)
        local width=156
        label(p,title,x,y,width-42)
        local value=label(p,"",x+width-42,y,42,"GameFontNormalSmall")
        local s=CreateFrame("Slider",nil,p);s:SetPoint("TOPLEFT",p,"TOPLEFT",x,y-16);s:SetSize(width,14)
        s:SetOrientation("HORIZONTAL");s:SetMinMaxValues(lo,hi);s:SetValueStep(step);s:SetObeyStepOnDrag(true);s:EnableMouse(true)
        local line=s:CreateTexture(nil,"BACKGROUND");line:SetColorTexture(.22,.31,.34,1);line:SetPoint("LEFT",s,"LEFT");line:SetPoint("RIGHT",s,"RIGHT");line:SetHeight(4)
        local thumb=s:CreateTexture(nil,"ARTWORK");thumb:SetColorTexture(.52,.80,.75,1);thumb:SetSize(10,14);s:SetThumbTexture(thumb)
        local fmt=step>=1 and "%.0f" or "%.2f"
        s:SetScript("OnValueChanged",function(_,v)
            value:SetText(fmt:format(v))
            if not T.sync then set(key,v) end
        end)
        T.sliders[#T.sliders+1]={widget=s,value=value,key=key,get=get,fmt=fmt,owner=p}
        p.sliders=p.sliders or {};p.sliders[key]=s
        return s
    end
    -- Paged lists. Only visible rows are interactive, no scrollframe dependencies.
    local function makeList(p,y,rows,source,onChoose)
        local L={page=1,selected=nil,rows={},count=rows,source=source,owner=p}
        for i=1,rows do
            local j=i
            L.rows[i]=btn(p,"",8,y-(i-1)*27,329,function()
                local entry=L.items and L.items[(L.page-1)*rows+j]
                if entry then T.confirm=nil;L.selected=entry.key;if onChoose then onChoose(entry) end;T:Refresh() end
            end)
        end
        local bottom=y-rows*27-2
        btn(p,"<",8,bottom,55,function() L.page=math.max(1,L.page-1);T:Refresh() end)
        L.counter=label(p,"",80,bottom-5,185)
        btn(p,">",283,bottom,54,function() L.page=L.page+1;T:Refresh() end)
        function L:Refresh()
            self.items=source()
            local pages=math.max(1,math.ceil(#self.items/rows))
            self.page=math.min(pages,math.max(1,self.page))
            local still=false
            for _,v in ipairs(self.items) do if v.key==self.selected then still=true end end
            if not still then self.selected=nil end
            for i,b in ipairs(self.rows) do
                local entry=self.items[(self.page-1)*rows+i]
                if entry then
                    b:SetText(entry.label);b:Enable()
                    if entry.key==self.selected then b:LockHighlight() else b:UnlockHighlight() end
                else b:SetText("");b:UnlockHighlight();b:Disable() end
            end
            self.counter:SetText(("Page %d / %d    (%d)"):format(self.page,pages,#self.items))
        end
        function L:Entry()
            for _,v in ipairs(self.items or {}) do if v.key==self.selected then return v end end
        end
        T.lists[#T.lists+1]=L
        return L
    end
    local function libraryRows(list)
        local out={}
        for i,entry in ipairs(list) do
            if type(entry)=="table" and type(entry.name)=="string" and type(entry.data)=="table" then
                out[#out+1]={key=i,label=D.name(entry.name,"Untitled"),data=entry.data,name=entry.name}
            end
        end
        return out
    end
    local function save(list,name,data)
        local _,msg=D.save(list,name,data);B.status(msg);T:Refresh()
    end
    local function removeSaved(list,L)
        local entry=L:Entry()
        if not entry then B.status("Select a saved entry.");return end
        if T.confirm~="delete:"..T.page..":"..entry.key then
            T.confirm="delete:"..T.page..":"..entry.key;B.status("Click Delete again to remove "..entry.name..".");return
        end
        table.remove(list,entry.key);L.selected=nil;T.confirm=nil;B.status("Deleted "..entry.name..".");T:Refresh()
    end

    local cast=page("Cast");selector(cast)
    header(cast,"ACTOR IDENTITY", -58)
    cast.rename=edit(cast,"",8,-78,209,44)
    btn(cast,"Rename",225,-78,112,function() B.rename(cast.rename:GetText()) end)
    btn(cast,"Duplicate",8,-113,105,B.duplicate)
    cast.visible=btn(cast,"Hide actor",120,-113,105,B.toggleVisible)
    btn(cast,"Remove actor",232,-113,105,B.remove)
    cast.source=label(cast,"",8,-150,330)
    cast.fileID=label(cast,"",8,-172,330)

    header(cast,"WARDROBE  /  PREVIEW ONLY",-193)
    label(cast,"Item ID or item link",8,-214)
    cast.item=edit(cast,"",8,-235,329,250)
    btn(cast,"Try on (auto)",8,-266,105,function() B.outfit("try",cast.item:GetText(),nil,cast.enchant:GetText()) end)
    btn(cast,"Main hand",120,-266,105,function() B.outfit("try",cast.item:GetText(),"MAINHANDSLOT",cast.enchant:GetText()) end)
    btn(cast,"Off hand",232,-266,105,function() B.outfit("try",cast.item:GetText(),"SECONDARYHANDSLOT",cast.enchant:GetText()) end)
    cast.sheathe=btn(cast,"Draw weapons",8,-299,157,B.toggleSheathe)
    btn(cast,"Undress preview",181,-299,156,function() B.outfit("undress") end)
    label(cast,"Enchant visual ID (optional)",8,-335,185)
    cast.enchant=edit(cast,"0",200,-329,137,10)
    label(cast,"Remove equipment slot (1-19)",8,-365)
    cast.slot=edit(cast,"16",8,-387,95,2)
    btn(cast,"Remove slot",112,-387,225,function() B.outfit("remove",cast.slot:GetText()) end)
    label(cast,"Common slots: 1 head, 3 shoulder, 5 chest, 7 legs, 8 feet, 10 hands, 15 back, 16 / 17 weapons.",8,-421,329)
    label(cast,"Changes apply only to the preview. Native model and item compatibility may vary. Saved scenes replay your preview edits.",8,-477,329)
    cast.operations=label(cast,"",8,-535)

    local poses=page("Poses");selector(poses)
    header(poses,"POSE AND ANIMATION LIBRARY",-58)
    poses.search=edit(poses,"",8,-79,238,60)
    local poseMode="All"
    local poseList
    local modeBtn=btn(poses,"All",253,-79,84,function()
        poseMode=poseMode=="All" and "Saved" or poseMode=="Saved" and "Built-in" or "All"
        poseList.page=1;poseList.selected=nil;T:Refresh()
    end)
    label(poses,"Filter by name or animation ID",8,-111)
    poseList=makeList(poses,-133,10,function()
        local query=poses.search:GetText():lower()
        local out={}
        local function matches(s) return query=="" or s:lower():find(query,1,true)~=nil end
        if poseMode~="Built-in" then
            for _,e in ipairs(libraryRows(lib().poses)) do
                local p=D.pose(e.data)
                local text="Saved: "..e.name.." ["..p.anim.."]"
                if matches(text) then e.label=text;e.key="s"..e.key;e.saved=true;out[#out+1]=e end
            end
        end
        if poseMode~="Saved" then
            for _,e in ipairs(D.animations) do
                local text=e[1].."  ["..e[2].."]"
                if matches(text) then out[#out+1]={key="a"..e[2],label=text,data={anim=e[2],speed=1,paused=false},name=e[1]} end
            end
        end
        return out
    end)
    T.poseList=poseList
    poses.search:SetScript("OnTextChanged",function() poseList.page=1;T:Refresh() end)
    btn(poses,"Apply selected pose",8,-440,210,function()
        local e=poseList:Entry();if e then if B.pose(e.data) then B.status("Applied "..e.name.." to selected preview.") end else B.status("Select a pose first.") end
    end)
    btn(poses,"Delete",225,-440,112,function()
        local e=poseList:Entry()
        if not e or not e.saved then B.status("Only saved poses can be deleted.");return end
        if T.confirm~="pose:"..e.key then T.confirm="pose:"..e.key;B.status("Click Delete again to remove "..e.name..".");return end
        table.remove(lib().poses,tonumber(e.key:sub(2)));poseList.selected=nil;T.confirm=nil;B.status("Pose deleted.");T:Refresh()
    end)
    header(poses,"SAVE CURRENT ACTOR POSE",-477)
    poses.saveName=edit(poses,"",8,-499,209,44)
    btn(poses,"Save pose",225,-499,112,function()
        local a=B.current()
        if not a then B.status("Select an actor first.");return end
        save(lib().poses,poses.saveName:GetText(),D.pose(a))
    end)
    label(poses,"Set animation, speed, variation and offset on Actors, then Apply animation. Freeze before saving. Poses keep the selected playback offset, not the exact current frame.",8,-537,329)

    local props=page("Props");selector(props)
    header(props,"ADD A MODEL OR PROP",-59)
    label(props,"Name (optional)",8,-82);props.name=edit(props,"",8,-102,329,44)
    label(props,"Display ID, file ID or M2 model path",8,-137)
    props.id=edit(props,"",8,-157,329,240)
    btn(props,"+ Display ID",8,-193,105,function() B.add("display",props.id:GetText(),true,D.name(props.name:GetText())~="" and D.name(props.name:GetText()) or nil) end)
    btn(props,"+ File ID",120,-193,105,function() B.add("file",props.id:GetText(),true,D.name(props.name:GetText())~="" and D.name(props.name:GetText()) or nil) end)
    btn(props,"+ Model path",232,-193,105,function() B.add("path",props.id:GetText(),true,D.name(props.name:GetText())~="" and D.name(props.name:GetText()) or nil) end)
    label(props,"Native model IDs/paths for furniture, weapons and scenery; display IDs for creatures (not NPC IDs). Props share the eight cast slots.",8,-228,329)
    header(props,"FAVORITE PROPS",-290)
    local propList=makeList(props,-313,6,function() return libraryRows(lib().props) end)
    T.propList=propList
    btn(props,"Add favorite",8,-512,157,function()
        local e=propList:Entry()
        if not e then B.status("Select a favorite first.");return end
        local a=D.actor(e.data)
        if a and a.kind~="unit" then a.name=e.name;B.addSnapshot(a) else B.status("Invalid prop.") end
    end)
    btn(props,"Delete",181,-512,156,function() removeSaved(lib().props,propList) end)
    btn(props,"Save selected prop",8,-547,329,function()
        local a=B.current()
        if not a or not a.prop or a.kind=="unit" then B.status("Select a display/file prop first.");return end
        save(lib().props,D.name(props.name:GetText(),a.name),D.actor(a))
    end)

    local scenes=page("Scenes")
    header(scenes,"SCENE LIBRARY  /  SAVED BETWEEN SESSIONS",0)
    label(scenes,"Save the entire cast, poses, transforms, camera, lighting, backdrop and director keys. Loading replaces the current stage.",8,-24,329)
    scenes.name=edit(scenes,"",8,-83,209,44)
    btn(scenes,"Save scene",225,-83,112,function() save(lib().scenes,scenes.name:GetText(),B.saveScene()) end)
    local sceneList=makeList(scenes,-121,12,function()
        local entries=libraryRows(lib().scenes)
        for _,e in ipairs(entries) do
            local n=0;for _ in pairs(D.scene(e.data).actors) do n=n+1 end
            e.label=e.name.."  ("..n.." actors)"
        end
        return entries
    end)
    T.sceneList=sceneList
    btn(scenes,"Load selected",8,-478,157,function()
        local e=sceneList:Entry()
        if not e then B.status("Select a saved scene.");return end
        if T.confirm~="load:"..e.key then T.confirm="load:"..e.key;B.status("Click Load again to replace the current stage.");return end
        T.confirm=nil;B.loadScene(e.data)
    end)
    btn(scenes,"Delete",181,-478,156,function() removeSaved(lib().scenes,sceneList) end)
    btn(scenes,"New empty scene",8,-512,329,function()
        if T.confirm~="new" then T.confirm="new";B.status("Click New again to clear the current stage.");return end
        T.confirm=nil;B.loadScene({});B.status("New empty scene. Add actors or props.")
    end)
    label(scenes,"Self uses current appearance. Targets/pets require the same accessible unit or a base-model fallback. Missing actors are reported.",8,-548,329)

    local lights=page("Lighting")
    header(lights,"STAGE LIGHTING  /  LOCAL MODELS ONLY",0)
    for i,n in ipairs({"Neutral","Amber","Moon","Black"}) do
        local name=n;btn(lights,name,8+(i-1)*83,-25,80,function() B.presetLight(name) end)
    end
    lights.toggle=btn(lights,"Disable light",8,-62,329,function() B.setLight("enabled",not B.getLight().enabled);T:Refresh() end)
    slider(lights,"Azimuth","yaw",8,-106,-180,180,5,B.getLight,B.setLight)
    slider(lights,"Elevation","pitch",181,-106,-85,85,5,B.getLight,B.setLight)
    slider(lights,"Ambient","ambient",8,-156,0,1,.01,B.getLight,B.setLight)
    slider(lights,"Key intensity","intensity",181,-156,0,1,.01,B.getLight,B.setLight)
    slider(lights,"Red","r",8,-206,0,1,.01,B.getLight,B.setLight)
    slider(lights,"Green","g",181,-206,0,1,.01,B.getLight,B.setLight)
    slider(lights,"Blue","b",8,-256,0,1,.01,B.getLight,B.setLight)
    btn(lights,"Reset lighting",181,-264,156,function() B.presetLight("Neutral") end)
    label(lights,"Adjust the direction and color of the native stage's key light and ambient contribution. This does not change Azeroth lighting.",8,-310,329)

    local backs=page("Backdrops")
    header(backs,"STUDIO BACKDROPS",0)
    label(backs,"Choose a flat studio background or an original illustrated environment. Green screen is useful for external compositing.",8,-24,329)
    backs.buttons={}
    for i,v in ipairs(D.backdrops) do
        if not v[6] then
        local n=v[1]
        backs.buttons[n]=btn(backs,n,8+((i-1)%2)*173,-65-math.floor((i-1)/2)*34,156,function()
            local data=D.backdrop(B.getBackdrop());data.name=n;B.setBackdrop(data);T:Refresh()
        end)
        end
    end
    backs.portrait=btn(backs,"Portrait backgrounds >",8,-202,329,function()
        local data=D.backdrop(B.getBackdrop());local n=0
        for i,v in ipairs(D.portraitBackdrops) do if v[1]==data.name then n=i;break end end
        data.name=D.portraitBackdrops[n%#D.portraitBackdrops+1][1];B.setBackdrop(data);T:Refresh()
    end)
    header(backs,"CUSTOM CLIENT TEXTURE",-238)
    label(backs,"Interface\\... texture path (already available to the client)",8,-262,329)
    backs.path=edit(backs,"",8,-294,329,240)
    btn(backs,"Apply custom texture",8,-328,329,function()
        local data=D.backdrop({name="Custom",path=backs.path:GetText()})
        if data.path=="" then B.status("Enter a valid Interface texture path.");return end
        B.setBackdrop(data);T:Refresh()
    end)
    local function setTint(k,v) local data=D.backdrop(B.getBackdrop());data[k]=v;B.setBackdrop(data) end
    slider(backs,"Tint red","r",8,-375,0,1,.01,B.getBackdrop,setTint)
    slider(backs,"Tint green","g",181,-375,0,1,.01,B.getBackdrop,setTint)
    slider(backs,"Tint blue","b",8,-425,0,1,.01,B.getBackdrop,setTint)
    btn(backs,"Reset tint",181,-433,156,function()
        local data=D.backdrop(B.getBackdrop());data.r,data.g,data.b=1,1,1;B.setBackdrop(data);T:Refresh()
    end)
    label(backs,"Texture backgrounds are 2D, not navigable 3D environments. The client cannot import screenshots from arbitrary paths.",8,-483,329)

    local director=page("Director")
    header(director,"CAMERA COMPOSITION",0)
    slider(director,"Orbit","yaw",8,-24,-180,180,5,B.getCamera,B.setCamera)
    slider(director,"Elevation","pitch",181,-24,-45,45,5,B.getCamera,B.setCamera)
    slider(director,"Distance","dist",8,-63,2,20,.25,B.getCamera,B.setCamera)
    slider(director,"Aim height","height",181,-63,-1,5,.1,B.getCamera,B.setCamera)
    slider(director,"Field of view","fov",8,-102,20,80,1,B.getCamera,B.setCamera)
    slider(director,"Pan depth","panX",181,-102,-5,5,.1,B.getCamera,B.setCamera)
    slider(director,"Pan lateral","panY",8,-141,-5,5,.1,B.getCamera,B.setCamera)
    slider(director,"Dutch angle","roll",181,-141,-45,45,1,B.getCamera,B.setCamera)
    header(director,"CAMERA KEYFRAMES  /  UP TO 12",-187)
    label(director,"Travel time to key (s)",8,-212,160)
    director.duration=edit(director,"3",171,-205,66,6)
    btn(director,"+ Record",244,-205,93,function() B.record(director.duration:GetText(),director.full,director.caption:GetText()) end)
    local keyList=makeList(director,-240,5,function()
        local items={}
        for i,k in ipairs(B.getKeys()) do items[#items+1]={key=i,label=("Key %02d  |  %s"):format(i,i==1 and "Start" or ("%.1f sec"):format(k.duration)),data=k} end
        return items
    end,function(e)
        director.duration:SetText(tostring(e.data.duration))
        director.full=e.data.actors~=nil
        director.caption:SetText(e.data.caption or "")
        director.mode:SetText(director.full and "Full scene" or "Camera only")
    end)
    T.keyList=keyList
    btn(director,"Go to",8,-410,80,function() if keyList.selected then B.gotoKey(keyList.selected) end end)
    btn(director,"Update",91,-410,80,function() if keyList.selected then B.updateKey(keyList.selected,director.duration:GetText(),director.full,director.caption:GetText()) end end)
    btn(director,"Remove",174,-410,80,function() if keyList.selected then B.removeKey(keyList.selected);keyList.selected=nil;T:Refresh() end end)
    btn(director,"Clear",257,-410,80,function()
        if T.confirm~="keys" then T.confirm="keys";B.status("Click Clear again to remove all camera keys.");return end
        T.confirm=nil;B.clearKeys()
    end)
    btn(director,"Move up",8,-444,105,function() if keyList.selected then keyList.selected=B.moveKey(keyList.selected,-1);T:Refresh() end end)
    btn(director,"Move down",120,-444,105,function() if keyList.selected then keyList.selected=B.moveKey(keyList.selected,1);T:Refresh() end end)
    director.ease=btn(director,"Smooth",232,-444,105,B.toggleEasing)
    director.play=btn(director,"Play path",8,-478,105,function()
        local _,_,playing=B.getPlayback();if playing then B.stop() else B.play() end
    end)
    director.loop=btn(director,"Loop: off",120,-478,105,B.toggleLoop)
    btn(director,"Stop",232,-478,105,B.stop)
    director.full=false
    director.mode=btn(director,"Camera only",8,-510,108,function()
        director.full=not director.full;director.mode:SetText(director.full and "Full scene" or "Camera only")
    end)
    director.caption=edit(director,"",125,-510,212,110)
    slider(director,"Scrub path","fraction",8,-543,0,1,.01,B.getScrub,B.scrub)
    btn(director,"Clean preview",181,-547,156,function() B.play(true) end)
    label(director,"Full keys include cast, light and caption. Time 0 = cut.",8,-574,329)

    -- Named outliner and grouped scene editing. No game-world object handles.
    local editor=page("Edit")
    header(editor,"CAST OUTLINER",0)
    local actorList=makeList(editor,-24,8,function()
        local rows={}
        for i=1,D.MAX_ACTORS do
            local a=B.actors()[i]
            if a then rows[#rows+1]={key=i,label=("%d  %s%s%s"):format(i,a.name,a.locked and " [L]" or "",a.group>0 and (" G"..a.group) or "")} end
        end
        return rows
    end,function(e) B.select(e.key) end)
    editor.lock=btn(editor,"Lock actor",8,-278,157,B.toggleLock)
    editor.group=btn(editor,"Group: None",181,-278,156,function()
        local a=B.current();if a then B.setGroup((a.group+1)%5) end
    end)
    btn(editor,"Undo",8,-309,157,B.undo);btn(editor,"Redo",181,-309,156,B.redo)
    header(editor,"DRAG / NUDGE SELECTED AXIS",-348)
    local axes={{"Lateral","x",.1},{"Depth","depth",.1},{"Height","z",.1},{"Yaw","yaw",5},{"Scale","scale",.05}}
    for i,e in ipairs(axes) do
        local k,step=e[2],e[3];local y=-369-(i-1)*30
        btn(editor,"-",8,y,46,function() B.nudge(k,-step) end)
        local handle=btn(editor,e[1].."  < drag >",61,y,224,function() end)
        btn(editor,"+",291,y,46,function() B.nudge(k,step) end)
        handle:SetScript("OnMouseDown",function(self)
            if type(GetCursorPosition)=="function" then local x=GetCursorPosition();self.dragX=x end
        end)
        handle:SetScript("OnMouseUp",function(self) self.dragX=nil end)
        handle:SetScript("OnHide",function(self) self.dragX=nil end)
        handle:SetScript("OnUpdate",function(self)
            if not self.dragX then return end
            if type(IsMouseButtonDown)=="function" and not IsMouseButtonDown("LeftButton") then self.dragX=nil;return end
            local x=GetCursorPosition()
            local delta=x-self.dragX
            if math.abs(delta)>=8 then
                local n=delta>0 and math.floor(delta/8) or math.ceil(delta/8)
                self.dragX=self.dragX+n*8;B.nudge(k,n*step)
            end
        end)
    end
    btn(editor,"Focus selected actor",8,-527,157,B.focus)
    btn(editor,"Reset camera",181,-527,156,function() for k,v in pairs(D.camera()) do B.setCamera(k,v) end;B.refresh() end)
    label(editor,"Drag X/Y/Z/R/S handles in the preview or use these precise nudges. Locked actors are excluded.",8,-560,329)

    local effects=page("Effects");selector(effects)
    header(effects,"ACTOR EFFECTS  /  NATIVE PREVIEW",-58)
    local getActor=function() return B.current() or {alpha=1,saturation=0,particles=1} end
    slider(effects,"Opacity","alpha",8,-81,0,1,.01,getActor,B.setEffect)
    slider(effects,"Desaturation","saturation",181,-81,0,1,.01,getActor,B.setEffect)
    slider(effects,"Particle scale","particles",8,-124,.1,3,.1,getActor,B.setEffect)
    label(effects,"Spell visual kit ID (not spell ID)",8,-171)
    effects.visual=edit(effects,"0",8,-193,175,10)
    btn(effects,"Apply visual",190,-193,147,function()
        local a=B.current()
        if a then B.setEffect("visual",math.floor(D.num(effects.visual:GetText(),0,0,10000000)));T:Refresh() end
    end)
    btn(effects,"Clear visual",8,-226,329,function() B.setEffect("visual",0);T:Refresh() end)
    label(effects,"Visual IDs and model compatibility are client-dependent. Nothing is actually cast.",8,-260,329)
    header(effects,"ATMOSPHERE  /  STAGE FOG & SCREEN EFFECTS",-309)
    local function effectField(k,v) local f=D.finish(B.getFinish());f[k]=v;B.setFinish(f) end
    slider(effects,"Fog density","fog",8,-332,0,1,.01,B.getFinish,effectField)
    slider(effects,"Fog red","fogR",181,-332,0,1,.01,B.getFinish,effectField)
    slider(effects,"Fog green","fogG",8,-374,0,1,.01,B.getFinish,effectField)
    slider(effects,"Fog blue","fogB",181,-374,0,1,.01,B.getFinish,effectField)
    local atmos={"Off","Rain","Snow","Embers","Leaves"}
    effects.atmos=btn(effects,"Atmosphere: Off",8,-422,329,function()
        local curr=B.getFinish().atmosphere;local n=1
        for i,v in ipairs(atmos) do if v==curr then n=i%#atmos+1 end end
        effectField("atmosphere",atmos[n]);T:Refresh()
    end)
    label(effects,"Weather effects are animated 2D overlays, not real Azeroth weather or post-processing shaders.",8,-460,329)
    btn(effects,"Reset atmosphere",8,-510,329,function()
        local f=D.finish(B.getFinish());f.fog=0;f.atmosphere="Off";B.setFinish(f);T:Refresh()
    end)

    local cards=page("Cards");selector(cards)
    header(cards,"CHARACTER CARDS / NARRATIVE OVERLAYS",-58)
    cards.title=edit(cards,"",8,-80,329,100)
    cards.subtitle=edit(cards,"",8,-111,329,110)
    btn(cards,"Use actor name",8,-142,157,function()
        local a=B.current();if a then cards.title:SetText(a.name) end
    end)
    btn(cards,"Use RP profile name",181,-142,156,function()
        local i=B.getRPIdentity()
        if not i then B.status("No cached RP identity for this actor.");return end
        cards.title:SetText(i.name);cards.subtitle:SetText(i.title~="" and i.title or i.role)
        B.status("Review identity, then Apply card. No external profile is modified.")
    end)
    local cardStyle="Title"
    cards.style=btn(cards,"Title",8,-176,105,function()
        cardStyle=cardStyle=="Title" and "Caption" or cardStyle=="Caption" and "Comic" or "Title"
        cards.style:SetText(cardStyle)
    end)
    btn(cards,"Apply card",120,-176,105,function()
        local c=D.context(B.getContext())
        c.title,c.subtitle,c.style,c.card=cards.title:GetText(),cards.subtitle:GetText(),cardStyle,true
        B.setContext(c);T:Refresh()
    end)
    btn(cards,"Hide card",232,-176,105,function()
        local c=D.context(B.getContext());c.card=false;B.setContext(c);T:Refresh()
    end)
    label(cards,"Cards appear in clean screenshots. They are local labels and are omitted from portable packages.",8,-212,329)
    header(cards,"PHOTO FINISH / FRAMING",-270)
    local film={"Natural","Sepia","Monochrome","Noir","Moon","Warm"}
    local ratios={"Free","Portrait","Square","Wide","Ultra"}
    local guides={"Off","Thirds","Center","Golden","Safe"}
    local function cycle(k,list)
        local val=B.getFinish()[k];local nextValue=list[1]
        for i,v in ipairs(list) do if v==val then nextValue=list[i%#list+1] end end
        effectField(k,nextValue);T:Refresh()
    end
    cards.film=btn(cards,"Film: Natural",8,-294,329,function() cycle("look",film) end)
    cards.ratio=btn(cards,"Frame: Free",8,-326,329,function() cycle("ratio",ratios) end)
    cards.guide=btn(cards,"Guide: Off",8,-358,329,function() cycle("guide",guides) end)
    slider(cards,"Tint strength","strength",8,-399,0,.4,.01,B.getFinish,effectField)
    label(cards,"Aspect ratio is a screen mask, not image cropping. Guides are hidden automatically for clean capture.",8,-448,329)
    btn(cards,"Focus selected actor",8,-509,329,B.focus)
    label(cards,"Use Director's Dutch angle, or save reusable camera bookmarks in Share.",8,-548,329)

    local story=page("Story")
    header(story,"ROLEPLAY LINKS / STORYBOARD",0)
    story.mode="Browse";story.kind="Campaign"
    local storyKinds={"Campaign","Chapter","Scene","Encounter","Module","Quest","Recap","Campfire"}
    story.connection=label(story,"",8,-24,330)
    local storyList
    local function setStoryMode(mode)
        story.mode=mode;storyList.selected=nil;storyList.page=1;T.confirm=nil;T:Refresh()
    end
    btn(story,"Browse",8,-50,105,function() setStoryMode("Browse") end)
    btn(story,"Linked",120,-50,105,function() setStoryMode("Linked") end)
    btn(story,"Storyboard",232,-50,105,function() setStoryMode("Board") end)
    story.kindButton=btn(story,"Campaign",8,-82,105,function()
        local k=1;for i,v in ipairs(storyKinds) do if story.kind==v then k=i%#storyKinds+1 end end
        story.kind=storyKinds[k];story.mode="Browse";storyList.selected=nil;storyList.page=1;T:Refresh()
    end)
    story.search=edit(story,"",120,-82,217,60)
    story.sourceLabel=label(story,"",8,-115,330)
    local function filterRef() return B.getContextFilter() or B.getContext().link end
    local function boardIndex(name)
        for i,v in ipairs(lib().storyboard) do if v==name then return i end end
    end
    storyList=makeList(story,-155,10,function()
        if T.page~="Story" and storyList then return storyList.items or {} end
        local rows={}
        local q=story.search:GetText():lower()
        local function matches(s) return q=="" or s:lower():find(q,1,true)~=nil end
        if story.mode=="Browse" then
            for _,r in ipairs(Q.RP.sources(story.kind)) do
                local title=r.title..(r.group~="" and (" / "..r.group) or "")
                if matches(title) then rows[#rows+1]={key=Q.RP.key(r),label=r.title,data=r,detail=title} end
            end
        elseif story.mode=="Linked" then
            local ref=filterRef()
            if ref then for _,r in ipairs(Q.RP.linked(ref)) do
                if matches(r.name) then rows[#rows+1]={key=r.index,label=r.name,data=lib().scenes[r.index].data,name=r.name} end
            end end
        else
            local entries=libraryRows(lib().scenes)
            table.sort(entries,function(a,b)
                local i,j=boardIndex(a.name),boardIndex(b.name)
                if i and j then return i<j end
                if i then return true end;if j then return false end
                return a.name<b.name
            end)
            for _,e in ipairs(entries) do
                local k=boardIndex(e.name);e.label=(k and ("%02d  "):format(k) or "+  ")..e.name
                if matches(e.name) then rows[#rows+1]=e end
            end
        end
        return rows
    end)
    story.search:SetScript("OnTextChanged",function() if storyList then storyList.page=1;T:Refresh() end end)
    story.action=btn(story,"Link selected",8,-461,157,function()
        local e=storyList:Entry()
        if not e then B.status("Select an entry first.");return end
        if story.mode=="Browse" then
            if not Q.RP.resolve(e.data) then B.status("Source no longer available.");return end
            local c=D.context(B.getContext());c.link=D.ref(e.data);B.setContext(c);B.setContextFilter(nil)
            B.status("Linked current composition. Save it in Scenes.");T:Refresh()
        else
            if T.confirm~="storyload:"..tostring(e.key) then T.confirm="storyload:"..tostring(e.key);B.status("Click Load again to replace the stage.");return end
            T.confirm=nil;B.loadScene(e.data)
        end
    end)
    story.secondary=btn(story,"Open source",181,-461,156,function()
        if story.mode=="Board" then
            local e=storyList:Entry()
            if not e then B.status("Select a saved scene.");return end
            local n=boardIndex(e.name)
            if n then table.remove(lib().storyboard,n)
            elseif #lib().storyboard<40 then lib().storyboard[#lib().storyboard+1]=e.name end
            T:Refresh()
        else
            local e=storyList:Entry()
            local ref=story.mode=="Browse" and e and e.data or filterRef()
            local ok,err=Q.RP.open(ref)
            if ok then B.leaveForCompanion() else B.status(err or "Source unavailable.") end
        end
    end)
    story.prev=btn(story,"Move up",8,-495,105,function()
        local e=storyList:Entry();local i=e and boardIndex(e.name)
        if i and i>1 then local l=lib().storyboard;l[i],l[i-1]=l[i-1],l[i];T:Refresh() end
    end)
    story.next=btn(story,"Move down",120,-495,105,function()
        local e=storyList:Entry();local i=e and boardIndex(e.name);local l=lib().storyboard
        if i and i<#l then l[i],l[i+1]=l[i+1],l[i];T:Refresh() end
    end)
    btn(story,"Unlink",232,-495,105,function()
        local c=D.context(B.getContext());c.link=nil;B.setContext(c);B.setContextFilter(nil);T:Refresh();B.status("Unlinked current composition. Save scene to retain.")
    end)
    story.linkFilter=btn(story,"Link companion source",8,-529,329,function()
        local ref=B.getContextFilter()
        if not ref or not Q.RP.resolve(ref) then B.status("Open a source from Quill/Campfire or choose Browse.");return end
        local c=D.context(B.getContext());c.link=D.ref(ref);B.setContext(c);B.setContextFilter(nil);T:Refresh();B.status("Linked current composition. Save a named scene.")
    end)
    function T:ShowLinked() setStoryMode("Linked") end
    story.hint=label(story,"",8,-564,329)

    local tracks=page("Tracks")
    header(tracks,"INDEPENDENT SEQUENCER / ABSOLUTE SECONDS",0)
    tracks.name="Camera";tracks.cut=false
    local trackList
    local function cycleTrack(delta)
        local idx=1;for i,n in ipairs(D.trackNames) do if n==tracks.name then idx=i end end
        tracks.name=D.trackNames[(idx-1+delta)%#D.trackNames+1]
        trackList.page=1;trackList.selected=nil;T:Refresh()
    end
    btn(tracks,"<",8,-24,45,function() cycleTrack(-1) end)
    tracks.trackName=btn(tracks,"Camera",61,-24,223,function() cycleTrack(1) end)
    btn(tracks,">",292,-24,45,function() cycleTrack(1) end)
    label(tracks,"Time (0-120s)",8,-63,100)
    tracks.time=edit(tracks,"0",112,-58,80,8)
    tracks.cutBtn=btn(tracks,"Interpolate",200,-58,137,function() tracks.cut=not tracks.cut;T:Refresh() end)
    btn(tracks,"Record / update key",8,-91,210,function()
        B.trackRecord(tracks.name,tracks.time:GetText(),tracks.cut)
    end)
    btn(tracks,"Go to time",226,-91,111,function() B.trackScrub(tracks.time:GetText()) end)
    trackList=makeList(tracks,-128,9,function()
        local rows={}
        for _,k in ipairs(B.getTimeline()[tracks.name] or {}) do
            rows[#rows+1]={key=k.time,label=("%.1fs  |  %s"):format(k.time,k.cut and "Cut" or "Key"),data=k}
        end
        return rows
    end,function(e) tracks.time:SetText(tostring(e.data.time));tracks.cut=e.data.cut end)
    btn(tracks,"Delete key",8,-404,157,function() if trackList:Entry() then B.trackDelete(tracks.name,trackList.selected) end end)
    btn(tracks,"Clear track",181,-404,156,function()
        if T.confirm~="cleartrack:"..tracks.name then T.confirm="cleartrack:"..tracks.name;B.status("Click Clear track again.");return end
        T.confirm=nil;B.trackClear(tracks.name)
    end)
    tracks.state=label(tracks,"",8,-443,329)
    slider(tracks,"Scrub all tracks","fraction",8,-466,0,1,.01,B.trackState,B.trackFraction)
    btn(tracks,"Play tracks",181,-470,156,function() B.trackPlay(false) end)
    btn(tracks,"Stop tracks",8,-508,157,B.trackStop)
    btn(tracks,"Clean playback",181,-508,156,function() B.trackPlay(true) end)
    label(tracks,"Edit a value elsewhere, return here and record it at a time. Camera, light, atmosphere, captions and each cast slot have their own keys. Director's smoothing and loop settings also apply.",8,-545,329)

    local lens=page("Lens")
    header(lens,"SUBJECT TRACKING & COMPOSITION TEMPLATES",0)
    lens.follow=btn(lens,"Follow selected",8,-24,157,function()
        local t=B.getTracking();B.setTracking(B.selected(),t.height,t.smooth)
    end)
    btn(lens,"Stop tracking",181,-24,156,function() local t=B.getTracking();B.setTracking(0,t.height,t.smooth) end)
    slider(lens,"Tracking height","height",8,-65,0,3,.05,B.getTracking,function(_,v)
        local t=B.getTracking();B.setTracking(t.slot,v,t.smooth)
    end)
    lens.smooth=btn(lens,"Tracking: Smooth",181,-69,156,function() local t=B.getTracking();B.setTracking(t.slot,t.height,not t.smooth) end)
    label(lens,"Tracks a local stage actor's position while you edit. Track playback owns the camera until it stops.",8,-107,329)
    header(lens,"QUICK START SCENE TEMPLATES", -154)
    for i,e in ipairs(D.templates) do
        btn(lens,e[1],8,-178-(i-1)*30,329,function()
            if T.confirm~="template:"..i then T.confirm="template:"..i;B.status("Click again to replace stage with "..e[1]..".");return end
            T.confirm=nil;B.loadScene(D.template(e[2]))
        end)
    end
    header(lens,"COMIC / SPEECH PANELS (UP TO THREE)",-307)
    lens.bubble=1
    local function bubble() return B.getComic()[lens.bubble] or {text="",kind="Speech",x=.5,y=.75,width=.35,visible=false} end
    local function applyBubble(k,v)
        local b=D.copy(B.getComic());b[lens.bubble]=D.copy(bubble());b[lens.bubble][k]=v;B.setComic(b)
    end
    lens.slot=btn(lens,"Panel 1",8,-331,105,function() lens.bubble=lens.bubble%3+1;lens.lastBubble=nil;T:Refresh() end)
    lens.style=btn(lens,"Speech",120,-331,105,function()
        local b=bubble();applyBubble("kind",b.kind=="Speech" and "Thought" or b.kind=="Thought" and "Narration" or "Speech")
    end)
    lens.visible=btn(lens,"Show panel",232,-331,105,function() applyBubble("visible",not bubble().visible) end)
    lens.text=edit(lens,"",8,-363,329,120)
    btn(lens,"Apply text",8,-396,157,function()
        local b=D.copy(B.getComic());b[lens.bubble]=D.copy(bubble());b[lens.bubble].text=lens.text:GetText();b[lens.bubble].visible=true;B.setComic(b)
    end)
    btn(lens,"Clear panel",181,-396,156,function() local b=D.copy(B.getComic());b[lens.bubble]=nil;B.setComic(b) end)
    slider(lens,"Horizontal","x",8,-440,.12,.88,.01,bubble,applyBubble)
    slider(lens,"Vertical","y",181,-440,.12,.88,.01,bubble,applyBubble)
    slider(lens,"Panel width","width",8,-481,.18,.60,.01,bubble,applyBubble)
    label(lens,"Each panel is saved locally. Use your storyboard to capture successive comic frames. Export codes omit speech and captions.",8,-535,329)

    local share=page("Share")
    header(share,"PORTABLE STUDIO PACKAGES / PRESETS",0)
    local X=Q.Exchange
    share.kind="Scene"
    local shareList
    share.kindButton=btn(share,"Scene",8,-28,105,function()
        local i=1;for n,k in ipairs(X.kinds) do if k==share.kind then i=n%#X.kinds+1 end end
        share.kind=X.kinds[i];shareList.page=1;shareList.selected=nil;T:Refresh()
    end)
    share.name=edit(share,"",120,-28,217,44)
    local function currentData()
        if share.kind=="Scene" then return B.saveScene()
        elseif share.kind=="Template" then return D.template(B.saveScene())
        elseif share.kind=="Pose" then local a=B.current();return a and D.pose(a)
        elseif share.kind=="Prop" then local a=B.current();return a and a.prop and D.actor(a)
        elseif share.kind=="Camera" then return D.camera(B.getCamera())
        elseif share.kind=="Lighting" then return D.light(B.getLight())
        elseif share.kind=="Wardrobe" then local a=B.current();return a and {outfit=D.copy(a.outfit),sheathed=a.sheathed} end
    end
    btn(share,"Save current preset",8,-61,157,function()
        local d=currentData()
        if not d then B.status("Select a valid actor or prop.");return end
        save(lib()[X.libraries[share.kind]],share.name:GetText(),d)
    end)
    btn(share,"Export current",181,-61,156,function()
        local code,msg=X.encode(share.kind,share.name:GetText(),currentData())
        if not code then B.status(msg);return end
        share.code:SetText(code);share.code:SetFocus();share.code:HighlightText();B.status("Copy selected QH1 code (Ctrl+C). Local RP links and identities omitted.")
    end)
    share.code=Q.scrollBox(share,8,-98,329,108,100013,false,true)
    share.code:HookScript("OnTextChanged",function() share.confirmCode=nil end)
    btn(share,"Select code",8,-215,105,function() share.code:SetFocus();share.code:HighlightText() end)
    btn(share,"Import code",120,-215,105,function()
        local code=share.code:GetText()
        local p,err=X.decode(code)
        if not p then B.status(err);return end
        if share.confirmCode~=code then
            share.confirmCode=code;B.status("Import "..p.kind..": "..p.name..". Click Import again to save a new copy.");return
        end
        share.confirmCode=nil
        local ok,e=X.import(Q:DB(),code);B.status(ok or e);if ok then share.kind=p.kind;shareList.page=1;T:Refresh() end
    end)
    btn(share,"Clear code",232,-215,105,function() share.confirmCode=nil;share.code:SetText("") end)
    header(share,"SAVED ENTRIES OF SELECTED TYPE",-251)
    shareList=makeList(share,-276,7,function() return libraryRows(lib()[X.libraries[share.kind]]) end)
    btn(share,"Apply selected",8,-500,157,function()
        local e=shareList:Entry()
        if not e then B.status("Select a saved preset.");return end
        if share.kind=="Scene" or share.kind=="Template" then
            if T.confirm~="shareload:"..e.key then T.confirm="shareload:"..e.key;B.status("Click Apply again to replace stage.");return end
            T.confirm=nil;B.loadScene(share.kind=="Template" and D.template(e.data) or e.data)
        elseif share.kind=="Pose" then B.pose(e.data)
        elseif share.kind=="Prop" then B.addSnapshot(e.data)
        elseif share.kind=="Camera" then for k,v in pairs(D.camera(e.data)) do B.setCamera(k,v) end;B.refresh()
        elseif share.kind=="Lighting" then for k,v in pairs(D.light(e.data)) do B.setLight(k,v) end;B.refresh()
        elseif share.kind=="Wardrobe" then B.wardrobe(e.data) end
    end)
    btn(share,"Export selected",181,-500,156,function()
        local e=shareList:Entry()
        if not e then B.status("Select an entry.");return end
        local code,err=X.encode(share.kind,e.name,e.data)
        if code then share.code:SetText(code);share.code:SetFocus();share.code:HighlightText();B.status("Copy the QH1 code manually.") else B.status(err) end
    end)
    btn(share,"Delete preset",8,-533,329,function() removeSaved(lib()[X.libraries[share.kind]],shareList) end)
    label(share,"Packages are data only. No automatic messaging or source text. Imported target/base appearances may differ.",8,-563,329)

    -- Compact, optional in-client tutorial. Never appears in a clean capture.
    local tips={
        {"1 / What is Actor Stage?","A private local model preview, not the live world. Self is your preview model. Actors: add Self, Target, Pet or a creature display ID (a model identifier). Try duplicating Self in Cast. Nothing changes your actual character."},
        {"2 / Place your cast","Select a numbered slot. X/Y/Z move depth, sideways and height; R rotates, S scales. Edit handles or numeric nudges position models. Lock protects placement. Move the duplicate sideways to check."},
        {"3 / Pose and dress","Poses: search an animation and apply it. Actors: adjust speed and starting offset, then Freeze actor. Play all resumes. Cast previews gear without changing actual equipment. Props uses known model IDs or paths."},
        {"4 / Light and background","Backdrops chooses a local image. Lighting adjusts model light and color. Effects adds local atmosphere. These are not world weather or shaders. Try a neutral light and a dark backdrop."},
        {"5 / Frame and save","Director adjusts orbit, distance and Aim height. Lens follows an actor or uses a template. Cards and Lens add titles, speech and guides. Scenes: name and Save scene. Save before leaving the stage."},
        {"6 / Animate a camera","Director keys store camera views; travel time is from the previous key. Record two camera views, then Play. Clean preview hides controls. Stop before editing. This is not video recording."},
        {"7 / Independent tracks","Tracks uses absolute times. Record Camera at 0 and 4 seconds, Actor 1 at 0 and 2. Play tracks: actor reaches its destination first. A hard cut holds the earlier value until the destination time."},
        {"8 / Link a story","Story: link a saved Quill or permitted Campfire record, then save in Scenes. Storyboard orders visual beats. Cards can use cached TRP3 identity. Companions are optional; private tales are excluded."},
        {"9 / Share or keep local","Share copies portable QH1 packages; paste and review before importing, then apply explicitly. Scene/template exports omit local links and identity cards. Keep local saved data secure."},
        {"10 / Capture and recover","Capture clean stage hides controls and guides. Screenshots go to WoW Screenshots. Escape closes stage; save first. /qh default restores normal HUD when safe. If a model fails, try Self. Photo Studio is separate."},
    }
    local help=CreateFrame("Frame",nil,window,"BackdropTemplate")
    help:SetSize(550,305);help:SetPoint("CENTER",window,"CENTER",-140,35);help:SetFrameLevel(window:GetFrameLevel()+20)
    help:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    help:SetBackdropColor(.035,.055,.065,.98);help:SetBackdropBorderColor(.45,.72,.68,1);help:EnableMouse(true)
    help:Hide()
    local ht=label(help,"",20,-20,510,"GameFontNormalLarge")
    local hb=label(help,"",20,-57,510,"GameFontHighlight")
    local step=1
    local function updateHelp() ht:SetText(tips[step][1]);hb:SetText(tips[step][2]) end
    btn(help,"Previous",20,-258,145,function() step=math.max(1,step-1);updateHelp() end)
    btn(help,"Next",195,-258,145,function() step=math.min(#tips,step+1);updateHelp() end)
    btn(help,"Close guide",375,-258,155,function() help:Hide() end)
    local helpButton=btn(window,"Quick guide",998,-10,103,function()
        if help:IsShown() then help:Hide() else updateHelp();help:Show() end
    end)

    function T:Refresh()
        if not self.active or self.sync then return end
        self.sync=true
        local a,i=B.current(),B.selected()
        for name,p in pairs(self.pages) do
            if name~="Actors" and p.slots then
                p.actorLabel:SetText(("SLOT %d / %s"):format(i,a and a.name or "Empty"))
                for j,b in ipairs(p.slots) do
                    local actor=B.actors()[j]
                    b:SetText(tostring(j)..(actor and (actor.hidden and " x" or actor.paused and " ||" or " *") or " -"))
                    if i==j then b:LockHighlight() else b:UnlockHighlight() end
                end
            end
        end
        if cast.lastActor~=a or (a and cast.lastName~=a.name) then
            cast.rename:SetText(a and a.name or "");cast.lastActor=a;cast.lastName=a and a.name
        end
        cast.visible:SetText(a and a.hidden and "Show actor" or "Hide actor")
        cast.sheathe:SetText(a and not a.sheathed and "Sheathe weapons" or "Draw weapons")
        cast.source:SetText(a and ("Source: "..a.kind.." / "..tostring(a.value)..(a.prop and " (prop)" or "")) or "No actor selected.")
        local id=B.getFileID()
        cast.fileID:SetText(id and ("Model file ID: "..id) or "")
        cast.operations:SetText(a and ("Outfit edits: "..#a.outfit.." / 20") or "")
        modeBtn:SetText(poseMode)
        lights.toggle:SetText(B.getLight().enabled and "Disable light" or "Enable light")
        local bg=B.getBackdrop()
        for name,b in pairs(backs.buttons) do if name==bg.name then b:LockHighlight() else b:UnlockHighlight() end end
        local portraitName;for _,v in ipairs(D.portraitBackdrops) do if v[1]==bg.name then portraitName=v[1];break end end;backs.portrait:SetText(portraitName and ("Portrait: "..portraitName.." >") or "Portrait backgrounds >")
        if backs.lastPath~=bg.path then backs.path:SetText(bg.path);backs.lastPath=bg.path end
        local smooth,loop,playing=B.getPlayback()
        director.ease:SetText(smooth and "Smooth" or "Linear");director.loop:SetText(loop and "Loop: on" or "Loop: off")
        director.play:SetText(playing and "Stop path" or "Play path")
        editor.lock:SetText(a and a.locked and "Unlock actor" or "Lock actor")
        editor.group:SetText("Group: "..(a and a.group>0 and a.group or "None"))
        actorList.selected=i
        if effects.lastActor~=a or effects.lastVisual~=(a and a.visual) then
            effects.visual:SetText(tostring(a and a.visual or 0));effects.lastActor=a;effects.lastVisual=a and a.visual
        end
        local ff=B.getFinish()
        effects.atmos:SetText("Atmosphere: "..ff.atmosphere)
        cards.film:SetText("Film: "..ff.look);cards.ratio:SetText("Frame: "..ff.ratio);cards.guide:SetText("Guide: "..ff.guide)
        local cx=B.getContext()
        if cards.lastContext~=cx then
            cards.title:SetText(cx.title);cards.subtitle:SetText(cx.subtitle);cardStyle=cx.style;cards.style:SetText(cardStyle);cards.lastContext=cx
        end
        tracks.trackName:SetText(tracks.name)
        tracks.cutBtn:SetText(tracks.cut and "Hard cut" or "Interpolate")
        local ts=B.trackState()
        tracks.state:SetText(("%.1fs / %.1fs  %s"):format(ts.time,D.trackEnd(B.getTimeline()),ts.playing and "Playing" or ""))
        local tr=B.getTracking()
        lens.follow:SetText(tr.slot>0 and ("Following slot "..tr.slot) or "Follow selected")
        lens.smooth:SetText(tr.smooth and "Tracking: Smooth" or "Tracking: Instant")
        local bu=bubble()
        lens.slot:SetText("Panel "..lens.bubble);lens.style:SetText(bu.kind);lens.visible:SetText(bu.visible and "Hide panel" or "Show panel")
        if lens.lastSlot~=lens.bubble or lens.lastText~=bu.text then lens.text:SetText(bu.text);lens.lastSlot=lens.bubble;lens.lastText=bu.text end
        share.kindButton:SetText(share.kind)
        if self.page=="Story" then
            story.kindButton:SetText(story.kind)
            story.connection:SetText(Q.RP.status())
            local ref=B.getContextFilter() or cx.link
            local resolved=ref and Q.RP.resolve(ref)
            story.sourceLabel:SetText(ref and (resolved and ((B.getContextFilter() and "Browsing: " or "Linked: ")..resolved.title) or "Source unavailable / permission changed") or "No source linked to current stage.")
            story.action:SetText(story.mode=="Browse" and "Link selected" or "Load selected")
            story.secondary:SetText(story.mode=="Board" and "Add / remove board" or "Open source")
            if story.mode=="Board" then story.prev:Show();story.next:Show() else story.prev:Hide();story.next:Hide() end
            if B.getContextFilter() then story.linkFilter:Show() else story.linkFilter:Hide() end
            story.hint:SetText(story.mode=="Browse" and "Choose source, Link, then save scene. Only metadata is kept." or story.mode=="Linked" and "Saved compositions for this source. Load twice to open." or "Add saved scenes to board; move them to set narrative order.")
        end
        for _,s in ipairs(self.sliders) do if s.owner==self.pages[self.page] then local v=s.get()[s.key];s.widget:SetValue(v);s.value:SetText(s.fmt:format(v)) end end
        for _,l in ipairs(self.lists) do if l.owner==self.pages[self.page] then l:Refresh() end end
        self.status:SetText(B.lastStatus())
        self.sync=false
    end
    function T:Switch(name)
        self.page=name;self.confirm=nil;share.confirmCode=nil;share.code:ClearFocus();help:Hide()
        self:Restore();B.refresh()
    end
    function T:Hide()
        self.active=false
        help:Hide();helpButton:Hide();share.code:ClearFocus()
        for _,p in pairs(self.pages) do p:Hide() end
        self.tray:Hide();self.footer:Hide()
    end
    function T:Restore()
        self.active=true
        helpButton:Show();self.tray:Show()
        for name,p in pairs(self.pages) do
            if name==self.page then p:Show();self.tabs[name]:LockHighlight() else p:Hide();self.tabs[name]:UnlockHighlight() end
        end
        if self.page=="Actors" then self.footer:Hide() else self.footer:Show() end
        self:Refresh()
    end
    return T
end
