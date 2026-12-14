local _,ST=...
local function box(parent,x,y,w,h,max,multi)
    local e=CreateFrame("EditBox",nil,parent,multi and nil or "InputBoxTemplate")
    e:SetSize(w,h) e:SetPoint("TOPLEFT",x,y) e:SetAutoFocus(false) e:SetFontObject("ChatFontNormal")
    e:SetMaxLetters(max) e:SetMultiLine(multi or false)
    e:SetBlinkSpeed(0.5) e:EnableMouse(true)
    if e.SetMouseClickEnabled then e:SetMouseClickEnabled(true) end
    if e.SetMouseMotionEnabled then e:SetMouseMotionEnabled(true) end
    if e.SetHighlightColor then e:SetHighlightColor(.24,.48,.76,.72) end
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    if not multi then e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end) end
    if ST.attachEditorAccess then ST.attachEditorAccess(e,parent,multi) end
    return e
end
local function panel(parent,x,y,w,h)
    local p=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    p:SetPoint("TOPLEFT",x,y) p:SetSize(w,h)
    p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    p:SetBackdropColor(.075,.105,.12,1) p:SetBackdropBorderColor(.22,.31,.34,1)
    return p
end
-- Native EditBox handles keyboard editing and the actual selection/clipboard.
-- A separate viewport-sized pointer surface owns mouse gestures. It
-- never scrolls with the EditBox, and never covers the scrollbar.
-- The underlying native EditBox still handles keyboard and clipboard.
local function scrollBox(parent,x,y,w,h,max,readOnly,clickNavigation)
    clickNavigation=clickNavigation or not readOnly
    local p=panel(parent,x,y,w,h)
    local s=CreateFrame("ScrollFrame",nil,p,"UIPanelScrollFrameTemplate")
    s:SetPoint("TOPLEFT",8,-7) s:SetPoint("BOTTOMRIGHT",-27,7)
    local e=CreateFrame("EditBox",nil,s)
    local padX,padY=5,4
    e:SetSize(w-35,h-14) e:SetFontObject("ChatFontNormal") e:SetTextColor(.93,.91,.85)
    e:SetMultiLine(true) e:SetAutoFocus(false) e:SetMaxLetters(max)
    e:SetJustifyH("LEFT") e:SetJustifyV("TOP")
    e:SetTextInsets(padX,padX,padY,padY)
    e:SetBlinkSpeed(0.5)
    if e.SetHighlightColor then e:SetHighlightColor(.24,.48,.76,.72) end
    e:SetAltArrowKeyMode(false)
    e:EnableMouse(not readOnly)
    e:SetPoint("TOPLEFT",s,"TOPLEFT",0,0)
    s:SetScrollChild(e)
    e:SetFrameLevel(s:GetFrameLevel()+1)
    s:EnableMouseWheel(true)
    if clickNavigation then s:EnableMouse(true) p:EnableMouse(true) end
    -- Position in the edit box's content coordinates, so the caret scrolls
    -- with the text and is clipped by the same viewport as the text.
    local caret=e:CreateTexture(nil,"OVERLAY",nil,7)
    caret:SetColorTexture(1,.82,.49,1)
    caret:SetSize(2,14)
    caret:Hide()
    local cx,cy,ch=padX,-padY,14
    local insetX,insetY=padX,-padY
    local blinking,phase,elapsed=false,true,0
    local layout,layoutText,layoutWidth,measureFont
    local press,lastClick
    local selectionAnchor,selectionEnd,applyingRange
    local surface
    if clickNavigation then
        -- Do not parent this to the scroll child: the hit target must stay
        -- fixed in the visible viewport even when the text scrolls.
        surface=CreateFrame("Frame",nil,p)
        surface:SetAllPoints(s)
        surface:SetFrameLevel(e:GetFrameLevel()+1)
        surface:EnableMouse(true)
        if surface.SetMouseClickEnabled then surface:SetMouseClickEnabled(true) end
        if surface.SetMouseMotionEnabled then surface:SetMouseMotionEnabled(true) end
        surface:EnableMouseWheel(true)
        e.selectionSurface=surface
    end
    local function cancelDrag()
        press=nil
        if surface then surface:SetScript("OnUpdate",nil) end
    end
    local measuring=clickNavigation and p:CreateFontString(nil,"ARTWORK") or nil
    local heightMeasure=p:CreateFontString(nil,"ARTWORK")
    heightMeasure:SetFontObject("ChatFontNormal"); heightMeasure:SetWidth(w-35-2*padX); heightMeasure:SetWordWrap(true); heightMeasure:Hide()
    function e:ResetEditorScroll() s:SetVerticalScroll(0) end
    if measuring then measuring:SetFontObject("ChatFontNormal") measuring:SetWordWrap(false) measuring:Hide() end
    local function measure(text)
        if not measuring or text=="" then return 0 end
        measuring:SetText(ST.plain(text))
        local measured=measuring.GetUnboundedStringWidth and measuring:GetUnboundedStringWidth() or measuring:GetStringWidth()
        if type(measured)=="number" and measured>0 then return measured end
        local glyphs=#(text:gsub("[\128-\191]",""))
        return glyphs*(select(2,e:GetFont()) or 13)*.5
    end
    local function getLayout(throughRow)
        local text=e:GetText()
        local width=math.max(1,e:GetWidth()-padX*2)
        local path,size,flags=e:GetFont()
        local fontKey=tostring(path)..":"..tostring(size)..":"..tostring(flags)
        if fontKey~=measureFont then
            if path and size then measuring:SetFont(path,size,flags or "") end
            measureFont=fontKey layout=nil
        end
        if not layout or layoutText~=text or layoutWidth~=width then
            layout=ST.editorLayoutBuilder(text,width,measure)
            layoutText=text layoutWidth=width
        end
        return layout(throughRow)
    end
    local function pointer(outside)
        if not GetCursorPosition then return end
        local mouseX,mouseY=ST.call(GetCursorPosition)
        if type(mouseX)~="number" or type(mouseY)~="number" then return end
        local scale=s:GetEffectiveScale()
        local left,top=s:GetLeft(),s:GetTop()
        if not left or not top or not scale or scale<=0 then return end
        local px,py=mouseX/scale-left,top-mouseY/scale
        if not outside and (px<0 or py<0 or px>s:GetWidth() or py>s:GetHeight()) then return end
        return px,py,mouseX,mouseY
    end
    local cursorEvents=0
    local function updateCaret()
        local scroll=s:GetVerticalScroll() or 0
        local viewHeight=s:GetHeight()
        local top=-cy
        local bottom=top+ch
        caret:SetPoint("TOPLEFT",e,"TOPLEFT",cx,cy)
        caret:SetHeight(ch)
        if blinking and phase and not readOnly and e:HasFocus() and e:IsVisible()
            and bottom>scroll and top<scroll+viewHeight then
            caret:Show()
        else
            caret:Hide()
        end
    end
    local function updateHitRect()
        local scroll=s:GetVerticalScroll() or 0
        e:SetHitRectInsets(0,0,math.max(0,scroll),math.max(0,e:GetHeight()-scroll-s:GetHeight()))
        updateCaret()
    end
    local function revealCursor()
        local top=-cy
        local bottom=top+ch+padY
        local pos=s:GetVerticalScroll() or 0
        local viewHeight=s:GetHeight()
        if bottom>e:GetHeight() then e:SetHeight(bottom+padY) end
        local nextPos=pos
        if top<pos then nextPos=math.max(0,top-padY)
        elseif bottom>pos+viewHeight then nextPos=bottom-viewHeight end
        nextPos=math.max(0,math.min(s:GetVerticalScrollRange(),nextPos))
        if nextPos~=pos then s:SetVerticalScroll(nextPos) end
        updateHitRect()
    end
    local function stopBlink()
        cancelDrag()
        lastClick=nil selectionAnchor=nil selectionEnd=nil
        blinking=false elapsed=0 phase=false
        e:SetScript("OnUpdate",nil)
        caret:Hide()
    end
    local function startBlink()
        blinking=true elapsed=0 phase=true
        updateCaret()
        e:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=0.5 then
                local steps=math.floor(elapsed/0.5)
                elapsed=elapsed-steps*0.5
                if steps%2==1 then phase=not phase end
                updateCaret()
            end
        end)
    end
    function e:SetEditorReadOnly(value)
        readOnly=value and true or false
        if surface then
            surface:EnableMouse(not readOnly)
            if surface.SetMouseClickEnabled then surface:SetMouseClickEnabled(not readOnly) end
            if surface.SetMouseMotionEnabled then surface:SetMouseMotionEnabled(not readOnly) end
            if readOnly then surface:Hide() else surface:Show() end
        end
        if readOnly then
            self:ClearFocus()
            stopBlink()
            self:HighlightText(0,0)
            self:Disable()
            self:EnableMouse(false)
            if self.SetMouseClickEnabled then self:SetMouseClickEnabled(false) end
        else
            self:Enable()
            self:EnableMouse(true)
            if self.SetMouseClickEnabled then self:SetMouseClickEnabled(true) end
            if self.SetMouseMotionEnabled then self:SetMouseMotionEnabled(true) end
        end
    end
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusGained",function(self)
        if readOnly or not self:IsEnabled() then self:ClearFocus() return end
        startBlink()
        -- Focus alone must not jump the viewport back to the previous cursor.
    end)
    e:SetScript("OnEditFocusLost",stopBlink)
    e:SetScript("OnHide",function(self)
        self:ClearFocus() stopBlink()
        if surface then surface:Hide() end
    end)
    e:SetScript("OnShow",function()
        if surface and not readOnly then surface:Show() end
        updateHitRect()
    end)
    local function refreshEditorMetrics(self)
        cancelDrag()
        selectionAnchor=nil selectionEnd=nil lastClick=nil
        layout=nil
        local fontHeight=select(2,self:GetFont()) or 13
        local lines=self:GetNumLetters()
        local _,newlines=self:GetText():gsub("\n","")
        local cols=math.max(1,math.floor((w-35-2*padX)/(fontHeight*.48)))
        local estimated=(math.ceil(lines/cols)+newlines+3)*fontHeight+2*padY
        if heightMeasure.GetStringHeight and #self:GetText()<=16000 then
            local ok,measured=pcall(function()
                local path,size,flags=self:GetFont()
                if path and size then heightMeasure:SetFont(path,size,flags or "") end
                heightMeasure:SetText(ST.plain(self:GetText()))
                return heightMeasure:GetStringHeight()
            end)
            if ok and ST.safe(measured) and type(measured)=="number" and measured>0 then estimated=math.max(estimated,measured+fontHeight*2+2*padY) end
        end
        self:SetHeight(math.max(h-14,estimated))
        updateHitRect()
    end
    e:SetScript("OnTextChanged",refreshEditorMetrics)
    e:SetScript("OnCursorChanged",function(self,xPos,yPos,_,cursorHeight)
        if not ST.safe(xPos) or not ST.safe(yPos) or not ST.safe(cursorHeight)
            or type(xPos)~="number" or type(yPos)~="number" or type(cursorHeight)~="number" then return end
        cursorEvents=cursorEvents+1
        if not applyingRange and not press and self:GetCursorPosition()~=selectionEnd then
            selectionAnchor=nil selectionEnd=nil
        end
        -- Some client layouts include text insets in the event coordinates.
        -- Calibrate on the start of the first line to avoid applying them twice.
        if self:GetCursorPosition()==0 then
            insetX=math.abs(xPos)<1 and padX or 0
            insetY=math.abs(yPos)<1 and -padY or 0
        end
        cx=math.max(padX,xPos+insetX)
        cy=math.min(-padY,yPos+insetY)
        ch=math.max(10,cursorHeight)
        if not readOnly and self:HasFocus() then
            phase=true elapsed=0
            if press then updateCaret() else revealCursor() end
        else
            updateCaret()
        end
    end)
    if clickNavigation then
        local function editable()
            return not readOnly and e:IsEnabled() and e:IsVisible()
        end
        local function lineHeight()
            return math.max(1,ch+(e.GetSpacing and (e:GetSpacing() or 0) or 0))
        end
        local function positionAt(px,py)
            local height=lineHeight()
            local y=py+(s:GetVerticalScroll() or 0)-padY
            local rows=getLayout(math.floor(math.max(0,y)/height)+1)
            return ST.editorCursorAt(rows,px-padX,y,height,measure)
        end
        local function setRange(pos,visualX,visualY,anchor,dragging)
            local before=cursorEvents
            applyingRange=true
            -- Set the cursor before applying a real native selection so
            -- Ctrl+C/Ctrl+X/Ctrl+V work without a custom clipboard.
            e:SetCursorPosition(pos)
            if anchor~=nil and anchor~=pos then
                e:HighlightText(math.min(anchor,pos),math.max(anchor,pos))
                selectionAnchor=anchor selectionEnd=pos
            else
                e:HighlightText(0,0)
                selectionAnchor=nil selectionEnd=nil
            end
            applyingRange=false
            if cursorEvents==before or dragging then
                cx=padX+visualX cy=-padY-visualY
            end
            phase=true elapsed=0
            if dragging then updateHitRect() else revealCursor() end
        end
        local function updateDrag(dt,final)
            local active=press
            if not active or not editable() or not e:HasFocus() then cancelDrag() return end
            local px,py,mx,my=pointer(true)
            if not px then return end
            local scale=s:GetEffectiveScale() or 1
            if not active.dragging then
                if math.abs(mx-active.x)>3*scale or math.abs(my-active.y)>3*scale then
                    active.dragging=true lastClick=nil
                else return end
            end
            local height=s:GetHeight()
            if not final then
                local delta=py<0 and py or py>height and py-height or 0
                if delta~=0 then
                    local direction=delta<0 and -1 or 1
                    local speed=math.min(600,80+math.abs(delta)*5)
                    local current=s:GetVerticalScroll() or 0
                    local target=math.max(0,math.min(s:GetVerticalScrollRange(),current+direction*speed*math.min(dt,0.1)))
                    if target~=current then s:SetVerticalScroll(target) end
                end
            end
            local pos,visualX,visualY=positionAt(math.max(0,math.min(s:GetWidth(),px)),math.max(0,math.min(math.max(0,height-0.01),py)))
            if final or active.last~=pos or active.lastEvents~=cursorEvents then
                setRange(pos,visualX,visualY,active.anchor,true)
                active.last=pos active.lastEvents=cursorEvents
                ST.editorMouseStatus="drag "..math.abs(pos-active.anchor).." bytes"
            end
        end
        local function mouseUp(_,mouseButton)
            if mouseButton~="LeftButton" or not press then return end
            local active=press
            updateDrag(0,true)
            cancelDrag()
            if active.dragging then
                ST.editorMouseStatus="released "..math.abs((active.last or active.anchor)-active.anchor).." bytes"
            else
                local _,_,mx,my=pointer()
                local now=ST.call(GetTime)
                if mx and type(now)=="number" and not active.special then lastClick={at=now,x=mx,y=my} end
                ST.editorMouseStatus=active.special or "click released"
            end
        end
        local function dragTick(_,dt)
            if not press or not editable() or not e:HasFocus() then cancelDrag() return end
            -- The mouse-up may go to another frame after leaving the box.
            -- Support both button identifier conventions on older clients.
            local held=ST.call(IsMouseButtonDown,"LeftButton")
            if held~=true then
                local numeric=ST.call(IsMouseButtonDown,1)
                if numeric==true or held==nil then held=numeric end
            end
            if held==nil then held=ST.call(IsMouseButtonDown) end
            if held==false then mouseUp(surface,"LeftButton") else updateDrag(dt,false) end
        end
        surface:SetScript("OnMouseDown",function(_,mouseButton)
            if mouseButton~="LeftButton" or not editable() then return end
            local px,py,mx,my=pointer()
            if not px then ST.editorMouseStatus="press outside viewport" return end
            local pos,visualX,visualY=positionAt(px,py)
            local previous=e:GetCursorPosition()
            local alreadyFocused=e:HasFocus()
            local now=ST.call(GetTime)
            local scale=s:GetEffectiveScale() or 1
            local repeated=alreadyFocused and type(now)=="number" and lastClick and now-lastClick.at<0.35
                and math.abs(mx-lastClick.x)<4*scale and math.abs(my-lastClick.y)<4*scale
            local shifted=alreadyFocused and ST.call(IsShiftKeyDown)==true
            local anchor=shifted and ((selectionEnd==previous and selectionAnchor) or previous) or pos
            lastClick=nil
            if not alreadyFocused then e:SetFocus() end
            if not e:HasFocus() then ST.editorMouseStatus="focus failed" return end
            press={anchor=anchor,x=mx,y=my,dragging=false}
            if shifted then
                setRange(pos,visualX,visualY,anchor,false)
                press.special="shift selection"
            elseif repeated then
                local first,last=ST.editorWordRange(e:GetText(),pos)
                press.anchor=first
                setRange(last,visualX,visualY,first,false)
                press.special="word selection"
            else
                setRange(pos,visualX,visualY,nil,false)
            end
            ST.editorMouseStatus="press captured"
            -- Tracking belongs to the pointer surface, not the caret's
            -- blinking handler or native EditBox mouse callbacks.
            surface:SetScript("OnUpdate",dragTick)
        end)
        surface:SetScript("OnMouseUp",mouseUp)
        surface:SetScript("OnHide",function() cancelDrag() lastClick=nil end)
        surface:SetScript("OnMouseWheel",function(_,delta)
            if not editable() then return end
            local current=s:GetVerticalScroll() or 0
            local target=math.max(0,math.min(s:GetVerticalScrollRange(),current-delta*lineHeight()*3))
            if target~=current then s:SetVerticalScroll(target) end
        end)
        function e:JumpEditorPosition(atEnd)
            if readOnly or not self:IsEnabled() then return end
            cancelDrag()
            lastClick=nil selectionAnchor=nil selectionEnd=nil
            self:SetFocus()
            self:HighlightText(0,0)
            local pos=atEnd and #self:GetText() or 0
            local before=cursorEvents
            self:SetCursorPosition(pos)
            if cursorEvents==before then
                if atEnd then
                    local rows=getLayout()
                    local spacing=self.GetSpacing and self:GetSpacing() or 0
                    local _,xPos,yPos=ST.editorCursorAt(rows,0,#rows*(ch+spacing),ch+spacing,measure)
                    cx=padX+xPos cy=-padY-yPos
                else cx=padX cy=-padY end
            end
            phase=true elapsed=0 revealCursor()
        end
    end
    -- Keep the native scroll template's handlers, including its scrollbar.
    s:HookScript("OnVerticalScroll",updateHitRect)
    s:HookScript("OnScrollRangeChanged",updateHitRect)
    s:HookScript("OnSizeChanged",updateHitRect)
    e:SetEditorReadOnly(readOnly)
    updateHitRect()
    if ST.attachEditorAccess then ST.attachEditorAccess(e,parent,true,refreshEditorMetrics) end
    return e,s
end
ST.box=box
ST.scrollBox=scrollBox
