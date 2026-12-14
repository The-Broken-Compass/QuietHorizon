-- Broken Compass optional public profile reader. No provider ownership, writes,
-- callbacks, requests or network registration. Each addon can run independently.
local _,A=...
local P={}; A.ProfileReader=P
local function safe(v) return not (type(issecretvalue)=='function' and issecretvalue(v)) end
local function tbl(v) return safe(v) and type(v)=='table' and v or {} end
local function call(f,...)
 if not safe(f) or type(f)~='function' then return end
 for i=1,select('#',...) do if not safe(select(i,...)) then return end end
 local ok,x,y=pcall(f,...); if ok and safe(x) and safe(y) then return x,y end
end
local function plain(s,n)
 if not safe(s) or type(s)~='string' then return '' end
 s=s:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|T.-|t',''):gsub('|A.-|a',''):gsub('|H.-|h(.-)|h','%1'):gsub('|',''):gsub('{/?[%w]+:[^}]*}',''):gsub('{/?[%w]+}',''):gsub('[%z\1-\8\11\12\14-\31\127]',''):gsub('^%s+',''):gsub('%s+$','')
 if #s>n then while n>0 and (s:byte(n+1) or 0)>=128 and (s:byte(n+1) or 0)<192 do n=n-1 end;s=s:sub(1,n) end
 return s
end
P.plain=plain
function P.keys(name)
 if not safe(name) or type(name)~='string' or #name>100 or name=='' or name:find('[%c|:]') then return {} end
 if A.edition=='Forever' then
  local x,y=name:match('^([^%s%-]+) ([^%s%-]+)$'); if not x then x,y=name:match('^([^%s%-]+)%-([^%s%-]+)$') end
  if x then return {x..' '..y,x..'-'..y} end
  -- Never guess a surname from a first name.
  return {}
 end
 if name:find('%s') then return {} end
 if not name:find('-',1,true) then local r=call(GetNormalizedRealmName);if type(r)=='string' and r~='' then return {name..'-'..r} end end
 return {name}
end
function P.key(name) local k=P.keys(name)[1];return k and k:lower() end
function P.unit(unit)
 local n,r=call(UnitFullName,unit); if type(n)~='string' or n=='' then return end
 if A.edition=='Forever' then
  local full=call(GetUnitName,unit,true);local k=P.keys(full)[1]
  if k then return k end
  if n:find(' ',1,true) then return P.keys(n)[1] end
  if type(r)=='string' and r~='' then return P.keys(n..' '..r)[1] end
 else
  if type(r)=='string' and r~='' and not n:find('-',1,true) then n=n..'-'..r:gsub('%s','') end
  return P.keys(n)[1]
 end
end
function P.available() return type(tbl(_G.msp).my)=='table' end
function P.ignored(name)
 local reg=tbl(tbl(_G.TRP3_API).register)
 for _,k in ipairs(P.keys(name)) do
  if call(reg.isIDIgnored,k)==true then return true end
  local friends=tbl(_G.C_FriendList)
  if call(friends.IsIgnored,k)==true or call(_G.IsIgnored,k)==true then return true end
 end
 return false
end
local function snapshot(f)
 f=tbl(f);local name=plain(f.NA,100)
 if name=='' then return end
 local va=plain(f.VA,120):lower(); local provider=va:find('myroleplay',1,true) and 'MyRolePlay' or va:find('totalrp',1,true) and 'TRP3 (MSP)' or 'MSP'
 local status=plain(f.FC,40);status=status=='1' and 'OOC' or status=='2' and 'IC' or 'Unknown'
 return {name=name,display=name,title=plain(f.NT,200),race=plain(f.RA,100),class=plain(f.RC,100),role=plain(f.RC,100),occupation=plain(f.CO,100),currently=plain(f.CU,600),appearance=plain(f.DE,1600),description=plain(f.DE,5000),history=plain(f.HI,3000),status=status,provider=provider,profileName=name,icon=plain(f.IC,128),traits=''}
end
local function read(name,own)
 local m=tbl(_G.msp)
 if own then return snapshot(m.my) end
 if P.ignored(name) then return end
 local cache=tbl(m.char)
 for _,k in ipairs(P.keys(name)) do
  -- LibMSP's metatable creates entries on access. rawget avoids mutation.
  local c=tbl(rawget(cache,k));local f=tbl(rawget(c,'field'))
  local v=snapshot(f); if v then return v end
 end
end
function P.read(name,own)
 local ok,v=pcall(read,name,own==true); if ok then return v end
end
function P.text(v)
 if not v then return 'No cached public profile. Open or mouse over the character in your profile addon, then revisit this reference.' end
 local lines={'Cached public profile | '..(v.provider or 'TRP3'),'Not a published Quiet Horizon card; information may be outdated.'}
 for _,k in ipairs({'name','title','race','class','occupation','status','currently','appearance','history'}) do local s=plain(v[k],k=='history' and 900 or k=='appearance' and 1200 or 600);if s~='' then lines[#lines+1]=k:sub(1,1):upper()..k:sub(2)..': '..s end end
 return table.concat(lines,'\n\n')
end
