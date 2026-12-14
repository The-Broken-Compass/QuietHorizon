local _, ST = ...
-- UTF-8 byte offsets match EditBox:SetCursorPosition. The native editor
-- remains authoritative; this layout is a fallback for clients that route
-- a click to the scroll container or fail to move the insertion cursor.
local function boundaries(text)
    local offsets={0}
    local i=1
    while i<=#text do
        i=i+1
        while i<=#text do
            local b=text:byte(i)
            if b<128 or b>=192 then break end
            i=i+1
        end
        offsets[#offsets+1]=i-1
    end
    return offsets
end
-- Incrementally measure visual rows. A package can contain 200,000
-- bytes: don't lay out the entire document for a click on its first line.
function ST.editorLayoutBuilder(text,width,measure)
    local rows,base={},0
    local paragraph,offsets,first
    local finished=false
    width=math.max(1,width)
    local function nextParagraph()
        if base>#text then finished=true return end
        local nl=text:find("\n",base+1,true)
        paragraph=text:sub(base+1,nl and nl-1 or #text)
        offsets=boundaries(paragraph)
        first=1
    end
    local function nextRow()
        if not paragraph then nextParagraph() end
        if finished then return end
        local best=first
        if #offsets>1 then
            -- Exponential search avoids measuring enormous substrings when
            -- a long, unbroken package or import string wraps repeatedly.
            local step=1
            while first+step<=#offsets and measure(paragraph:sub(offsets[first]+1,offsets[first+step]))<=width do
                best=first+step
                step=step*2
            end
            local left,right=best+1,math.min(#offsets,first+step)
            while left<=right do
                local mid=math.floor((left+right)/2)
                if measure(paragraph:sub(offsets[first]+1,offsets[mid]))<=width then
                    best=mid left=mid+1
                else right=mid-1 end
            end
            if best==first then best=first+1 end
            if best<#offsets then
                local nextGlyph=paragraph:sub(offsets[best]+1,offsets[best+1])
                if nextGlyph:match("^%s$") then
                    repeat
                        best=best+1
                        nextGlyph=best<#offsets and paragraph:sub(offsets[best]+1,offsets[best+1]) or ""
                    until not nextGlyph:match("^%s$")
                else
                    for br=best,first+1,-1 do
                        local glyph=paragraph:sub(offsets[br-1]+1,offsets[br])
                        if glyph:match("^%s$") then best=br break end
                    end
                end
            end
        end
        rows[#rows+1]={text=paragraph,offsets=offsets,first=first,last=best,base=base}
        first=best
        if first>=#offsets then
            base=base+#paragraph+1
            paragraph,offsets,first=nil,nil,nil
        end
    end
    return function(throughRow)
        while not finished and #rows<(throughRow or math.huge) do nextRow() end
        return rows
    end
end
function ST.editorLayout(text,width,measure)
    return ST.editorLayoutBuilder(text,width,measure)()
end
function ST.editorCursorAt(rows,x,y,lineHeight,measure)
    if #rows==0 then return 0,0,0 end
    lineHeight=math.max(1,lineHeight)
    local rowIndex=math.floor(math.max(0,y)/lineHeight)+1
    local beyond=rowIndex>#rows
    rowIndex=math.min(#rows,rowIndex)
    local row=rows[rowIndex]
    local function span(index)
        return measure(row.text:sub(row.offsets[row.first]+1,row.offsets[index]))
    end
    local index=row.first
    if beyond or x>=span(row.last) then
        index=row.last
    elseif x>0 then
        local low,high=row.first,row.last
        while low<high do
            local mid=math.floor((low+high)/2)
            if span(mid)<x then low=mid+1 else high=mid end
        end
        index=low
        if index>row.first and math.abs(x-span(index-1))<math.abs(span(index)-x) then index=index-1 end
    end
    return row.base+row.offsets[index],span(index),(rowIndex-1)*lineHeight
end

-- Word selection for the dedicated mouse surface. Preserve UTF-8 byte
-- boundaries; punctuation is a single selectable glyph.
function ST.editorWordRange(text,pos)
    if #text==0 then return 0,0 end
    local offsets=boundaries(text)
    local index=1
    while index<#offsets-1 and offsets[index+1]<=pos do index=index+1 end
    local function kind(i)
        local glyph=text:sub(offsets[i]+1,offsets[i+1])
        if glyph:match("^%s$") then return "space" end
        if #glyph>1 or glyph:match("^[%w_]$") then return "word" end
        return nil
    end
    local category=kind(index)
    local first,last=index,index
    if category then
        while first>1 and kind(first-1)==category do first=first-1 end
        while last<#offsets-1 and kind(last+1)==category do last=last+1 end
    end
    return offsets[first],offsets[last+1]
end


-- Shared editor accessibility. Local UI settings only; no text is changed.
-- Tab visits editable, visible fields in the same form in creation order.
local accessFields=setmetatable({}, {__mode="k"})
local accessSerial=0
local function accessStore()
    local db=ST.db or (ST.DB and ST:DB())
    if type(db)~="table" then return end
    if type(db.editorAccess)~="table" then db.editorAccess={} end
    return db.editorAccess
end
function ST.editorTextSize()
    local s=accessStore(); local n=s and s.size
    return (n==125 or n==150) and n or 100
end
local function applyEditorSize(e,record)
    if not e.GetFont or not e.SetFont then return end
    if not record.font then
        local path,size,flags=e:GetFont()
        if type(path)~="string" or type(size)~="number" or size<=0 then return end
        record.font={path,size,flags or ""}
    end
    local f=record.font
    local size=f[2]*ST.editorTextSize()/100
    -- A single-line field cannot expand outside its existing row.
    if not record.multi and e.GetHeight then
        size=math.min(size,math.max(f[2],(e:GetHeight() or f[2])-8))
    end
    local _,current=e:GetFont()
    if current==size then return end
    local ok,result=pcall(e.SetFont,e,f[1],size,f[3])
    if ok and result~=false and record.reflow then record.reflow(e) end
end
function ST.setEditorTextSize(n)
    if n~=100 and n~=125 and n~=150 then return false end
    local s=accessStore(); if not s then return false end
    s.size=n
    for e,record in pairs(accessFields) do applyEditorSize(e,record) end
    return true
end
local function focusable(e)
    return e.SetFocus and e.IsVisible and e:IsVisible() and e.IsEnabled and e:IsEnabled()
end
function ST.editorTab(e,back)
    local record=accessFields[e];if not record or not focusable(e) then return false end
    local nearest,edge,nearestOrder,edgeOrder
    for other,r in pairs(accessFields) do
        if other~=e and r.parent==record.parent and focusable(other) then
            local order=r.order
            if not edgeOrder or (back and order>edgeOrder) or (not back and order<edgeOrder) then edge,edgeOrder=other,order end
            if ((back and order<record.order) or (not back and order>record.order)) and
                (not nearestOrder or (back and order>nearestOrder) or (not back and order<nearestOrder)) then nearest,nearestOrder=other,order end
        end
    end
    local target=nearest or edge
    if not target then return false end
    target:SetFocus();return true
end
function ST.attachEditorAccess(e,parent,multi,reflow)
    accessSerial=accessSerial+1
    local r={parent=parent,multi=multi,order=accessSerial,reflow=reflow}
    accessFields[e]=r
    -- Native EditBoxes own focus; do not install global keyboard handlers.
    e:SetScript("OnTabPressed",function(self)
        local backward=type(IsShiftKeyDown)=="function" and IsShiftKeyDown()==true
        ST.editorTab(self,backward)
    end)
    if e.HookScript then e:HookScript("OnShow",function(self) applyEditorSize(self,r) end) end
    applyEditorSize(e,r)
end
