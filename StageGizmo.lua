-- Editor-only projected local model transform handles; never touch world actors.
local _,Q=...
function Q.ProjectStagePoint(c,w,h,x,y,z)
    local a,p,r=math.rad(c.yaw),math.rad(c.pitch),math.rad(c.roll or 0)
    local cx,cy,cz=math.cos(a)*math.cos(p),math.sin(a)*math.cos(p),math.sin(p)
    local fx,fy,fz=-cx,-cy,-cz
    local rx,ry,rz=-math.sin(a),math.cos(a),0
    local ux,uy,uz=ry*fz-rz*fy,rz*fx-rx*fz,rx*fy-ry*fx
    local cr,sr=math.cos(r),math.sin(r)
    rx,ry,rz,ux,uy,uz=rx*cr+ux*sr,ry*cr+uy*sr,rz*cr+uz*sr,ux*cr-rx*sr,uy*cr-ry*sr,uz*cr-rz*sr
    x,y,z=x-c.panX-c.dist*cx,y-c.panY-c.dist*cy,z-c.height-c.dist*cz
    local d=x*fx+y*fy+z*fz
    if d<=.1 then return end
    local f=h/(2*math.tan(math.rad(c.fov)*.5))
    return w/2+(x*rx+y*ry+z*rz)*f/d,h/2+(x*ux+y*uy+z*uz)*f/d
end
function Q:BuildStageGizmo(view,scene,B)
    local root=CreateFrame("Frame",nil,view);root:SetAllPoints(view);root:SetFrameLevel(scene:GetFrameLevel()+6);root:EnableMouse(false)
    local G={root=root,buttons={},last=nil}
    local defs={{"X","depth",1,0,0,.92,.38,.31},{"Y","x",0,1,0,.39,.82,.51},{"Z","z",0,0,1,.4,.65,1},{"R","yaw",0,0,0,.9,.8,.35},{"S","scale",0,0,0,.9,.8,.35}}
    local function mouse()
        if type(GetCursorPosition)~="function" then return end
        local ok,x,y=pcall(GetCursorPosition)
        if ok and Q.safe(x) and Q.safe(y) and type(x)=="number" and type(y)=="number" then return x,y end
    end
    for i,d in ipairs(defs) do
        local b=(Q.newButton and Q.newButton(root) or CreateFrame("Button",nil,root,"UIPanelButtonTemplate"));b:SetSize(28,24);b:SetText(d[1])
        local fs=b.GetFontString and b:GetFontString()
        if fs then fs:SetTextColor(d[6],d[7],d[8]) end
        G.buttons[i]=b
        b:SetScript("OnMouseDown",function(self,key)
            if key~="LeftButton" or not self.dx then return end
            local x,y=mouse();if not x then return end
            self.drag={x=x,y=y,dx=self.dx,dy=self.dy,factor=self.factor,actor=B.current()}
        end)
        b:SetScript("OnMouseUp",function(self) self.drag=nil end)
        b:SetScript("OnHide",function(self) self.drag=nil end)
        b:SetScript("OnUpdate",function(self)
            local v=self.drag;if not v then return end
            if v.actor~=B.current() or not B.enabled() or (type(IsMouseButtonDown)=="function" and not IsMouseButtonDown("LeftButton")) then self.drag=nil;return end
            local x,y=mouse();if not x then return end
            local scale=view:GetEffectiveScale() or 1
            local delta=((x-v.x)*v.dx+(y-v.y)*v.dy)/math.max(.1,scale)
            if math.abs(delta)>=1 then
                v.x,v.y=x,y;B.change(d[2],delta*v.factor)
            end
        end)
    end
    function G:Hide() for _,b in ipairs(self.buttons) do b.drag=nil;b:Hide() end;root:Hide() end
    function G:Update()
        local a=B.current()
        if not B.enabled() or not a or a.locked or a.hidden then self:Hide();return end
        local w,h=view:GetWidth(),view:GetHeight()
        local c=B.camera()
        local x,y,z=a.depth,a.x,a.z+math.min(.65,a.scale*.5)
        local function project(x,y,z)
            -- Native projection when exposed; fallback uses the current local camera math.
            if type(scene.Project3DPointTo2D)=="function" then
                local ok,px,py=pcall(scene.Project3DPointTo2D,scene,x,y,z)
                if ok and Q.safe(px) and Q.safe(py) and type(px)=="number" and type(py)=="number" and px>=0 and py>=0 and px<=w and py<=h then return px,py end
            end
            return Q.ProjectStagePoint(c,w,h,x,y,z)
        end
        local px,py=project(x,y,z)
        if not px or px<35 or px>w-35 or py<35 or py>h-35 then self:Hide();return end
        root:Show()
        for i,d in ipairs(defs) do
            local b=self.buttons[i];local bx,by=px,py
            if i<=3 then
                local ax,ay=project(x+d[3],y+d[4],z+d[5])
                local dx,dy=ax and ax-px or 0,ay and ay-py or 0
                local length=math.sqrt(dx*dx+dy*dy)
                if length<5 then
                    -- Axis pointing into the lens is still draggable horizontally.
                    b.dx,b.dy,b.factor=1,0,.015;bx,by=px-50,py-30-i*18
                else
                    b.dx,b.dy,b.factor=dx/length,dy/length,1/length
                    bx,by=px+b.dx*48,py+b.dy*48
                end
            else
                b.dx,b.dy,b.factor=1,0,i==4 and .8 or .008
                bx,by=px+(i==4 and -22 or 22),py-48
            end
            if bx>=15 and bx<=w-15 and by>=13 and by<=h-13 then
                b:ClearAllPoints();b:SetPoint("CENTER",root,"BOTTOMLEFT",bx,by);b:Show()
            else b:Hide() end
        end
    end
    G:Hide();return G
end
