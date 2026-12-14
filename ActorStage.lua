-- Actor Stage: entirely local models rendered in an addon-owned ModelScene.
-- No live-world actor references are altered. All controls are feature-detected.
local _,Q=...
local window,view,scene,controls,driver
local actors={}
local selected=1
local D=Q.StageData
local MAX_ACTORS=D.MAX_ACTORS
local camera=D.camera()
local lighting=D.light()
local background=D.backdrop()
local context=D.context()
local finish=D.finish()
local fx,linkedSource,companionDraft
local undoStack,redoStack={},{}
local sceneSnapshot,loadScene
local lastSliderEdit,lastSliderKey
local inRestore=false
local function same(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function push(stack,s)
    if not s or (stack[#stack] and same(stack[#stack],s)) then return end
    stack[#stack+1]=s
    if #stack>20 then table.remove(stack,1) end
end
local function remember(key)
    if inRestore or not sceneSnapshot then return end
    local now=GetTime and GetTime() or 0
    if key and lastSliderKey==key and now-(lastSliderEdit or 0)<.4 then lastSliderEdit=now;return end
    lastSliderKey,lastSliderEdit=key,now
    push(undoStack,sceneSnapshot());redoStack={}
end
local keyframes={}
local timeline,tracking,comic={},D.tracking(),{}
local trackPlayback,trackTime=nil,0
local gizmo
local scrubValue=0
local easing,loop=true,false
local playing=nil
local tools,backgroundTexture
local lastStatus="Ready. Add your character or a target."
local pendingModels={}
local layoutNormal
local function stopDirector(restore)
    local clean=(playing and playing.clean) or (trackPlayback and trackPlayback.clean)
    playing=nil;trackPlayback=nil
    if clean and restore~=false and window and window:IsShown() and layoutNormal then layoutNormal() end
end
local capturePhase,captureAt=nil,nil
local buildFailed,syncing=false,false
local function invoke(fn,...)
    if type(fn)~="function" then return false end
    local ok,a=pcall(fn,...)
    if not ok or (type(issecretvalue)=="function" and issecretvalue(a)) or a==false then return false end
    return true,a
end
local function call(obj,key,...)
    if not obj then return false end
    return invoke(obj[key],obj,...)
end
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    if ok and not (type(issecretvalue)=="function" and issecretvalue(v)) then return v end
end
local function clamp(v,low,high)
    v=tonumber(v)
    if not v or v~=v then return low end
    return math.max(low,math.min(high,v))
end
local function clock() return read(GetTime) or 0 end
local function combat() return Q:SafetyActive() end
local function status(msg)
    lastStatus=msg
    if controls and controls.status then controls.status:SetText(msg) end
    if tools and tools.status then tools.status:SetText(msg) end
end
local function current() return actors[selected] end
local function label(parent,text,font,x,y)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);f:SetText(text)
    return f
end
local function button(parent,text,x,y,w,h,fn)
    local b=(Q.newButton and Q.newButton(parent) or CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"))
    b:SetSize(w,h);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y);b:SetText(text);b:SetScript("OnClick",fn)
    return b
end
local function backdrop(f,color)
    f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    f:SetBackdropColor(color[1],color[2],color[3],1)
    f:SetBackdropBorderColor(.27,.46,.46,1)
end
local looks={
    Neutral={ambient=.60,intensity=.94,r=1,g=.93/.94,b=.90/.94},
    Amber={ambient=.60,intensity=1,r=1,g=.82,b=.59},
    Moon={ambient=.60,intensity=1,r=.67,g=.83,b=1},
    Black={ambient=.30,intensity=.92,r=.87/.92,g=.87/.92,b=1},
}
local function renderLight()
    local l=lighting
    call(scene,"SetLightVisible",l.enabled)
    if Enum and Enum.ModelLightType and Enum.ModelLightType.Directional then
        call(scene,"SetLightType",Enum.ModelLightType.Directional)
    end
    local y,p=math.rad(l.yaw),math.rad(l.pitch)
    call(scene,"SetLightDirection",math.cos(y)*math.cos(p),math.sin(y)*math.cos(p),math.sin(p))
    call(scene,"SetLightAmbientColor",l.ambient*l.r,l.ambient*l.g,l.ambient*l.b)
    call(scene,"SetLightDiffuseColor",l.intensity*l.r,l.intensity*l.g,l.intensity*l.b)
end
local function applyLight(name)
    if not looks[name] then return end
    lighting=D.light(looks[name]);renderLight()
    if tools then tools:Refresh() end
end
local function renderBackdrop()
    for _,item in ipairs(D.backdrops) do
        if item[1]==background.name then
            view:SetBackdropColor(item[3],item[4],item[5],1)
            local path=item[2] and ("Interface\\AddOns\\QuietHorizon\\Media\\"..(item[6] or "Stage").."-"..item[2]..".tga")
            if item[1]=="Custom" and background.path~="" then path=background.path end
            if path then
                local ok=call(backgroundTexture,"SetTexture",path)
                if ok then
                    if item[6]=="Portrait" and backgroundTexture.SetTexCoord then
                        local tw,th,side=item[7],item[8],item[9];local w,h=view:GetWidth(),view:GetHeight()
                        if w>0 and h>0 then local ratio=w/h;local cw,ch=tw,th;if tw/th>ratio then cw=th*ratio else ch=tw/ratio end;local x,y=(tw-cw)/2,(th-ch)/2;backgroundTexture:SetTexCoord(x/side,(x+cw)/side,y/side,(y+ch)/side) end
                    elseif backgroundTexture.SetTexCoord then backgroundTexture:SetTexCoord(0,1,0,1) end
                    backgroundTexture:SetVertexColor(background.r,background.g,background.b,1);backgroundTexture:Show()
                else backgroundTexture:Hide();status("Backdrop texture not available.") end
            else backgroundTexture:Hide() end
            break
        end
    end
end
local function aimCamera()
    local a,p=math.rad(camera.yaw),math.rad(camera.pitch)
    local cx,cy,cz=math.cos(a)*math.cos(p),math.sin(a)*math.cos(p),math.sin(p)
    local fx,fy,fz=-cx,-cy,-cz
    local rx,ry,rz=-math.sin(a),math.cos(a),0
    local ux,uy,uz=ry*fz-rz*fy,rz*fx-rx*fz,rx*fy-ry*fx
    local r=math.rad(camera.roll or 0)
    local cr,sr=math.cos(r),math.sin(r)
    rx,ry,rz,ux,uy,uz=rx*cr+ux*sr,ry*cr+uy*sr,rz*cr+uz*sr,ux*cr-rx*sr,uy*cr-ry*sr,uz*cr-rz*sr
    local positionOK=call(scene,"SetCameraPosition",camera.panX+camera.dist*cx,camera.panY+camera.dist*cy,camera.height+camera.dist*cz)
    local orientationOK=call(scene,"SetCameraOrientationByAxisVectors",fx,fy,fz,rx,ry,rz,ux,uy,uz)
    if not orientationOK then orientationOK=call(scene,"SetCameraOrientationByYawPitchRoll",a+math.pi,-p,r) end
    call(scene,"SetCameraNearClip",.05)
    call(scene,"SetCameraFarClip",60)
    call(scene,"SetCameraFieldOfView",math.rad(camera.fov))
    if not (positionOK and orientationOK) then status("Client camera controls unavailable.") end
end
local function renderFinish(clean)
    call(scene,"SetDesaturation",finish.look=="Monochrome" and 1 or finish.look=="Noir" and .7 or finish.look=="Sepia" and .35 or 0)
    if finish.fog>0 then
        call(scene,"SetFogColor",finish.fogR,finish.fogG,finish.fogB)
        call(scene,"SetFogNear",math.max(.05,2-finish.fog*1.9))
        call(scene,"SetFogFar",math.max(1,60-finish.fog*56))
    else call(scene,"ClearFog") end
    if fx then fx:Refresh(finish,context,clean,comic) end
end
local function applyEffects(a)
    if not a then return end
    call(a.model,"SetAlpha",a.alpha)
    call(a.model,"SetDesaturation",a.saturation)
    call(a.model,"SetParticleOverrideScale",a.particles)
    call(a.model,"SetSpellVisualKit",a.visual>0 and a.visual or nil,false)
end
local function transform(a)
    if not a then return end
    -- Stage depth is X, lateral placement is Y, and vertical height is Z.
    local ok=call(a.model,"SetPosition",a.depth,a.x,a.z)
    call(a.model,"SetYaw",math.rad(a.yaw))
    call(a.model,"SetPitch",math.rad(a.pitch))
    call(a.model,"SetRoll",math.rad(a.roll))
    call(a.model,"SetScale",a.scale)
    if not ok then status("Actor positioning refused by client.") end
end
local function changeTransform(a,k,v)
    if not a or a.locked then status("Selected actor is locked.");return end
    local old=a[k]
    local delta=v-old
    local bounds={x={-6,6},depth={-6,6},z={-3,5},scale={.25,2.5},yaw={-180,180},pitch={-90,90},roll={-180,180}}
    if not bounds[k] then return end
    a[k]=v;transform(a)
    if a.group>0 then
        for _,other in pairs(actors) do
            if other~=a and other.group==a.group and not other.locked then
                if k=="yaw" then
                    local dx,dy=other.depth-a.depth,other.x-a.x
                    local rad=math.rad(delta)
                    other.depth=clamp(a.depth+dx*math.cos(rad)-dy*math.sin(rad),-6,6)
                    other.x=clamp(a.x+dx*math.sin(rad)+dy*math.cos(rad),-6,6)
                    other.yaw=(other.yaw+delta+180)%360-180
                elseif k=="scale" then
                    local ratio=v/math.max(.25,old)
                    other.depth=clamp(a.depth+(other.depth-a.depth)*ratio,-6,6)
                    other.x=clamp(a.x+(other.x-a.x)*ratio,-6,6)
                    other.z=clamp(a.z+(other.z-a.z)*ratio,-3,5)
                    other.scale=clamp(other.scale*ratio,.25,2.5)
                else other[k]=clamp(other[k]+delta,bounds[k][1],bounds[k][2]) end
                transform(other)
            end
        end
    end
end
local function animation(a)
    if not a then return end
    if a.paused then call(a.model,"SetPaused",false,false) end
    if not call(a.model,"SetAnimation",a.anim,a.variation,a.speed,a.offset) then
        if a.paused then call(a.model,"SetPaused",true,false) end
        status("Animation unavailable or rejected by this model.")
        return false
    end
    -- false prevents affecting other model scenes or global presentation.
    if a.paused then
        if not call(a.model,"SetPaused",true,false) then a.paused=false;status("Pause unavailable.") end
    end
    return true
end
local function pause(a,paused)
    if not a then return false end
    if call(a.model,"SetPaused",paused,false) then a.paused=paused;return true end
    status("This client/model does not support local animation pause.")
    return false
end
local function refresh()
    if not controls then return end
    syncing=true
    local a=current()
    for i,b in ipairs(controls.slots) do
        local item=actors[i]
        b:SetText(item and tostring(i)..(item.hidden and " x" or item.paused and " ||" or " *") or tostring(i).." -")
        if i==selected then b:LockHighlight() else b:UnlockHighlight() end
    end
    controls.actorName:SetText(a and ("Slot "..selected.."  /  "..a.name) or ("Slot "..selected.."  /  Empty"))
    for _,s in pairs(controls.sliders) do
        local k=s.key
        local v=s.kind=="camera" and camera[k] or (a and a[k])
        if v~=nil then s.slider:SetValue(v);s.value:SetText(s.format(v)) end
        if s.kind=="camera" or a then s.slider:Enable() else s.slider:Disable();s.value:SetText("-") end
    end
    controls.anim:SetText(a and tostring(a.anim) or "0")
    controls.variation:SetText(a and tostring(a.variation) or "0")
    controls.freeze:SetText(a and a.paused and "Resume actor" or "Freeze actor")
    syncing=false
    if tools then tools:Refresh() end
end
local function getFree()
    for i=1,MAX_ACTORS do if not actors[i] then return i end end
end
-- Native actors cannot always be destroyed, so reuse the allocated scene slots.
local pool={}
local function obtain(index)
    if pool[index] then return pool[index] end
    local function create(...)
        local _,before=call(scene,"GetNumActors")
        local ok,a=call(scene,"CreateActor",...)
        if ok then
            if a then return a end
            local _,after=call(scene,"GetNumActors")
            if type(after)=="number" and type(before)=="number" and after>before then
                local found,result=call(scene,"GetActorAtIndex",after)
                if found then return result end
            end
        end
    end
    -- Standard client creation accepts an explicit name and optional template.
    local a=create("QuietHorizonLocalActor"..index,"ModelSceneActorTemplate")
    if not a then a=create() end
    if not a then return nil end
    pool[index]=a
    return a
end
local function clearActor(i)
    local a=actors[i]
    if a then
        call(a.model,"SetPaused",false,false);call(a.model,"Hide");call(a.model,"ClearModel")
        actors[i]=nil
    end
    pendingModels[i]=nil
end
local function applyOutfit(a)
    local failures=0
    for _,e in ipairs(a.outfit or {}) do
        local ok,result
        if e.op=="try" then
            local item=e.item:match("^%d+$") and ("item:"..e.item) or e.item
            ok,result=call(a.model,"TryOn",item,e.hand,e.enchant)
            if ok and Enum and Enum.ItemTryOnReason and Enum.ItemTryOnReason.Success~=nil and result~=nil then
                ok=result==Enum.ItemTryOnReason.Success
            end
        elseif e.op=="remove" then ok=call(a.model,"UndressSlot",e.slot)
        elseif e.op=="undress" then ok=call(a.model,"Undress",true) end
        if not ok then failures=failures+1 end
    end
    call(a.model,"SetSheathed",a.sheathed,false)
    if failures>0 then status("Some outfit operations were refused by this model.") end
end
local function loadActor(data,index,restoring)
    if combat() then status("Add actors outside combat.");return false end
    if not index or actors[index] then return false end
    local a=D.actor(data)
    if not a then status("Invalid actor source.");return false end
    local model=obtain(index)
    if not model then status("ModelScene actor creation is unavailable in this client.");return false end
    call(model,"SetPaused",false,false);call(model,"ClearModel");call(model,"SetAutoDress",true)
    local ok,loaded
    if a.kind=="unit" then
        local exists=type(UnitExists)~="function" or read(UnitExists,a.value)==true
        local guid=read(UnitGUID,a.value)
        local same=not restoring or a.value=="player" or (a.guid and guid==a.guid)
        if exists and same and (Q.edition~="Retail" or a.value=="player" or type(guid)=="string") then
            ok,loaded=call(model,"SetModelByUnit",a.value,a.sheathed,true,false)
            if ok and loaded==true then a.guid=type(guid)=="string" and guid or nil end
        end
        if (not ok or loaded~=true) and restoring and a.fileID>0 then
            ok,loaded=call(model,"SetModelByFileID",a.fileID)
            if ok and loaded==true then a.kind,a.value,a.guid="file",a.fileID,nil;status("Restored base model only; unit appearance unavailable.") end
        end
    elseif a.kind=="display" then ok,loaded=call(model,"SetModelByCreatureDisplayID",a.value,false)
    elseif a.kind=="path" then ok,loaded=call(model,"SetModelByPath",a.value)
    else ok,loaded=call(model,"SetModelByFileID",a.value) end
    if not ok or loaded~=true then
        call(model,"Hide");call(model,"ClearModel");status("Model unavailable or unit identity restricted by client.");return false
    end
    a.model=model;actors[index]=a;selected=index
    call(model,a.hidden and "Hide" or "Show")
    transform(a)
    local ready,loadedNow=call(model,"IsLoaded")
    -- An asynchronously loaded actor receives its outfit and pose once ready.
    if type(model.IsLoaded)=="function" and (not ready or loadedNow~=true) then
        pendingModels[index]={deadline=clock()+8,actor=a}
    else
        applyOutfit(a);animation(a);pause(a,a.paused);applyEffects(a)
    end
    return true
end
local function addActor(kind,value,prop,name)
    if combat() then status("Add actors outside combat.");return end
    local index=getFree()
    if not index then status("Eight actor/prop slots filled. Remove one first.");return end
    if kind=="unit" and type(UnitExists)=="function" and read(UnitExists,value)~=true then
        status("No accessible "..value.." is available.");return
    end
    if kind=="path" then
        value=D.modelPath(value)
        if not value then status("Enter a valid native M2 model path.");return end
    elseif kind~="unit" then
        value=tonumber(value)
        if not value or value<1 or value>100000000 then status("Enter a valid numeric model ID.");return end
        value=math.floor(value)
    end
    local n=name or (kind=="unit" and read(UnitName,value)) or (kind=="path" and value:match("([^\\]+)%.m2$")) or (kind=="display" and "Display " or "File ")..tostring(value)
    if type(n)~="string" then n=tostring(value) end
    local shift={0,-1.5,1.5,-3,3,-4.5,4.5,0}
    remember()
    local ok=loadActor({kind=kind,value=value,name=n,x=shift[index],prop=prop==true,paused=prop==true},index,false)
    if ok then refresh();status("Added local "..(prop and "prop" or "actor")..".") end
    return ok
end
local function removeActor()
    if not current() then return end
    remember();clearActor(selected);refresh();status("Preview actor removed.")
end
local function snapshotActor(a)
    local data=D.actor(a)
    local ok,id=call(a.model,"GetModelFileID")
    if ok and type(id)=="number" and id>0 then data.fileID=id end
    return data
end
local function duplicateActor()
    local a,i=current(),getFree()
    if not a then status("Select an actor first.");return end
    if not i then status("All eight slots are filled.");return end
    local data=snapshotActor(a)
    data.name=D.name(data.name.." copy","Actor copy");data.x=clamp(data.x+1,-6,6)
    -- Never silently copy a different currently targeted model.
    remember()
    if loadActor(data,i,true) then refresh();status("Duplicated actor and local pose (base model if needed).") end
end
local function setOutfit(op,item,hand,enchant)
    local a=current()
    if not a then status("Select an actor.");return end
    if #a.outfit>=D.MAX_OUTFIT then status("Outfit operation limit reached. Duplicate or reload a base actor.");return end
    local entry
    remember()
    if op=="try" then
        item=tostring(item or "")
        local link=item:match("|H(item:[^|]+)|h")
        if link then item=link end
        if #item>255 or not (item:match("^%d+$") or item:match("^item:%d+")) then status("Enter a numeric item ID or item link.");return end
        local input=item:match("^%d+$") and ("item:"..item) or item
        enchant=math.floor(D.num(enchant,0,0,10000000))
        enchant=enchant>0 and enchant or nil
        local ok,result=call(a.model,"TryOn",input,hand,enchant)
        if ok and Enum and Enum.ItemTryOnReason and Enum.ItemTryOnReason.Success~=nil and result~=nil then ok=result==Enum.ItemTryOnReason.Success end
        if not ok then status("Item preview refused or unavailable.");return end
        entry={op="try",item=item,hand=hand,enchant=enchant}
    elseif op=="remove" then
        local slot=tonumber(item)
        if not slot or slot<1 or slot>19 or slot%1~=0 then status("Enter an equipment slot number 1-19.");return end
        if not call(a.model,"UndressSlot",slot) then status("Slot removal unavailable.");return end
        entry={op="remove",slot=slot}
    elseif op=="undress" then
        if not call(a.model,"Undress",true) then status("Undress unavailable.");return end
        entry={op="undress"}
    end
    if entry then a.outfit[#a.outfit+1]=entry;status("Local outfit updated.");refresh() end
end
sceneSnapshot=function()
    local out={actors={},camera=camera,light=lighting,backdrop=background,keys=keyframes,easing=easing,loop=loop,context=context,finish=finish,timeline=timeline,tracking=tracking,comic=comic}
    for i,a in pairs(actors) do out.actors[i]=snapshotActor(a) end
    return D.scene(out)
end
loadScene=function(data)
    local snap=D.scene(data)
    stopDirector()
    local keep={}
    for i=1,MAX_ACTORS do
        local old,new=actors[i],snap.actors[i]
        if inRestore and old and new and old.kind==new.kind and old.value==new.value and old.guid==new.guid and same(old.outfit,new.outfit) then keep[i]=old
        else clearActor(i) end
    end
    camera,lighting,background,keyframes,easing,loop=snap.camera,snap.light,snap.backdrop,snap.keys,snap.easing,snap.loop
    context,finish=snap.context,snap.finish;scrubValue=0
    timeline,tracking,comic=snap.timeline,snap.tracking,snap.comic;trackTime=0
    local missed,loaded,fallback=0,0,0
    for i=1,MAX_ACTORS do
        local a=snap.actors[i]
        if a then
            if keep[i] then
                local old=keep[i]
                local model=old.model
                a.model=model;actors[i]=a;pendingModels[i]=nil
                transform(a)
                if old.anim~=a.anim or old.variation~=a.variation or old.speed~=a.speed or old.offset~=a.offset then animation(a) end
                pause(a,a.paused);call(model,"SetSheathed",a.sheathed,false);call(model,a.hidden and "Hide" or "Show");applyEffects(a);loaded=loaded+1
            elseif loadActor(a,i,true) then
                loaded=loaded+1
                if actors[i].kind~=a.kind then fallback=fallback+1 end
            else missed=missed+1 end
        end
    end
    selected=1;for i=1,MAX_ACTORS do if actors[i] then selected=i;break end end
    aimCamera();renderLight();renderBackdrop();renderFinish(false);refresh()
    status(("Loaded %d actor(s); %d unavailable, %d base-model fallback."):format(loaded,missed,fallback))
end
local function recordKey(duration,full,caption)
    local k={camera=D.camera(camera),duration=D.num(duration,3,0,30)}
    if full then
        k.actors={}
        for i,a in pairs(actors) do k.actors[i]=D.track(a) end
        k.light=D.light(lighting);k.caption=D.name(caption)
    end
    return D.key(k)
end
local function blend(a,b,t)
    return a+(b-a)*t
end
local function applyKey(k,discrete,from,t)
    if not k then return end
    if k.actors then
        for i,target in pairs(k.actors) do
            local a=actors[i]
            if a then
                local start=from and from.actors and from.actors[i] or target
                for _,f in ipairs({"x","depth","z","scale","pitch","alpha","saturation","particles"}) do a[f]=blend(start[f],target[f],t) end
                for _,f in ipairs({"yaw","roll"}) do a[f]=(start[f]+((target[f]-start[f]+180)%360-180)*t+180)%360-180 end
                transform(a);call(a.model,"SetAlpha",a.alpha);call(a.model,"SetDesaturation",a.saturation);call(a.model,"SetParticleOverrideScale",a.particles)
                if discrete then
                    local prevAnim,prevVar,prevSpeed,prevOffset,prevPause=a.anim,a.variation,a.speed,a.offset,a.paused
                    for f,v in pairs(D.pose(target)) do a[f]=v end
                    if a.anim~=prevAnim or a.variation~=prevVar or a.speed~=prevSpeed or a.offset~=prevOffset then animation(a) end
                    if a.paused~=prevPause then pause(a,a.paused) end
                    if a.visual~=target.visual then a.visual=target.visual;call(a.model,"SetSpellVisualKit",a.visual>0 and a.visual or nil,false) end
                    a.hidden=target.hidden;call(a.model,a.hidden and "Hide" or "Show")
                end
            end
        end
    end
    if k.light then
        local start=from and from.light or k.light
        for _,f in ipairs({"yaw","pitch","ambient","intensity","r","g","b"}) do lighting[f]=blend(start[f],k.light[f],t) end
        if discrete then lighting.enabled=k.light.enabled end
        renderLight()
    end
    if discrete and k.caption~=nil then
        context.subtitle=k.caption;context.card=k.caption~="" or context.title~=""
        renderFinish(playing and playing.clean or false)
    end
end

local function trackValue(name)
    if name=="Camera" then return camera elseif name=="Light" then return lighting
    elseif name=="Atmosphere" then return finish elseif name=="Caption" then return context end
    local n=tonumber(name:match("^Actor (%d)$"));return n and actors[n] or nil
end
local function applyTimeline(time)
    trackTime=time
    for _,name in ipairs(D.trackNames) do
        local v=D.trackSample(name,timeline[name],time,easing)
        if v then
            if name=="Camera" then camera=v;aimCamera()
            elseif name=="Light" then if not same(lighting,v) then lighting=v;renderLight() end
            elseif name=="Atmosphere" then if not same(finish,v) then finish=v;renderFinish(trackPlayback and trackPlayback.clean or false) end
            elseif name=="Caption" then
                v.link=context.link
                if not same(context,v) then context=v;renderFinish(trackPlayback and trackPlayback.clean or false) end
            else
                local i=tonumber(name:match("^Actor (%d)$"))
                local a=actors[i]
                if a then
                    local old=D.track(a)
                    if not same(old,v) then
                        for k,x in pairs(v) do a[k]=x end
                        transform(a)
                        if old.anim~=a.anim or old.variation~=a.variation or old.speed~=a.speed or old.offset~=a.offset then animation(a) end
                        if old.paused~=a.paused then pause(a,a.paused) end
                        if old.alpha~=a.alpha then call(a.model,"SetAlpha",a.alpha) end
                        if old.saturation~=a.saturation then call(a.model,"SetDesaturation",a.saturation) end
                        if old.particles~=a.particles then call(a.model,"SetParticleOverrideScale",a.particles) end
                        if old.visual~=a.visual then call(a.model,"SetSpellVisualKit",a.visual>0 and a.visual or nil,false) end
                        if old.hidden~=a.hidden then call(a.model,a.hidden and "Hide" or "Show") end
                    end
                end
            end
        end
    end
end

local function slider(key,title,x,y,w,lo,hi,step,kind,fmt)
    local cap=label(controls,title,"GameFontHighlightSmall",x,y)
    local value=label(controls,"","GameFontNormalSmall",x+w-55,y)
    local s=CreateFrame("Slider",nil,controls)
    s:SetPoint("TOPLEFT",controls,"TOPLEFT",x,y-16);s:SetSize(w,14)
    s:SetOrientation("HORIZONTAL");s:SetMinMaxValues(lo,hi);s:SetValueStep(step);s:SetObeyStepOnDrag(true)
    local line=s:CreateTexture(nil,"BACKGROUND");line:SetColorTexture(.22,.31,.34,1)
    line:SetPoint("LEFT",s,"LEFT");line:SetPoint("RIGHT",s,"RIGHT");line:SetHeight(4)
    local thumb=s:CreateTexture(nil,"ARTWORK");thumb:SetColorTexture(.52,.80,.75,1);thumb:SetSize(10,14);s:SetThumbTexture(thumb)
    s:EnableMouse(true)
    local formatter=fmt or function(v) return ("%.1f"):format(v) end
    s:SetScript("OnValueChanged",function(_,v)
        value:SetText(formatter(v))
        if syncing then return end
        remember(kind..":"..key..":"..selected)
        if kind=="camera" then
            local wasPlaying=playing~=nil or trackPlayback~=nil;stopDirector();camera[key]=v;aimCamera()
            if wasPlaying then refresh() end
        else
            local a=current();if not a then return end
            if kind=="actor" then changeTransform(a,key,v)
            else a[key]=v end
        end
    end)
    controls.sliders[kind..":"..key]={key=key,slider=s,value=value,kind=kind,format=formatter}
end
local function numeric(parent,x,y,w,default)
    local e=Q.box(parent,x,y,w,23,8,false)
    e:SetNumeric(true)
    e:SetText(tostring(default))
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    return e
end
layoutNormal=function()
    window:SetScale(math.min(1,UIParent:GetWidth()/1140,UIParent:GetHeight()/780))
    window:ClearAllPoints();window:SetPoint("CENTER",UIParent,"CENTER")
    window:SetSize(1120,760)
    window:SetFrameStrata("DIALOG")
    view:ClearAllPoints();view:SetPoint("TOPLEFT",window,"TOPLEFT",14,-86)
    view:SetPoint("BOTTOMRIGHT",window,"BOTTOMLEFT",750,14)
    view:SetBackdropBorderColor(.27,.46,.46,1)
    window:SetBackdropBorderColor(.27,.46,.46,1)
    if tools then tools:Restore() else controls:Show() end
    window.title:Show()
    renderFinish(false)
end
local function finishCapture(msg)
    capturePhase,captureAt=nil,nil
    if window and window:IsShown() then layoutNormal();status(msg or "Capture requested.") end
end
local function fullStage()
    if gizmo then gizmo:Hide() end
    if tools then tools:Hide() else controls:Hide() end
    window.title:Hide()
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:SetScale(1);window:ClearAllPoints();window:SetPoint("CENTER",UIParent,"CENTER")
    window:SetSize(UIParent:GetWidth(),UIParent:GetHeight())
    view:ClearAllPoints();view:SetAllPoints(window);view:SetBackdropBorderColor(0,0,0,0)
    window:SetBackdropBorderColor(0,0,0,0)
    renderFinish(true)
end
local function capture()
    if combat() or capturePhase or not next(actors) then return end
    if type(Screenshot)~="function" then status("Screenshot API unavailable.");return end
    stopDirector()
    fullStage()
    capturePhase="settle";captureAt=clock()+.25
end
local function build()
    window=CreateFrame("Frame","QuietHorizonActorStage",UIParent,"BackdropTemplate")
    backdrop(window,{.042,.055,.068});window:EnableMouse(true);window:SetClampedToScreen(true)
    window:SetMovable(true);window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart",function(self) if not capturePhase and not (playing and playing.clean) and not (trackPlayback and trackPlayback.clean) then self:StartMoving() end end)
    window:SetScript("OnDragStop",window.StopMovingOrSizing)
    window:SetScript("OnMouseDown",function()
        if (playing and playing.clean) or (trackPlayback and trackPlayback.clean) then stopDirector();refresh();status("Clean preview stopped.") end
    end)
    window.title=label(window,"QUIET HORIZON  /  ACTOR STAGE","GameFontNormalLarge",18,-17)
    window.title:SetTextColor(.65,.88,.83)
    view=CreateFrame("Frame",nil,window,"BackdropTemplate")
    backdrop(view,{.045,.06,.075})
    backgroundTexture=view:CreateTexture(nil,"BACKGROUND")
    backgroundTexture:SetAllPoints(view)
    scene=CreateFrame("ModelScene",nil,view)
    scene:SetAllPoints(view)
    scene:EnableMouse(false)
    call(scene,"SetDrawLayer","ARTWORK")
    call(scene,"SetAllowOverlappedModels",true)
    fx=Q:BuildStageFX(view,scene)
    view:SetScript("OnSizeChanged",function() if fx then fx:Refresh(nil,nil,nil) end;if backgroundTexture then renderBackdrop() end end)
    controls=CreateFrame("Frame",nil,window)
    controls:SetSize(350,650);controls:SetPoint("TOPRIGHT",window,"TOPRIGHT",-12,-88)
    controls.slots={};controls.sliders={}
    label(controls,"LOCAL ACTORS & PROPS  /  MAXIMUM 8","GameFontNormalSmall",8,0)
    for i=1,MAX_ACTORS do
        local j=i
        controls.slots[i]=button(controls,tostring(i).." -",8+(i-1)*41.5,-20,40,22,function() selected=j;refresh() end)
    end
    button(controls,"+ Self",8,-49,80,22,function() addActor("unit","player") end)
    button(controls,"+ Target",91,-49,80,22,function() addActor("unit","target") end)
    button(controls,"+ Pet",174,-49,80,22,function() addActor("unit","pet") end)
    button(controls,"Remove",257,-49,80,22,removeActor)
    label(controls,"Creature display ID", "GameFontHighlightSmall",8,-80)
    local id=numeric(controls,125,-76,100,0)
    button(controls,"Add model",237,-76,100,23,function() addActor("display",id:GetText()) end)
    controls.actorName=label(controls,"","GameFontNormal",8,-109)
    controls.actorName:SetWidth(330)
    slider("x","Lateral Y",8,-134,156,-6,6,.1,"actor")
    slider("depth","Depth X",181,-134,156,-6,6,.1,"actor")
    slider("z","Height Z",8,-174,156,-3,5,.1,"actor")
    slider("scale","Scale",181,-174,156,.25,2.5,.05,"actor")
    slider("yaw","Yaw",8,-214,156,-180,180,5,"actor")
    slider("pitch","Pitch",181,-214,156,-90,90,5,"actor")
    slider("roll","Roll",8,-254,156,-180,180,5,"actor")
    button(controls,"Reset transform",181,-258,156,24,function()
        local a=current();if a and not a.locked then remember();a.x,a.depth,a.z,a.yaw,a.pitch,a.roll,a.scale=0,0,0,0,0,0,1;transform(a);refresh() end
    end)
    label(controls,"ANIMATION  /  LOCAL PREVIEW ONLY","GameFontNormalSmall",8,-296)
    label(controls,"ID", "GameFontHighlightSmall",8,-322)
    controls.anim=numeric(controls,28,-315,66,0)
    label(controls,"Var", "GameFontHighlightSmall",106,-322)
    controls.variation=numeric(controls,136,-315,43,0)
    button(controls,"Apply animation",187,-315,150,23,function()
        local a=current();if not a then return end
        remember()
        a.anim=math.floor(clamp(controls.anim:GetText(),0,3000))
        a.variation=math.floor(clamp(controls.variation:GetText(),0,100))
        animation(a);refresh()
    end)
    for i,entry in ipairs({{"Stand",0},{"Walk",4},{"Run",5},{"Attack",16}}) do
        local n=entry[2]
        button(controls,entry[1],8+(i-1)*83,-344,80,22,function()
            local a=current();if a then remember();a.anim,a.variation,a.offset=n,0,0;animation(a);refresh() end
        end)
    end
    slider("speed","Playback speed",8,-375,156,.1,2,.1,"anim")
    slider("offset","Offset (sec)",181,-375,156,0,15,.1,"anim")
    controls.freeze=button(controls,"Freeze actor",8,-415,105,23,function()
        local a=current();if a then remember();pause(a,not a.paused);refresh() end
    end)
    button(controls,"Freeze all",120,-415,105,23,function() remember();for _,a in pairs(actors) do pause(a,true) end;refresh() end)
    button(controls,"Play all",232,-415,105,23,function() remember();for _,a in pairs(actors) do pause(a,false) end;refresh() end)
    label(controls,"STAGE CAMERA & LIGHTING","GameFontNormalSmall",8,-452)
    slider("yaw","Orbit",8,-473,156,-180,180,5,"camera")
    slider("pitch","Elevation",181,-473,156,-45,45,5,"camera")
    slider("dist","Distance",8,-513,156,2,20,.25,"camera")
    slider("height","Aim height",181,-513,156,-1,5,.1,"camera")
    -- Separate keys avoid actor yaw/pitch overwriting camera yaw/pitch widgets.
    for i,name in ipairs({"Neutral","Amber","Moon","Black"}) do
        local n=name
        button(controls,n,8+(i-1)*83,-553,80,22,function() remember();applyLight(n) end)
    end
    controls.status=label(controls,"Ready. Add your character or a target.","GameFontHighlightSmall",8,-583)
    controls.status:SetWidth(330);controls.status:SetJustifyH("LEFT")
    button(controls,"Capture clean stage",8,-615,165,24,capture)
    button(controls,"Close stage",181,-615,156,24,function() Q:CloseActorStage() end)
    tools=Q:BuildStageTools(window,controls,{
        current=current,actors=function() return actors end,select=function(i) selected=i;refresh() end,
        getFileID=function() local a=current();if a then local ok,id=call(a.model,"GetModelFileID");if ok and type(id)=="number" then return id end end end,
        selected=function() return selected end,
        getContext=function() return context end,
        getComic=function() return comic end,
        setComic=function(data) remember();comic=D.comic(data);renderFinish(false);refresh() end,
        getTracking=function() return tracking end,
        setTracking=function(slot,height,smooth)
            remember();stopDirector();tracking=D.tracking({slot=slot,height=height,smooth=smooth})
            if tracking.slot>0 and not actors[tracking.slot] then tracking.slot=0;status("Select an existing actor first.") end
            refresh()
        end,
        getTimeline=function() return timeline end,
        trackRecord=function(name,t,cut)
            local v=trackValue(name)
            if not v then status("Select an existing actor for this track.");return end
            stopDirector();remember()
            local ok,msg=D.trackSet(timeline,name,t,v,cut);status(msg);refresh()
        end,
        trackDelete=function(name,t)
            local l=timeline[name];if not l then return end
            stopDirector();remember();for i,k in ipairs(l) do if k.time==t then table.remove(l,i);break end end
            if #l==0 then timeline[name]=nil end;refresh()
        end,
        trackClear=function(name)
            stopDirector();remember();timeline[name]=nil;trackTime=0;refresh()
        end,
        trackScrub=function(t)
            stopDirector();trackTime=D.num(t,0,0,120);applyTimeline(trackTime);refresh()
        end,
        trackState=function() return {time=trackTime,fraction=D.trackEnd(timeline)>0 and math.min(1,trackTime/D.trackEnd(timeline)) or 0,playing=trackPlayback~=nil} end,
        trackPlay=function(clean)
            if D.trackEnd(timeline)<=0 then status("Add an independent key after 0 seconds.");return end
            stopDirector();trackPlayback={start=clock(),clean=clean==true,last=-1};applyTimeline(0)
            refresh();status("Independent tracks playing.");if clean then fullStage() end
        end,
        trackStop=function() stopDirector();refresh();status("Independent sequencer stopped.") end,
        trackFraction=function(_,v)
            stopDirector();applyTimeline(v*D.trackEnd(timeline))
        end,
        setContext=function(c) remember();context=D.context(c);renderFinish(false) end,
        getContextFilter=function() return linkedSource end,
        setContextFilter=function(ref) linkedSource=D.ref(ref) end,
        getRPIdentity=function()
            local a=current()
            return a and a.kind=="unit" and Q.RP.identity(a.value,a.guid) or nil
        end,
        setEffect=function(k,v)
            local a=current();if not a then return end
            remember("fx:"..k..":"..selected);a[k]=v
            local methods={alpha="SetAlpha",saturation="SetDesaturation",particles="SetParticleOverrideScale"}
            if k=="visual" then
                if not call(a.model,"SetSpellVisualKit",a.visual>0 and a.visual or nil,false) then status("Spell visual kit refused or unavailable.") end
            elseif methods[k] then
                if not call(a.model,methods[k],v) then status("Actor effect unavailable.") end
            end
        end,
        toggleLock=function() local a=current();if a then remember();a.locked=not a.locked;refresh() end end,
        setGroup=function(n) local a=current();if a then remember();a.group=n;refresh() end end,
        nudge=function(k,d) local a=current();if a then
            remember("move:"..k..":"..selected)
            local ranges={x={-6,6},depth={-6,6},z={-3,5},yaw={-180,180},scale={.25,2.5},pitch={-90,90},roll={-180,180}}
            local r=ranges[k];if r then changeTransform(a,k,clamp(a[k]+d,r[1],r[2]));refresh() end
        end end,
        undo=function()
            local s=table.remove(undoStack)
            if not s then status("Nothing to undo.");return end
            push(redoStack,sceneSnapshot());inRestore=true;loadScene(s);inRestore=false;status("Undid stage edit.")
        end,
        redo=function()
            local s=table.remove(redoStack)
            if not s then status("Nothing to redo.");return end
            push(undoStack,sceneSnapshot());inRestore=true;loadScene(s);inRestore=false;status("Redid stage edit.")
        end,
        setFinish=function(data) remember("finish");finish=D.finish(data);renderFinish(false) end,
        getFinish=function() return finish end,
        focus=function()
            local a=current();if a then remember();stopDirector();camera.panX=a.depth;camera.panY=a.x;camera.height=clamp(a.z+a.scale,-1,5);aimCamera();refresh() end
        end,
        wardrobe=function(data)
            local a=current();if not a then status("Select an actor.");return end
            local sanitized=D.actor({kind="unit",value="player",outfit=data.outfit,sheathed=data.sheathed})
            remember();a.outfit=sanitized.outfit;a.sheathed=sanitized.sheathed;applyOutfit(a);refresh();status("Applied wardrobe operations to preview.")
        end,
        status=status,lastStatus=function() return lastStatus end,refresh=refresh,
        add=addActor,duplicate=duplicateActor,remove=removeActor,
        addSnapshot=function(data)
            local i=getFree()
            if not i then status("All eight slots are filled.");return end
            local a=D.actor(data)
            if not a or not a.prop or a.kind=="unit" then status("Invalid prop.");return end
            remember();if loadActor(a,i,true) then refresh();status("Favorite prop restored.") end
        end,
        rename=function(name) local a=current();if a then remember();a.name=D.name(name,a.name);refresh() end end,
        toggleVisible=function() local a=current();if a then remember();a.hidden=not a.hidden;call(a.model,a.hidden and "Hide" or "Show");refresh() end end,
        toggleSheathe=function() local a=current();if a then
            remember()
            if call(a.model,"SetSheathed",not a.sheathed,false) then a.sheathed=not a.sheathed;refresh()
            else status("Sheathe control unavailable.") end
        end end,
        outfit=setOutfit,
        pose=function(p)
            local a=current();if not a then status("Select an actor.");return end
            remember()
            local pose=D.pose(p)
            for k,v in pairs(pose) do a[k]=v end
            local ok=animation(a)
            local pausedOK=pause(a,pose.paused)
            refresh()
            return ok and pausedOK
        end,
        saveScene=sceneSnapshot,loadScene=function(data) remember();loadScene(data) end,
        getCamera=function() return camera end,
        setCamera=function(k,v)
            remember("camera:"..k)
            local wasPlaying=playing~=nil or trackPlayback~=nil;stopDirector();camera[k]=v;aimCamera()
            if wasPlaying then refresh() end
        end,
        getLight=function() return lighting end,
        setLight=function(k,v) remember("light:"..k);lighting[k]=v;renderLight() end,presetLight=function(n) remember();applyLight(n) end,
        getBackdrop=function() return background end,
        setBackdrop=function(data) remember("backdrop");background=D.backdrop(data);renderBackdrop() end,
        getKeys=function() return keyframes end,
        record=function(duration,full,caption)
            if #keyframes>=D.MAX_KEYS then status("12 keyframes maximum.");return end
            remember();stopDirector();keyframes[#keyframes+1]=recordKey(duration,full,caption)
            refresh();status("Recorded camera key "..#keyframes..".")
        end,
        updateKey=function(i,duration,full,caption)
            if not keyframes[i] then return end
            remember();stopDirector();keyframes[i]=recordKey(duration,full,caption);refresh()
        end,
        gotoKey=function(i) if keyframes[i] then stopDirector();camera=D.camera(keyframes[i].camera);aimCamera();applyKey(keyframes[i],true,nil,1);refresh() end end,
        removeKey=function(i) if keyframes[i] then stopDirector();table.remove(keyframes,i);refresh() end end,
        clearKeys=function() stopDirector();keyframes={};refresh() end,
        moveKey=function(i,delta)
            local j=i+delta
            if keyframes[i] and keyframes[j] then stopDirector();keyframes[i],keyframes[j]=keyframes[j],keyframes[i];refresh();return j end
            return i
        end,
        getPlayback=function() return easing,loop,playing~=nil end,
        getScrub=function() return {fraction=scrubValue} end,
        scrub=function(_,fraction)
            if #keyframes<1 then return end
            stopDirector();scrubValue=fraction
            local total=0;for i=2,#keyframes do total=total+keyframes[i].duration end
            local remaining=fraction*total
            local index=1
            for i=2,#keyframes do
                local dur=keyframes[i].duration
                if remaining>=dur then remaining=remaining-dur;index=i else break end
            end
            for i=1,index do applyKey(keyframes[i],true,nil,1) end
            camera=D.camera(keyframes[index].camera)
            if index<#keyframes then
                local to=keyframes[index+1]
                local t=to.duration>0 and remaining/to.duration or 1
                camera=D.interpolate(camera,to.camera,t,easing)
                local k=easing and t*t*(3-2*t) or t
                applyKey(to,t>=1,keyframes[index],k)
            end
            aimCamera()
        end,
        toggleEasing=function() easing=not easing;refresh() end,
        toggleLoop=function() loop=not loop;refresh() end,
        play=function(clean)
            if #keyframes<2 then status("Record at least two camera keys.");return end
            stopDirector()
            scrubValue=0;camera=D.camera(keyframes[1].camera);aimCamera()
            playing={index=1,start=clock(),clean=clean==true};applyKey(keyframes[1],true,nil,1);refresh();status("Scene path playing.")
            if clean then fullStage() end
        end,
        stop=function() stopDirector();refresh();status("Camera path stopped.") end,
        capture=capture,close=function() Q:CloseActorStage() end,leaveForCompanion=function() companionDraft=sceneSnapshot();Q:CloseActorStage() end,
    })
    if Q.BuildStageGizmo then
        gizmo=Q:BuildStageGizmo(view,scene,{
            current=current,camera=function() return camera end,
            enabled=function() return tools and tools.page=="Edit" and not capturePhase and not playing and not trackPlayback end,
            change=function(k,n) local a=current();if not a or a.locked then return end
                local r=({depth={-6,6},x={-6,6},z={-3,5},yaw={-180,180},scale={.25,2.5}})[k]
                if not r then return end
                remember("gizmo:"..k..":"..selected);changeTransform(a,k,clamp(a[k]+n,r[1],r[2]));refresh()
            end,
        })
    end
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"QuietHorizonActorStage") end
    window:SetScript("OnHide",function()
        capturePhase,captureAt=nil,nil
        stopDirector(false)
        for i=1,MAX_ACTORS do clearActor(i) end
        selected=1
        undoStack,redoStack={},{};lastSliderKey=nil
        linkedSource=nil;tracking=D.tracking();trackTime=0
        if gizmo then gizmo:Hide() end
        if tools then tools:Hide() end
    end)
    layoutNormal();renderLight();renderBackdrop();aimCamera();window:Hide()
end
function Q:CloseActorStage()
    if window and window:IsShown() then
        capturePhase,captureAt=nil,nil
        window:Hide()
        -- OnHide releases local models and pause state.
    end
end
function Q:CaptureStage() if window and window:IsShown() then capture() end end
function Q:StageActive() return window and window:IsShown() or false end
function Q:ToggleActorStage()
    if Q.CloseRoleplayControls then Q:CloseRoleplayControls() end
    if window and window:IsShown() then self:CloseActorStage();return end
    if Q.StopSceneAtmosphere then Q:StopSceneAtmosphere() end
    if not self:DB() then return end
    if combat() then self:Print("Actor Stage is available outside combat.");return end
    if self.PhotoActive and self:PhotoActive() then self:ExitPhoto() end
    if self.panel and self.panel:IsShown() then self.panel:Hide() end
    if buildFailed then self:Print("Actor Stage unavailable in this client. Reload to retry.");return end
    if not window then
        local ok,err=pcall(build)
        if not ok then
            buildFailed=true;if window then call(window,"Hide") end
            self:Print("Actor Stage could not initialize: "..tostring(err));return
        end
    end
    layoutNormal();window:Show();aimCamera();renderLight();renderBackdrop();renderFinish(false);refresh()
    if companionDraft then
        local draft=companionDraft;companionDraft=nil;loadScene(draft)
    elseif not next(actors) then addActor("unit","player") end
end
function Q:OpenLinkedHorizon(ref)
    if combat() or not self:DB() then return false,"Open Quiet Horizon out of combat." end
    if not (window and window:IsShown()) then self:ToggleActorStage() end
    if not (window and window:IsShown() and tools) then return false,"Actor Stage unavailable." end
    if capturePhase then return false,"Wait for the stage capture to finish." end
    stopDirector();layoutNormal()
    linkedSource=D.ref(ref)
    tools:Switch("Story")
    if tools.ShowLinked then tools:ShowLinked() end
    return true
end
driver=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","SCREENSHOT_SUCCEEDED","SCREENSHOT_FAILED"}) do pcall(driver.RegisterEvent,driver,e) end
driver:SetScript("OnEvent",function(_,e)
    if not window or not window:IsShown() then return end
    if e=="PLAYER_REGEN_DISABLED" or e=="PLAYER_ENTERING_WORLD" or e=="PLAYER_LOGOUT" then Q:CloseActorStage()
    elseif capturePhase=="result" and e=="SCREENSHOT_SUCCEEDED" then finishCapture("Stage screenshot saved.")
    elseif capturePhase=="result" and e=="SCREENSHOT_FAILED" then finishCapture("Screenshot failed.") end
end)
local lastRender,lastFX,lastGizmo=0,0,0
driver:SetScript("OnUpdate",function(_,dt)
    if not window or not window:IsShown() then return end
    if combat() then Q:CloseActorStage();return end
    local now=clock()
    if fx and now-lastFX>=.05 then
        lastFX=now
        fx:Tick(Q:DB().reduceMotion and 0 or now)
    end
    if gizmo and now-lastGizmo>=.03 then lastGizmo=now;gizmo:Update() end
    if tracking.slot>0 and not playing and not trackPlayback then
        local a=actors[tracking.slot]
        if a and not a.hidden then
            local step=tracking.smooth and not Q:DB().reduceMotion and math.min(1,(dt or .033)*7) or 1
            local px,py,pz=clamp(a.depth,-5,5),clamp(a.x,-5,5),clamp(a.z+tracking.height*a.scale,-1,5)
            if math.abs(px-camera.panX)+math.abs(py-camera.panY)+math.abs(pz-camera.height)>.001 then
                camera.panX=blend(camera.panX,px,step);camera.panY=blend(camera.panY,py,step);camera.height=blend(camera.height,pz,step);aimCamera()
            end
        end
    end
    if trackPlayback and now-lastRender>=.03 then
        lastRender=now
        local duration=D.trackEnd(timeline);local t=math.min(duration,now-trackPlayback.start)
        applyTimeline(t)
        if t>=duration then
            if loop and not trackPlayback.clean then trackPlayback.start=now;applyTimeline(0)
            else stopDirector();refresh();status("Independent sequence complete.") end
        end
    end
    for i,p in pairs(pendingModels) do
        local a=p.actor
        local ok,ready=call(a.model,"IsLoaded")
        if actors[i]~=a then pendingModels[i]=nil
        elseif ok and ready==true then
            pendingModels[i]=nil;transform(a);applyOutfit(a);animation(a);pause(a,a.paused);applyEffects(a)
        elseif now>=p.deadline then pendingModels[i]=nil;status("A model did not finish loading; try adding it again.") end
    end
    if playing then
        local i=playing.index
        local from,to=keyframes[i],keyframes[i+1]
        if not from or not to then stopDirector();refresh()
        else
            local elapsed=to.duration>0 and (now-playing.start)/to.duration or 1
            camera=D.interpolate(from.camera,to.camera,elapsed,easing);aimCamera()
            local t=math.min(1,math.max(0,elapsed));if easing then t=t*t*(3-2*t) end
            applyKey(to,elapsed>=1,from,t)
            if elapsed>=1 then
                if i+1>=#keyframes then
                    if loop and not playing.clean then playing.index,playing.start=1,now;camera=D.camera(keyframes[1].camera);aimCamera();applyKey(keyframes[1],true,nil,1)
                    else scrubValue=1;stopDirector();refresh();status("Camera path complete.") end
                else playing.index,playing.start=i+1,playing.start+to.duration end
            end
        end
    end
    if not capturePhase or now<captureAt then return end
    if capturePhase=="settle" then
        capturePhase="result";captureAt=clock()+1.2
        if not invoke(Screenshot) then finishCapture("Screenshot request failed.") end
    else finishCapture("Capture requested. Check WoW Screenshots.") end
end)
