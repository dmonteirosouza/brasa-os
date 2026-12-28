-- SPDX-License-Identifier: GPL-3.0-or-later
local model=require('model')
local submenus=require('submenus')
local page_size=3

local function measurements(calibration)
 local rows={}
 for key,measurement in pairs(type(calibration)=='table' and calibration or {}) do
  local temp=tonumber(key)
  if temp and temp%1==0 and temp>=40 and temp<=110 and type(measurement)=='table'
     and type(measurement.settle)=='number' and measurement.settle>=0 and measurement.settle<math.huge then
   rows[#rows+1]={temp=temp,data=measurement}
  end
 end
 table.sort(rows,function(a,b)return a.temp<b.temp end)
 return rows
end

return function(T,ready,guard,command,toggle)
 local view,timer,soak,last_drawing
 local reading,writing=false,false
 local page,revision=1,0
 local canvas=helix.canvas('bed_soak_profiles')

 local function read()
  if not ready() then return end
  local reply=helix.moonraker.query({ad5x_soak={'enabled','running','calibration'}})
  local data=reply and (reply.result or reply)
  local value=data and data.status and data.status.ad5x_soak
  if ready() and type(value)=='table' and type(value.enabled)=='boolean' then return value end
 end

 local function label(x,y,text,font,color)
  canvas:text(x,y,text,{font=font or 'small',color=color or 'text'})
 end

 local function draw()
  local rows=measurements(soak and soak.calibration)
  local pages=math.max(1,math.ceil(#rows/page_size))
  page=math.min(page,pages)
  local title=T('bed_soak_profiles')
  local columns={T('bed'),T('bed_soak_centre'),T('bed_soak_corners'),T('bed_soak_result')}
  local key={title,tostring(page),tostring(pages),tostring(soak~=nil)}
  local visible={}
  for n=1,page_size do
   local row=rows[(page-1)*page_size+n]
   if row then
    local m=row.data
    local corner_time=m.settle_corners
    local corners=m.points~=1 and type(corner_time)=='number' and corner_time>=0 and corner_time<math.huge
       and model.duration(corner_time,T) or '—'
    local result=m.stable==true and T('stable') or m.stable==false and T('bed_soak_limit') or '—'
    visible[n]={tostring(row.temp)..' °C',model.duration(m.settle,T),corners,result,m.stable}
    key[#key+1]=table.concat(visible[n],'|',1,4)
   end
  end
  key=table.concat(key,'|')
  if key==last_drawing then return end
  last_drawing=key
  canvas:clear()
  label(0,9,title,'body')
  if #visible==0 then
   label(0,52,T(soak and 'bed_soak_empty' or 'no_data'),'small','text_muted')
  else
   local xs={13,151,302,461}
   for i,column in ipairs(columns) do label(xs[i],44,column,'xs','text_muted') end
   for i,row in ipairs(visible) do
    local y=64+(i-1)*32
    canvas:rect(0,y,676,29,{fill='card_bg',border='border',border_width=1,radius=8})
    for col=1,3 do label(xs[col],y+4,row[col]) end
    local color=row[5]==true and 'success' or row[5]==false and 'warning' or 'text_muted'
    label(xs[4],y+4,row[4],'small',color)
   end
   if pages>1 then
    canvas:rect(0,169,130,44,{fill='card_bg',border='border',border_width=1,radius=8})
    canvas:rect(546,169,130,44,{fill='card_bg',border='border',border_width=1,radius=8})
    model.button_caption(canvas,0,169,130,44,T('file_previous'),page>1 and 'secondary' or 'text_muted')
    label(316,180,('%d / %d'):format(page,pages),'small','text_muted')
    model.button_caption(canvas,546,169,130,44,T('file_next'),page<pages and 'secondary' or 'text_muted')
   end
  end
  canvas:commit()
 end

 local function sync(value)
  soak=value
  toggle:set(not value and -1 or value.running and -2 or (value.enabled and 1 or 0))
  draw()
 end

 local function refresh()
  if not view or not view:is_open() or reading or writing then return end
  local owner,version=view,revision
  reading=true
  local value=read()
  reading=false
  if view==owner and version==revision then sync(value) end
 end

 helix.ui.on('bed_soak',function()
  if view or writing then return end
  soak,last_drawing,page=nil,nil,1
  toggle:set(-1)
  view=submenus.show('brasa__bed_soak',{
   title=T('bed_soak_title'),enabled=T('bed_soak_enabled'),hint=T('bed_soak_hint'),bed=T('bed'),
   unavailable=T('bed_soak_unavailable'),measuring=T('bed_soak_measuring'),measure=T('bed_soak_measure'),
   on_open=function()draw()end,
   on_close=function()
    if timer then timer:cancel();timer=nil end
    view=nil
   end,
  })
  if view then
   timer=helix.timer.every(2500,refresh)
   refresh()
  end
 end)

 helix.ui.on('bed_soak_page',function(direction)
  if not view or not view:is_open() then return end
  local step=direction=='prev' and -1 or direction=='next' and 1
  if step then page=math.max(1,page+step);draw() end
 end)

 helix.ui.on('bed_soak_toggle',function()
  if not view or not view:is_open() or not soak or soak.running or writing then return end
  local owner,wanted=view,not soak.enabled
  writing=true
  revision=revision+1
  toggle:set(wanted and 1 or 0)
  local allowed=guard()
  local current=read()
  if allowed and current and not current.running and current.enabled~=wanted and view==owner and owner:is_open() then
   command('BED_SOAK_ENABLE ENABLE='..(wanted and '1' or '0'))
   current=read()
  end
  writing=false
  if view==owner and owner:is_open() then sync(current) end
 end)
end
