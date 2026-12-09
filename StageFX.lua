-- Cosmetic 2D finish layer on the addon-owned stage, not a game shader.
local _,Q=...
local D=Q.StageData
local looks={Natural={0,0,0,0},Sepia={.55,.32,.12,1},Monochrome={.3,.3,.3,0},Noir={.06,.07,.1,1},Moon={.12,.25,.58,1},Warm={.75,.35,.08,1}}
local ratios={Portrait=.8,Square=1,Wide=16/9,Ultra=21/9}
local function tint(parent,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK");t:SetColorTexture(1,1,1,1);t:Hide();return t
end
local function rectangle(t,parent,x,y,w,h,r,g,b,a)
    t:ClearAllPoints();t:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT",x,y);t:SetSize(math.max(1,w),math.max(1,h))
    t:SetColorTexture(r,g,b,a);t:Show()
end
function Q:BuildStageFX(view,scene)
    local frame=CreateFrame("Frame",nil,view)
    frame:SetAllPoints(view);frame:SetFrameLevel(scene:GetFrameLevel()+2);frame:EnableMouse(false)
    local fx={frame=frame,view=view,finish=D.finish(),context=D.context(),clean=false,masks={},guides={},flakes={},comic={},bubbles={}}
    fx.tint=tint(frame,"BACKGROUND");fx.tint:SetAllPoints(frame)
    for i=1,4 do fx.masks[i]=tint(frame,"OVERLAY") end
    for i=1,8 do fx.guides[i]=tint(frame,"OVERLAY") end
    for i=1,28 do
        fx.flakes[i]=tint(frame,"ARTWORK")
    end
    fx.cardPanel=CreateFrame("Frame",nil,frame,"BackdropTemplate")
    fx.cardPanel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    fx.cardPanel:SetBackdropColor(.015,.025,.035,.82);fx.cardPanel:SetBackdropBorderColor(.6,.7,.68,.8)
    fx.cardPanel:EnableMouse(false);fx.cardPanel:Hide()
    fx.title=fx.cardPanel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    fx.title:SetPoint("TOP",fx.cardPanel,"TOP",0,-12);fx.title:SetTextColor(.93,.89,.75)
    fx.subtitle=fx.cardPanel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    fx.subtitle:SetPoint("TOP",fx.title,"BOTTOM",0,-6);fx.subtitle:SetTextColor(.88,.91,.91)
    for i=1,3 do
        local b=CreateFrame("Frame",nil,frame,"BackdropTemplate")
        b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=2})
        b:EnableMouse(false);b:Hide()
        b.text=b:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        b.text:SetPoint("CENTER",b,"CENTER");b.text:SetJustifyH("CENTER")
        fx.bubbles[i]=b
    end
    function fx:Refresh(f,c,clean,comic)
        if f then self.finish=D.finish(f) end
        if c then self.context=D.context(c) end
        if clean~=nil then self.clean=clean end
        if comic then self.comic=D.comic(comic) end
        local l=self.finish
        local w,h=math.max(1,view:GetWidth()),math.max(1,view:GetHeight())
        local cw,ch=w,h
        local ratio=ratios[l.ratio]
        if ratio then if w/h>ratio then cw=h*ratio else ch=w/ratio end end
        local x,y=(w-cw)/2,(h-ch)/2
        self.rect={x=x,y=y,w=cw,h=ch}
        for _,t in ipairs(self.masks) do t:Hide() end
        if x>.5 then
            rectangle(self.masks[1],frame,0,0,x,h,0,0,0,1);rectangle(self.masks[2],frame,w-x,0,x,h,0,0,0,1)
        end
        if y>.5 then
            rectangle(self.masks[3],frame,0,0,w,y,0,0,0,1);rectangle(self.masks[4],frame,0,h-y,w,y,0,0,0,1)
        end
        local a=looks[l.look]
        fx.tint:SetColorTexture(a[1],a[2],a[3],a[4]*l.strength)
        if a[4]>0 and l.strength>0 then fx.tint:Show() else fx.tint:Hide() end
        for _,g in ipairs(self.guides) do g:Hide() end
        if not self.clean and l.guide~="Off" then
            local xfs,yfs
            if l.guide=="Thirds" then xfs,yfs={1/3,2/3},{1/3,2/3}
            elseif l.guide=="Golden" then xfs,yfs={.382,.618},{.382,.618}
            elseif l.guide=="Center" then xfs,yfs={.5},{.5}
            else xfs,yfs={.1,.9},{.1,.9} end
            local i=1
            local contrast=Q:DB() and Q:DB().highContrast
            local thick,alpha=contrast and 2 or 1,contrast and .95 or .55
            for _,v in ipairs(xfs) do rectangle(self.guides[i],frame,x+cw*v,y,thick,ch,contrast and 1 or .8,.9,contrast and .25 or .9,alpha);i=i+1 end
            for _,v in ipairs(yfs) do rectangle(self.guides[i],frame,x,y+ch*v,cw,thick,contrast and 1 or .8,.9,contrast and .25 or .9,alpha);i=i+1 end
        end
        local c=self.context
        self.cardPanel:Hide()
        if c.card and (c.title~="" or c.subtitle~="") then
            self.cardPanel:ClearAllPoints()
            local cardW=math.max(80,math.min(cw-20,c.style=="Title" and 590 or 460))
            self.cardPanel:SetSize(cardW,c.style=="Title" and 80 or 72)
            if c.style=="Comic" then self.cardPanel:SetPoint("TOPLEFT",frame,"BOTTOMLEFT",x+12,y+ch-12)
            else self.cardPanel:SetPoint("BOTTOM",frame,"BOTTOMLEFT",x+cw/2,y+12) end
            self.title:SetWidth(cardW-24);self.subtitle:SetWidth(cardW-24)
            self.title:SetText(c.title);self.subtitle:SetText(c.subtitle)
            self.cardPanel:Show()
        end
        for i,b in ipairs(self.bubbles) do
            local v=self.comic[i];b:Hide()
            if v and v.visible and v.text~="" then
                local bw=math.min(cw-8,math.max(48,cw*v.width))
                local bh=math.min(ch-8,math.max(45,math.ceil(#v.text/math.max(8,bw/7))*17+18))
                if bw>20 and bh>20 then
                    b:SetSize(bw,bh);b:ClearAllPoints()
                    local bx=math.max(x+bw/2+4,math.min(x+cw-bw/2-4,x+cw*v.x))
                    local by=math.max(y+bh/2+4,math.min(y+ch-bh/2-4,y+ch*v.y))
                    b:SetPoint("CENTER",frame,"BOTTOMLEFT",bx,by)
                    local narration=v.kind=="Narration"
                    b:SetBackdropColor(narration and .10 or .95,narration and .09 or .93,narration and .07 or .86,.96)
                    b:SetBackdropBorderColor(.14,.13,.12,1)
                    b.text:SetTextColor(narration and .97 or .09,narration and .9 or .09,narration and .75 or .09)
                    b.text:SetWidth(bw-14);b.text:SetText(v.kind=="Thought" and ("( "..v.text.." )") or v.text)
                    b:Show()
                end
            end
        end
        for _,t in ipairs(self.flakes) do t:Hide() end
    end
    function fx:Tick(now)
        local l=self.finish
        local kind=l.atmosphere
        if kind=="Off" or not self.rect then return end
        local r=self.rect
        for i,f in ipairs(self.flakes) do
            local speed=kind=="Rain" and .75 or kind=="Snow" and .12 or kind=="Embers" and -.16 or .14
            local py=(i*.618-now*speed)%1
            local px=(i*.381+math.sin(now*.5+i)*.04)%1
            local col=kind=="Embers" and {1,.48,.13} or kind=="Leaves" and {.62,.46,.18} or {.75,.86,1}
            local w=kind=="Rain" and 1 or kind=="Leaves" and 4 or 2
            local h=kind=="Rain" and 14 or kind=="Leaves" and 2 or w
            rectangle(f,frame,r.x+px*math.max(0,r.w-w),r.y+py*math.max(0,r.h-h),w,h,col[1],col[2],col[3],kind=="Rain" and .27 or .65)
        end
    end
    return fx
end
