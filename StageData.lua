-- Quiet Horizon scene data: plain Lua values only, never native widget references.
local _,Q=...
local D={}
Q.StageData=D
D.MAX_ACTORS=8
D.MAX_SAVES=40
D.MAX_KEYS=12
D.MAX_OUTFIT=20
function D.num(v,fallback,lo,hi)
    v=tonumber(v)
    if not v or v~=v or v==math.huge or v==-math.huge then v=fallback end
    return math.max(lo,math.min(hi,v))
end
function D.name(v,fallback)
    if type(v)~="string" then return fallback or "" end
    v=v:gsub("[%c|]",""):match("^%s*(.-)%s*$")
    -- Avoid splitting UTF-8: edit boxes also enforce character limits.
    if #v>120 then return fallback or "" end
    return v~="" and v or (fallback or "")
end
function D.copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=D.copy(v) end
    return out
end
D.animations={
    {"Stand",0},{"Death",1},{"Spell cast",2},{"Walk",4},{"Run",5},{"Dead",6},
    {"Rise",7},{"Wounded stand",8},{"Stun",14},{"Unarmed attack",16},
    {"One-handed attack",17},{"Two-handed attack",18},{"Parry unarmed",20},
    {"Ready unarmed",25},{"Ready one-handed",26},{"Ready two-handed",27},
    {"Ready bow",29},{"Dodge",30},{"Prepare spell",31},{"Cast spell",32},
    {"Cast area spell",33},{"Welcome",34},{"Farewell",35},{"Jump",38},
    {"Fall",40},{"Float in water",41},{"Swim",42},{"Bow attack",46},
    {"Loot",50},{"Aim spell",51},{"Battle roar",55},{"Shield bash",59},
    {"Talk",60},{"Eat",61},{"Work",62},{"Exclaim",64},{"Question",65},{"Bow",66},{"Wave",67},
    {"Cheer",68},{"Dance",69},{"Laugh",70},{"Sleep",71},{"Sit",72},
    {"Rude",73},{"Roar",74},{"Kneel",75},{"Kiss",76},{"Cry",77},
    {"Chicken",78},{"Beg",79},{"Applaud",80},{"Shout",81},{"Flex",82},
    {"Shy",83},{"Point",84},{"Draw weapon (back)",89},{"Draw weapon (hip)",90},{"Mounted",91},{"Kick",95},
    {"Seated on ground",97},{"Asleep",100},{"Sit in low chair",102},
    {"Sit in chair",103},{"Sit in high chair",104},{"Hold bow",109},
    {"Salute",113},{"Kneel loop",115},{"Stealth walk",119},{"Stealth stance",120},
    {"Eat loop",122},{"Channel directed spell",124},{"Channel area spell",125},
    {"Fish cast",133},{"Fish idle",134},{"Fly",135},{"Sprint",143},
}
D.backdrops={
    {"Studio","Studio",.045,.06,.075},
    {"Forest","Forest",.045,.11,.105},
    {"Twilight","Twilight",.16,.10,.19},
    {"Hall","Hall",.11,.09,.085},
    {"Stars","Stars",.035,.05,.12},
    {"Black",nil,.012,.012,.015},
    {"Green screen",nil,0,1,0},
    {"Custom",nil,.045,.06,.075},
}

D.portraitBackdrops={
    {"Neutral Studio","Studio",.045,.06,.075,"Portrait",308,462,512},
    {"Twilight Forest","Forest",.045,.06,.075,"Portrait",683,1024,1024},
    {"Cathedral Hall","Hall",.045,.06,.075,"Portrait",683,1024,1024},
    {"Moonlit Glade","Twilight",.045,.06,.075,"Portrait",683,1024,1024},
    {"Arcane Study","Stars",.045,.06,.075,"Portrait",683,1024,1024},
    {"Warm Tavern","Ember",.045,.06,.075,"Portrait",683,1024,1024},
    {"Storm Coast","Mist",.045,.06,.075,"Portrait",308,462,512},
    {"Moonlit Harbor","Midnight",.045,.06,.075,"Portrait",683,1024,1024},
    {"Campfire Clearing","Campfire",.045,.06,.075,"Portrait",683,1024,1024},
    {"Lantern Wharf","Wharf",.045,.06,.075,"Portrait",683,1024,1024},
    {"Orgrimmar","Orgrimmar",.045,.06,.075,"Portrait",683,1024,1024},
    {"Undercity","Undercity",.045,.06,.075,"Portrait",308,462,512},
    {"Silvermoon","Silvermoon",.045,.06,.075,"Portrait",308,462,512},
}
for _,v in ipairs(D.portraitBackdrops) do D.backdrops[#D.backdrops+1]=v end
local poseFields={anim={0,0,3000},variation={0,0,100},speed={1,.1,2},offset={0,0,15}}
local transformFields={x={0,-6,6},depth={0,-6,6},z={0,-3,5},scale={1,.25,2.5},yaw={0,-180,180},pitch={0,-90,90},roll={0,-180,180}}
local cameraFields={yaw={0,-180,180},pitch={5,-45,45},dist={7,2,20},height={1.15,-1,5},fov={42,20,80},panX={0,-5,5},panY={0,-5,5},roll={0,-45,45}}
local lightFields={yaw={150,-180,180},pitch={-35,-85,85},ambient={.6,0,1},intensity={.94,0,1},r={1,0,1},g={.99,0,1},b={.96,0,1}}
local function numericFields(src,fields)
    local out={}
    src=type(src)=="table" and src or {}
    for k,r in pairs(fields) do out[k]=D.num(src[k],r[1],r[2],r[3]) end
    return out
end
function D.pose(src)
    local out=numericFields(src,poseFields)
    out.anim=math.floor(out.anim);out.variation=math.floor(out.variation)
    out.paused=type(src)=="table" and src.paused==true or false
    return out
end
function D.camera(src) return numericFields(src,cameraFields) end
function D.light(src)
    local out=numericFields(src,lightFields)
    out.enabled=type(src)~="table" or src.enabled~=false
    return out
end
function D.backdrop(src)
    src=type(src)=="table" and src or {}
    local out={name="Studio",path="",r=D.num(src.r,1,0,1),g=D.num(src.g,1,0,1),b=D.num(src.b,1,0,1)}
    for _,def in ipairs(D.backdrops) do if def[1]==src.name then out.name=src.name end end
    if type(src.path)=="string" and #src.path<=240 and src.path:lower():match("^interface[\\/]") and not src.path:find("..",1,true) and not src.path:find("[%c|]") then out.path=src.path end
    return out
end
function D.modelPath(value)
    if type(value)~="string" or #value>240 or value:find("..",1,true) or value:find("[%c|]") then return nil end
    local lower=value:lower():gsub("/","\\")
    if not lower:match("%.m2$") then return nil end
    if not (lower:match("^world\\") or lower:match("^item\\") or lower:match("^creature\\") or lower:match("^character\\")) then return nil end
    return value:gsub("/","\\")
end
function D.actor(src)
    if type(src)~="table" then return nil end
    local kind=src.kind
    local value=src.value
    if kind=="unit" then
        if value~="player" and value~="target" and value~="pet" then return nil end
    elseif kind=="display" or kind=="file" then
        value=tonumber(value)
        if not value or value~=value or value<1 or value>100000000 then return nil end
        value=math.floor(value)
    elseif kind=="path" then
        value=D.modelPath(value)
        if not value then return nil end
    else return nil end
    local out=numericFields(src,transformFields)
    for k,v in pairs(D.pose(src)) do out[k]=v end
    out.kind,out.value=kind,value
    out.name=D.name(src.name,"Actor")
    out.guid=type(src.guid)=="string" and #src.guid<=128 and src.guid or nil
    out.fileID=math.floor(D.num(src.fileID,0,0,100000000))
    out.prop=src.prop==true
    out.hidden=src.hidden==true
    out.sheathed=src.sheathed~=false
    out.alpha=D.num(src.alpha,1,0,1)
    out.saturation=D.num(src.saturation,0,0,1)
    out.particles=D.num(src.particles,1,.1,3)
    out.visual=math.floor(D.num(src.visual,0,0,10000000))
    out.locked=src.locked==true
    out.group=math.floor(D.num(src.group,0,0,4))
    out.outfit={}
    if type(src.outfit)=="table" then
        for _,entry in ipairs(src.outfit) do
            if #out.outfit>=D.MAX_OUTFIT then break end
            if type(entry)=="table" then
                if entry.op=="try" and type(entry.item)=="string" and #entry.item<=255 and (entry.item:match("^%d+$") or entry.item:match("^item:%d+")) then
                    local hand=entry.hand=="MAINHANDSLOT" and "MAINHANDSLOT" or entry.hand=="SECONDARYHANDSLOT" and "SECONDARYHANDSLOT" or nil
                    local enchant=math.floor(D.num(entry.enchant,0,0,10000000))
                    out.outfit[#out.outfit+1]={op="try",item=entry.item,hand=hand,enchant=enchant>0 and enchant or nil}
                elseif entry.op=="remove" then
                    local n=tonumber(entry.slot)
                    if n and n>=1 and n<=19 then out.outfit[#out.outfit+1]={op="remove",slot=math.floor(n)} end
                elseif entry.op=="undress" then out.outfit[#out.outfit+1]={op="undress"} end
            end
        end
    end
    return out
end
local refTypes={Campaign=true,Chapter=true,Scene=true,Encounter=true,Module=true,Quest=true,Recap=true,Campfire=true}
function D.ref(src)
    if type(src)~="table" or not refTypes[src.kind] then return nil end
    local id,parent=src.id,src.parent
    if type(id)~="string" or #id==0 or #id>160 or id:find("[%c|]") then return nil end
    if parent~=nil and parent~="" and (type(parent)~="string" or #parent>160 or parent:find("[%c|]")) then return nil end
    if src.kind=="Campfire" and not id:match("^cftq:[%x:]+$") then return nil end
    return {kind=src.kind,id=id,parent=parent~="" and parent or nil}
end
function D.context(src)
    src=type(src)=="table" and src or {}
    local style=src.style=="Caption" and "Caption" or src.style=="Comic" and "Comic" or "Title"
    return {link=D.ref(src.link),title=D.name(src.title),subtitle=D.name(src.subtitle),style=style,card=src.card==true}
end
function D.finish(src)
    src=type(src)=="table" and src or {}
    local looks={Natural=true,Sepia=true,Monochrome=true,Noir=true,Moon=true,Warm=true}
    local ratios={Free=true,Portrait=true,Square=true,Wide=true,Ultra=true}
    local guides={Off=true,Thirds=true,Center=true,Golden=true,Safe=true}
    local atmosphere={Off=true,Rain=true,Snow=true,Embers=true,Leaves=true}
    return {look=looks[src.look] and src.look or "Natural",ratio=ratios[src.ratio] and src.ratio or "Free",
        guide=guides[src.guide] and src.guide or "Off",atmosphere=atmosphere[src.atmosphere] and src.atmosphere or "Off",
        strength=D.num(src.strength,.15,0,.4),fog=D.num(src.fog,0,0,1),fogR=D.num(src.fogR,.45,0,1),fogG=D.num(src.fogG,.5,0,1),fogB=D.num(src.fogB,.55,0,1)}
end
function D.track(src)
    if type(src)~="table" then return nil end
    local out=numericFields(src,transformFields)
    for k,v in pairs(D.pose(src)) do out[k]=v end
    out.alpha=D.num(src.alpha,1,0,1)
    out.saturation=D.num(src.saturation,0,0,1)
    out.particles=D.num(src.particles,1,.1,3)
    out.visual=math.floor(D.num(src.visual,0,0,10000000))
    out.hidden=src.hidden==true
    return out
end
function D.key(src)
    src=type(src)=="table" and src or {}
    local out={camera=D.camera(src.camera),duration=D.num(src.duration,3,0,30)}
    if type(src.actors)=="table" then
        out.actors={}
        for i=1,D.MAX_ACTORS do out.actors[i]=D.track(src.actors[i]) end
    end
    if type(src.light)=="table" then out.light=D.light(src.light) end
    if type(src.caption)=="string" then out.caption=D.name(src.caption) end
    return out
end
function D.keys(src)
    local out={}
    if type(src)=="table" then
        for _,entry in ipairs(src) do
            if #out>=D.MAX_KEYS then break end
            if type(entry)=="table" then out[#out+1]=D.key(entry) end
        end
    end
    return out
end
-- Independent absolute-time tracks. Each track stores its own keys and cuts.
D.trackNames={"Camera","Light","Atmosphere","Caption","Actor 1","Actor 2","Actor 3","Actor 4","Actor 5","Actor 6","Actor 7","Actor 8"}
local function trackValue(name,src)
    if type(src)~="table" or type(name)~="string" then return nil end
    if name=="Camera" then return D.camera(src)
    elseif name=="Light" then return D.light(src)
    elseif name=="Atmosphere" then return D.finish(src)
    elseif name=="Caption" then local c=D.context(src);c.link=nil;return c
    elseif name:match("^Actor [1-8]$") then return D.track(src) end
end
function D.timeline(src)
    local out={};local total=0
    if type(src)~="table" then return out end
    for _,name in ipairs(D.trackNames) do
        local track=src[name]
        if type(track)=="table" then
            local list,seen={},{}
            for _,k in ipairs(track) do
                if #list>=16 or total>=128 then break end
                if type(k)=="table" then
                    local v=trackValue(name,k.value)
                    local t=math.floor(D.num(k.time,0,0,120)*10+.5)/10
                    if v and not seen[t] then
                        seen[t]=true;total=total+1;list[#list+1]={time=t,cut=k.cut==true,value=v}
                    end
                end
            end
            table.sort(list,function(a,b) return a.time<b.time end)
            if #list>0 then out[name]=list end
        end
    end
    return out
end
function D.trackEnd(timeline)
    local n=0
    for _,list in pairs(timeline) do if #list>0 then n=math.max(n,list[#list].time) end end
    return n
end
function D.trackSet(timeline,name,time,value,cut)
    local v=trackValue(name,value)
    if not v then return false,"No valid track value." end
    time=math.floor(D.num(time,0,0,120)*10+.5)/10
    local list=timeline[name] or {}
    for _,k in ipairs(list) do
        if k.time==time then k.value=v;k.cut=cut==true;return true,"Updated key at "..time.."s." end
    end
    local total=0;for _,l in pairs(timeline) do total=total+#l end
    if #list>=16 or total>=128 then return false,"Track limit: 16 per track, 128 total." end
    list[#list+1]={time=time,cut=cut==true,value=v};timeline[name]=list
    table.sort(list,function(a,b) return a.time<b.time end)
    return true,"Recorded "..name.." at "..time.."s."
end
function D.trackSample(name,list,time,smooth)
    if not list or #list==0 then return nil end
    if time<=list[1].time then return D.copy(list[1].value) end
    local left=list[1]
    for i=2,#list do
        local right=list[i]
        if time<right.time then
            if right.cut or name=="Caption" then return D.copy(left.value) end
            local t=(time-left.time)/(right.time-left.time)
            if smooth then t=t*t*(3-2*t) end
            local a,b=left.value,right.value;local out={}
            for k,v in pairs(a) do
                -- Animation/visibility/visual IDs are discrete, not interpolated.
                if type(v)=="number" and type(b[k])=="number" and k~="anim" and k~="variation" and k~="speed" and k~="offset" and k~="visual" then
                    if k=="yaw" or k=="roll" and name:match("^Actor ") then out[k]=(v+((b[k]-v+180)%360-180)*t+180)%360-180
                    else out[k]=v+(b[k]-v)*t end
                else out[k]=v end
            end
            return out
        end
        left=right
    end
    return D.copy(left.value)
end
function D.tracking(src)
    src=type(src)=="table" and src or {}
    return {slot=math.floor(D.num(src.slot,0,0,8)),height=D.num(src.height,1,0,3),smooth=src.smooth~=false}
end
function D.comic(src)
    local out={}
    if type(src)=="table" then
        for i=1,3 do local v=src[i]
            if type(v)=="table" then
                out[i]={text=D.name(v.text),kind=v.kind=="Narration" and "Narration" or v.kind=="Thought" and "Thought" or "Speech",
                    x=D.num(v.x,.5,.12,.88),y=D.num(v.y,.75,.12,.88),width=D.num(v.width,.35,.18,.60),visible=v.visible==true}
            end
        end
    end
    return out
end
function D.template(src)
    local s=D.scene(src)
    s.context=D.context();s.comic={};s.timeline.Caption=nil
    for _,k in ipairs(s.keys) do k.caption=nil end
    -- Preserve composition and props, use recipient's self as actor placeholder.
    for i,a in pairs(s.actors) do
        if not a.prop then
            a.kind,a.value,a.guid,a.fileID,a.name="unit","player",nil,0,"Cast "..i
            a.outfit={};a.sheathed=true
        end
    end
    return s
end
D.templates={
    {"Portrait study",{actors={{kind="unit",value="player",name="Portrait",paused=true}},camera={dist=4.5,height=1.25,fov=36},backdrop={name="Studio"},finish={ratio="Portrait",guide="Thirds"}}},
    {"Two-person conversation",{actors={{kind="unit",value="player",name="Speaker",x=-.85,yaw=30,anim=60},{kind="unit",value="player",name="Listener",x=.85,yaw=-30,anim=0}},camera={dist=7.5,fov=40},backdrop={name="Hall"},finish={ratio="Wide",guide="Thirds"}}},
    {"Night watch",{actors={{kind="unit",value="player",name="Watcher",anim=0,yaw=15}},camera={dist=6,fov=45,roll=-4},backdrop={name="Twilight"},light={r=.55,g=.7,b=1,ambient=.35,intensity=.8},finish={look="Moon",atmosphere="Embers",ratio="Wide"}}},
    {"Hero reveal",{actors={{kind="unit",value="player",name="Hero",anim=25,paused=true}},camera={dist=7,pitch=-8,height=1.2,fov=42},backdrop={name="Forest"},finish={ratio="Ultra",look="Warm"},timeline={Camera={{time=0,value={dist=12,pitch=10}},{time=5,value={dist=5,pitch=-8,height=1.25}}}}}},
}

function D.scene(src)
    src=type(src)=="table" and src or {}
    local out={actors={},camera=D.camera(src.camera),light=D.light(src.light),backdrop=D.backdrop(src.backdrop),keys=D.keys(src.keys),easing=src.easing~=false and src.easing~="Linear",loop=src.loop==true}
    if type(src.actors)=="table" then
        for i=1,D.MAX_ACTORS do out.actors[i]=D.actor(src.actors[i]) end
    end
    out.context=D.context(src.context);out.finish=D.finish(src.finish)
    out.timeline=D.timeline(src.timeline);out.tracking=D.tracking(src.tracking);out.comic=D.comic(src.comic)
    return out
end
function D.library(db)
    if type(db.stage)~="table" then db.stage={} end
    local s=db.stage
    if type(s.poses)~="table" then s.poses={} end
    if type(s.scenes)~="table" then s.scenes={} end
    if type(s.props)~="table" then s.props={} end
    if type(s.wardrobes)~="table" then s.wardrobes={} end
    if type(s.storyboard)~="table" then s.storyboard={} end
    if type(s.cameras)~="table" then s.cameras={} end
    if type(s.lighting)~="table" then s.lighting={} end
    if type(s.templates)~="table" then s.templates={} end
    return s
end
function D.save(list,name,value)
    name=D.name(name)
    if name=="" then return false,"Enter a name first." end
    for i,entry in ipairs(list) do
        if type(entry)=="table" and entry.name==name then list[i]={name=name,data=value};return true,"Updated "..name.."." end
    end
    if #list>=D.MAX_SAVES then return false,"Library full (40 entries). Remove an entry first." end
    list[#list+1]={name=name,data=value}
    return true,"Saved "..name.."."
end
function D.interpolate(a,b,t,smooth)
    t=D.num(t,0,0,1)
    if smooth then t=t*t*(3-2*t) end
    local out={}
    for k,v in pairs(a) do
        if k=="yaw" then
            local delta=(b[k]-v+180)%360-180
            out[k]=(v+delta*t+180)%360-180
        else out[k]=v+(b[k]-v)*t end
    end
    return out
end
