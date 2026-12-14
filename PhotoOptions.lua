-- Shared native photo options. No game rendering injection or protected actions.
local _,Q=...
local G=_G
Q.photoTintNames={"Natural","Amber","Moonlight","Dusk","Sepia","Noir","Dawn","Forest","Glare Cut","Soft Daylight","Cool Shade","Warm Shade","Candlelight","Frost","Storm","Copper","Rose","Silver","Teal","Violet","Deep Night","Parchment","Desert","Mist"}
Q.photoTints={Natural={0,0,0},Amber={.90,.55,.20},Moonlight={.20,.43,.76},Dusk={.25,.12,.34},Sepia={.52,.32,.13},Noir={.08,.09,.12},Dawn={.96,.36,.31},Forest={.1,.38,.21},["Glare Cut"]={.05,.06,.08},["Soft Daylight"]={.75,.78,.80},["Cool Shade"]={.30,.52,.72},["Warm Shade"]={.76,.52,.31},Candlelight={.95,.61,.25},Frost={.53,.75,.91},Storm={.20,.33,.42},Copper={.65,.29,.15},Rose={.72,.34,.42},Silver={.56,.60,.66},Teal={.12,.55,.54},Violet={.42,.26,.65},["Deep Night"]={.03,.07,.18},Parchment={.84,.68,.46},Desert={.88,.68,.30},Mist={.62,.67,.69}}
Q.lightPresets={ {label="Neutral / reset light",dim=0,lift=0}, {label="Bright sun / reduce glare",dim=.18,lift=0}, {label="Snow / desert glare",dim=.30,lift=0}, {label="Dim interior / gentle lift",dim=0,lift=.10}, {label="Very dark / stronger lift",dim=0,lift=.20}, {label="Washed out / deeper tone",dim=.12,lift=0}, {label="Soft film / gentle haze",dim=.05,lift=.07} }
function Q:LightChoice(dim,lift,nextChoice)
    for i,p in ipairs(self.lightPresets) do
        if math.abs((tonumber(dim) or 0)-p.dim)<.001 and math.abs((tonumber(lift) or 0)-p.lift)<.001 then
            return nextChoice and self.lightPresets[i%#self.lightPresets+1] or p
        end
    end
    return nextChoice and self.lightPresets[1] or {label="Custom"}
end
function Q:FilmChoices()
    local out={};local p=self.Personalization and self.Personalization.db()
    for _,name in ipairs(self.photoTintNames) do local fav=p and p.favoriteFilms[name];out[#out+1]={label=(fav and "[Favorite] " or "")..name,value=name,favorite=fav==true} end
    table.sort(out,function(a,b) if a.favorite~=b.favorite then return a.favorite end;return a.value<b.value end);return out
end
-- Prefer the client's own token table; a conservative legacy catalog is a fallback
-- for clients that do not publish those globals. The list is not a promise of animation.
local fallback=[[AGREE AMAZE ANGRY APOLOGIZE APPLAUD BARK BASHFUL BECKON BEG BITE BLEED BLINK BLUSH BONK BORED BOUNCE BOW BRB BURP BYE CACKLE CALM CHEER CHEW CHICKEN CHUCKLE CLAP COLD COMFORT COMMEND CONFUSED CONGRATULATE COUGH COWER CRACK CRINGE CRY CUDDLE CURIOUS CURTSEY DANCE DRINK DROOL DUCK EAT EXCITED EYE FART FIDGET FLEX FLOP FOLLOWME FROWN GASP GAZE GIGGLE GLARE GLOAT GOLFCLAP GREET GRIN GROAN GROVEL GUFFAW HAIL HAPPY HEALME HELLO HUG HUNGRY IMPATIENT INSULT INTRODUCE JOKE KISS KNEEL LAUGH LAYDOWN LICK LISTEN LOST MOURN MOUNTSPECIAL NO NOD NOSEPICK PANIC PAT PEER PITY PLEAD POINT POKE PONDER POUT PRAY PURR QUESTION RAISE READ READY ROAR ROFL RUDE SALUTE SCARED SCRATCH SHAKE SHIMMY SHIVER SHOO SHRUG SHY SIGH SILLY SING SIT SLAP SLEEP SMILE SMIRK SNARL SNICKER SNIFF SNUB SOOTHE SPIT STAND STARE STINK SURPRISED SURRENDER TALK TALKEX TALKQ TAP TAUNT TEASE THANK THINK THIRSTY THREATEN TICKLE TIRED VICTORY VIOLIN WAVE WEEP WHINE WHISTLE WINK WORK YAWN YES]]
local featured={SIT=true,STAND=true,KNEEL=true,LAYDOWN=true,SLEEP=true,READ=true,DANCE=true,WAVE=true,SALUTE=true,BOW=true,POINT=true,PRAY=true,FLEX=true,TALK=true,TALKEX=true,TALKQ=true,LAUGH=true,CRY=true,CHEER=true,CLAP=true,ROAR=true,MOUNTSPECIAL=true}
function Q:NativeActions()
    local out,seen={},{}
    local function add(token)
        if not Q.safe(token) or type(token)~="string" or #token>48 or not token:match("^[A-Z][A-Z0-9_]*$") or seen[token] then return end
        seen[token]=true;out[#out+1]={label="/"..token:lower(),token=token,featured=featured[token]==true}
    end
    for i=1,1500 do add(G["EMOTE"..i.."_TOKEN"]) end
    local indexed=#out>0
    if Q.safe(G.EmoteList) and type(G.EmoteList)=="table" then for _,token in ipairs(G.EmoteList) do add(token) end end
    if not indexed then for token in fallback:gmatch("%S+") do add(token) end end
    for token in pairs(featured) do add(token) end
    table.sort(out,function(a,b) if a.featured~=b.featured then return a.featured end;return a.label<b.label end)
    if type(G.ToggleSheath)=="function" then table.insert(out,1,{label="Draw / sheathe weapons",action="sheath"}) end
    if C_ChatInfo and type(C_ChatInfo.CancelEmote)=="function" then table.insert(out,1,{label="Cancel current emote",action="cancel"}) end
    local p=self.Personalization and self.Personalization.db()
    if p then
        local recent={};for i,token in ipairs(p.recentActions) do recent[token]=i end
        for _,e in ipairs(out) do
            e.rank=e.token and p.favoriteActions[e.token] and 0 or (e.token and recent[e.token] or 99)
            if e.rank==0 then e.label="[Favorite] "..e.label elseif e.rank<99 then e.label="[Recent] "..e.label end
        end
        table.sort(out,function(a,b) if a.rank~=b.rank then return a.rank<b.rank end;if a.featured~=b.featured then return a.featured==true end;return a.label<b.label end)
    end
    return out
end
function Q:PerformPhotoAction(entry)
    if not self.PhotoActive or not self:PhotoActive() or self:SafetyActive() or self.call(HasOverrideActionBar)==true or self.call(HasVehicleActionBar)==true then return false end
    local fn,arg
    if entry.action=="sheath" then fn=G.ToggleSheath
    elseif entry.action=="cancel" then fn=C_ChatInfo and C_ChatInfo.CancelEmote
    elseif entry.token then
        -- Current clients expose PerformEmote; DoEmote is the legacy equivalent.
        fn=C_ChatInfo and C_ChatInfo.PerformEmote or G.DoEmote;arg=entry.token
    end
    if type(fn)~="function" then return false end
    local ok,result
    if arg then ok,result=pcall(fn,arg) else ok,result=pcall(fn) end
    local accepted=ok and Q.safe(result) and result~=false
    if accepted and entry.token and self.Personalization then self.Personalization.recordAction(entry.token) end
    return accepted
end
-- Searchable paged picker shared by both menus, with no game-global dropdown dependency.
function Q:AttachPhotoPicker(parent,trigger,heading,source,choose)
    local pop=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    pop:SetSize(354,312);pop:SetPoint("CENTER",parent,"CENTER");pop:SetFrameLevel(parent:GetFrameLevel()+60)
    pop:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    pop:SetBackdropColor(.035,.055,.065,1);pop:SetBackdropBorderColor(.48,.72,.69,1);pop:EnableMouse(true)
    local function button(text,x,y,w,fn)
        local b=(Q.newButton and Q.newButton(pop) or CreateFrame("Button",nil,pop,"UIPanelButtonTemplate"));b:SetSize(w,23);b:SetPoint("TOPLEFT",pop,"TOPLEFT",x,y);b:SetText(text);b:SetScript("OnClick",fn);return b
    end
    local title=pop:CreateFontString(nil,"OVERLAY","GameFontNormal");title:SetPoint("TOPLEFT",pop,"TOPLEFT",12,-12);title:SetText(heading)
    local search=Q.box(pop,12,-37,330,24,48,false)
    local items,filtered,rows,page={}, {},{},1
    local summary=pop:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");summary:SetPoint("BOTTOM",pop,"BOTTOM",0,13)
    local prev,nextBtn
    local function refresh()
        local q=(search:GetText() or ""):lower();filtered={}
        for _,item in ipairs(items) do if item.label:lower():find(q,1,true) then filtered[#filtered+1]=item end end
        local pages=math.max(1,math.ceil(#filtered/8));page=math.max(1,math.min(page,pages))
        for i,b in ipairs(rows) do
            b.entry=filtered[(page-1)*8+i];b:SetText(b.entry and b.entry.label or "")
            if b.entry then b:Enable();b:Show() else b:Disable();b:Hide() end
        end
        if page>1 then prev:Enable() else prev:Disable() end
        if page<pages then nextBtn:Enable() else nextBtn:Disable() end
        summary:SetText(("%d matches  /  %d/%d"):format(#filtered,page,pages))
    end
    for i=1,8 do rows[i]=button("",12,-65-(i-1)*25,330,function(b) local e=b.entry;if e then search:ClearFocus();pop:Hide();choose(e) end end) end
    prev=button("<",12,-270,48,function() page=page-1;refresh() end)
    nextBtn=button(">",294,-270,48,function() page=page+1;refresh() end)
    button("Close",275,-7,67,function() search:ClearFocus();pop:Hide() end)
    search:HookScript("OnTextChanged",function() page=1;refresh() end)
    pop:SetScript("OnHide",function() search:ClearFocus() end)
    pop:Hide()
    trigger:SetScript("OnClick",function()
        if pop:IsShown() then pop:Hide();return end
        -- Close other pickers attached to this parent.
        for _,other in ipairs(parent.qhPickers or {}) do other:Hide() end
        items=source();page=1;search:SetText("");refresh();pop:Show()
    end)
    parent.qhPickers=parent.qhPickers or {};parent.qhPickers[#parent.qhPickers+1]=pop
    return pop
end
function Q:ClosePhotoPickers(parent)
    for _,pop in ipairs(parent and parent.qhPickers or {}) do pop:Hide() end
end
