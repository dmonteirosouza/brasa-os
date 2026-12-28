-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
local model=require('model')
local messages=require('messages')
local colors={
 offline='warning', klipper='danger', mcu='danger', ifs='warning', ifs_load='warning', runout='warning',
 pause='warning', heater='danger', homing='danger', motion='danger', filament='warning',
 command='danger', job_error='danger', interrupted='warning', reconnected='success',
 finished='success', restart='secondary', cancelled='text_muted', event='secondary',
}
local rows_per_page=4
local row_start,row_height,row_pitch,footer=30,52,64,286
local seen_limit=64

local function slot_number(slot)
 return type(slot)=='number' and slot%1==0 and slot>=1 and slot<=4 and slot or nil
end

local function rpc_result(method)
 local reply=helix.moonraker.call(method,{})
 if type(reply)=='table' and not reply.error then return reply.result or reply end
end

local function remote_screen(url)
 if type(url)~='string' then return false end
 local path=url:gsub('^https?://[^/]+',''):match('^[^?#]+')
 return path=='/screen' or path and path:match('^/screen/')~=nil
end

local function accessory_labels(T,online)
 local unknown=T('alerts_no_reading')
 if not online then return unknown,unknown end
 local webcam_list=rpc_result('server.webcams.list')
 local cameras=type(webcam_list)=='table' and webcam_list.webcams
 local enabled,disabled,capture=0,0,{}
 if type(cameras)=='table' then
  for _,cam in ipairs(cameras) do
   if type(cam)=='table' and not remote_screen(cam.stream_url)
       and not remote_screen(cam.snapshot_url) then
    if cam.enabled==true then
     enabled=enabled+1
     if type(cam.name)=='string' and type(cam.snapshot_url)=='string' and cam.snapshot_url~='' then
      capture[cam.name]=true
     end
    elseif cam.enabled==false then disabled=disabled+1 end
   end
  end
 end
 local camera=type(cameras)~='table' and unknown
  or enabled==1 and T('alerts_camera_one')
  or enabled>1 and T('alerts_camera_many',enabled)
  or disabled>0 and T('alerts_camera_disabled') or T('alerts_camera_none')

 local info=rpc_result('server.info')
 if type(info)~='table' or type(info.components)~='table' then return camera,unknown end
 if type(info.failed_components)=='table' then
  for _,name in ipairs(info.failed_components) do
   if name=='timelapse' then return camera,T('alerts_timelapse_failed') end
  end
 end
 for _,name in ipairs(info.components) do
  if name=='timelapse' then
   local settings=rpc_result('machine.timelapse.get_settings')
   if type(settings)~='table' or type(settings.enabled)~='boolean' then return camera,unknown end
   if not settings.enabled then return camera,T('alerts_timelapse_disabled') end
   if type(cameras)~='table' then return camera,unknown end
   if enabled==0 then return camera,T('alerts_timelapse_no_camera') end
   if capture[settings.camera] and not remote_screen(settings.snapshoturl) then
    return camera,T('alerts_timelapse_enabled')
   end
   return camera,T('alerts_timelapse_select')
  end
 end
 return camera,T('alerts_timelapse_inactive')
end

local function findings(connected, klippy, snapshot)
 if not connected then return {{code='offline',active=true}} end
 if klippy=='shutdown' or klippy=='error' then return {{code='klipper',active=true}} end
 if klippy~='ready' then return {} end
 local result={}
 local function add(code,slot)
  result[#result+1]={code=code,active=true,slot=slot_number(slot)}
 end
 local ifs=snapshot.ifs or {}
 local job=snapshot.print_stats or {}
 local load_slot=messages.ifs_load_slot(ifs.error) or job.state=='error' and messages.ifs_load_slot(job.message)
 if load_slot then
  add('ifs_load',load_slot)
 elseif ifs.connected==false or type(ifs.error)=='string' and ifs.error~='' then
  local err=type(ifs.error)=='string' and ifs.error:lower() or ''
  local runout=err:find('runout',1,true) or err:find('run out',1,true)
  add(runout and 'runout' or 'ifs',ifs.error_channel)
 end
 if job.state=='paused' then add('pause')
 elseif job.state=='error' and not load_slot then add('job_error') end
 return result
end

return function(T,snapshot,network)
 local view,detail,diagnosis,diagnosing
 local page=1
 local entries,history={},{}
 local seen,order={},{}
 local available,loading=false,false
 local seen_dirty=false
 local canvas=helix.canvas('alerts_list')

 local function connected()
  return helix.printer.get('connected')==true
 end
 local function db_get(key)
  local reply=helix.moonraker.call('server.database.get_item',{namespace='brasa-ui',key=key})
  local result=type(reply)=='table' and (reply.result or reply)
  return type(result)=='table' and result.value or nil
 end
 local function add_seen(id)
  if seen[id] then return end
  seen[id]=true
  order[#order+1]=id
  if #order>seen_limit then seen[table.remove(order,1)]=nil end
 end
 local function save_seen()
  if connected() and seen_dirty then
   local ids={table.unpack(order)}
   seen_dirty=false
   local saved=helix.moonraker.call('server.database.post_item',{
    namespace='brasa-ui',key='alerts_seen',value=ids,
   })
   if not saved then seen_dirty=true end
  end
 end
 local function draw()
  if not view then return end
  local live=findings(connected(),helix.printer.get('klippy_state'),snapshot())
  entries={table.unpack(live)}
  for _,entry in ipairs(history) do entries[#entries+1]=entry end
  local pages=math.max(1,math.ceil(#entries/rows_per_page))
  page=math.min(page,pages)
  canvas:clear()
  local summary=not connected() and T('alerts_cached') or
   (#live==1 and T('alerts_live_one') or T('alerts_live_count',#live))
  canvas:text(5,3,summary,{font='xs',color=#live>0 and 'warning' or 'text_muted'})
  for i=1,rows_per_page do
   local item=entries[(page-1)*rows_per_page+i]
   if item then
    local y=row_start+(i-1)*row_pitch
    local color=colors[item.code]
    canvas:rect(0,y,676,row_height,{fill='card_bg',border='border',border_width=1,radius=12})
    canvas:circle(20,y+18,4,{fill=color})
    canvas:text(33,y+7,model.title_lines(T('alert_'..item.code),402,1,'small'),{font='small'})
    local subtitle=item.active and T('alerts_live_source') or model.utc_date(item.time,T)
    if item.slot then subtitle=subtitle..'  ·  '..T('alerts_slot',item.slot) end
    canvas:text(33,y+31,subtitle,{font='xs',color='text_muted'})
    local state=item.active and 'alerts_active' or (seen[item.id] and 'alerts_read' or 'alerts_new')
    canvas:text(509,y+16,T(state),{font='small',color=item.active and color or 'secondary'})
    canvas:line(648,y+21,654,y+27,{width=2,color='secondary'})
    canvas:line(654,y+27,648,y+33,{width=2,color='secondary'})
   end
  end
  if #entries==0 then
   local title=loading and 'alerts_loading' or (available and 'alerts_empty' or 'alerts_unavailable')
   local detail=loading and 'state_wait_detail' or (available and 'alerts_empty_detail' or 'history_unavailable_detail')
   local tone=loading and 'loading' or (not available and 'warning' or nil)
   model.status_card(canvas,0,row_start,676,T(title),T(detail),tone)
  else
   canvas:rect(0,footer,134,42,{fill='card_bg',border='border',border_width=1,radius=12})
   model.button_caption(canvas,0,footer,134,42,T('file_previous'),page>1 and 'text' or 'text_muted')
   canvas:rect(542,footer,134,42,{fill='card_bg',border='border',border_width=1,radius=12})
   model.button_caption(canvas,542,footer,134,42,T('file_next'),page<pages and 'text' or 'text_muted')
   local label=T('alerts_page',page,pages)
   canvas:text((676-helix.ui.text_width(label,'small'))//2,footer+11,label,{font='small',color='text_muted'})
  end
  canvas:commit()
 end
 local function refresh()
  if not view or loading then return end
  if not connected() then draw();return end
  local current=view
  loading=true
  draw()
  local journal=db_get('alerts')
  local read_ids=db_get('alerts_seen')
  loading=false
  if view~=current then return end
  available=type(journal)=='table' and journal.available==true and type(journal.events)=='table'
  if available then
   history={}
   for i,entry in ipairs(journal.events) do
    if i>48 then break end
    if type(entry)=='table' and type(entry.id)=='string' and #entry.id<=80 and colors[entry.code]
     and type(entry.time)=='number' then
     entry.slot=slot_number(entry.slot)
     history[#history+1]=entry
    end
   end
  end
  if type(read_ids)=='table' then
   for i,id in ipairs(read_ids) do
    if i>seen_limit then break end
    if type(id)=='string' and #id<=80 then add_seen(id) end
   end
  end
  draw()
  save_seen()
 end

 helix.ui.on('alerts',function()
  if view then return end
  page=1
  view=submenus.show('brasa__alerts',{
   title=T('alerts_title'),diagnosis=T('alerts_diagnostics'),refresh=T('alerts_refresh'),
   on_close=function()view=nil end,
  })
  refresh()
 end)
 helix.ui.on('alerts_refresh',refresh)
 helix.ui.on('alerts_page',function(direction)
  if not view then return end
  if direction=='previous' and page>1 then page=page-1
  elseif direction=='next' and page*rows_per_page<#entries then page=page+1 end
  draw()
 end)
 helix.ui.on('alerts_item',function(index)
  local row=tonumber(index)
  if not view or detail or not row or row%1~=0 or row<1 or row>rows_per_page then return end
  local item=entries[(page-1)*rows_per_page+row]
  if not item then return end
  if item.id and not seen[item.id] then add_seen(item.id);seen_dirty=true;draw() end
  local context=item.active and T('alerts_live_source') or model.utc_date(item.time,T)
  if item.slot then context=context..'  ·  '..T('alerts_slot',item.slot) end
  if item.component=='nozzle' or item.component=='bed' then context=context..'  ·  '..T(item.component) end
  detail=submenus.show('brasa__alert_detail',{
   title=T('alerts_details'),event=T('alert_'..item.code),context=context,
   state=T(item.active and 'alerts_active' or 'alerts_read'),guide_label=T('alerts_guidance'),
   guide=T('alert_'..item.code..'_guide'),diagnosis=T('alerts_diagnostics'),
   on_close=function()detail=nil end,
  })
  save_seen()
 end)
 local function temperature(t)
  return type(t)=='table' and type(t.temperature)=='number' and ('%.1f °C'):format(t.temperature)
   or T('alerts_no_reading')
 end
 helix.ui.on('alerts_diagnostics',function()
  if diagnosis or diagnosing then return end
  diagnosing=true
  local parent,child=view,detail
  local online=connected()
  local klippy=helix.printer.get('klippy_state')
  local network_name,ip=network()
  local data={}
  if online and klippy=='ready' then
   local reply=helix.moonraker.query({
    ifs={'connected','busy','loaded_channels'},
    ['filament_switch_sensor toolhead']={'filament_detected','enabled'},
    extruder={'temperature'},heater_bed={'temperature'},
    ['heater_fan heat_fan']={'speed'},['fan_generic pcb_fan']={'speed'},
   })
   local result=type(reply)=='table' and (reply.result or reply)
   if type(result)=='table' and type(result.status)=='table' then data=result.status end
  end
  local ifs,sensor=data.ifs or {},data['filament_switch_sensor toolhead'] or {}
  local ifs_state=T('alerts_no_reading')
  if ifs.connected==true then
   ifs_state=ifs.busy and T('alerts_busy') or (type(ifs.loaded_channels)=='table' and
    T('alerts_ifs_slots',#ifs.loaded_channels) or T('alert_connected'))
  elseif ifs.connected==false then ifs_state=T('disconnected') end
  local sensor_key='alerts_no_reading'
  if sensor.enabled==false then sensor_key='alerts_sensor_disabled'
  elseif sensor.enabled==true and type(sensor.filament_detected)=='boolean' then
   sensor_key=sensor.filament_detected and 'alerts_sensor_present' or 'alerts_sensor_empty'
  end
  local function fan(value)
   return type(value)=='table' and type(value.speed)=='number' and ('%d%%'):format(math.floor(value.speed*100+0.5)) or '—'
  end
  local camera,timelapse=accessory_labels(T,online and connected())
  diagnosing=false
  if view~=parent or detail~=child then return end
  diagnosis=submenus.show('brasa__diagnostics',{
   title=T('alerts_diagnostics'),network_label=T('alerts_network_label'),
   network_value=online and (network_name..'  ·  '..ip) or T('disconnected'),
   klipper_label='Klipper',klipper_value=T(not online and 'disconnected' or
    (klippy=='ready' and 'alerts_klipper_ready' or (klippy=='shutdown' or klippy=='error') and 'alerts_klipper_fault' or 'alerts_waiting')),
   ifs_value=ifs_state,sensor_label=T('alerts_sensor_label'),sensor_value=T(sensor_key),
   heaters_label=T('alerts_heaters_label'),heaters_value=T('alerts_heaters_value',temperature(data.extruder),temperature(data.heater_bed)),
   fans_label=T('alerts_fans_label'),fans_value=T('alerts_fans_value',fan(data['heater_fan heat_fan']),fan(data['fan_generic pcb_fan'])),
   camera_label=T('alerts_camera_label'),camera_value=camera,
   timelapse_label=T('alerts_timelapse_label'),timelapse_value=timelapse,
   on_close=function()diagnosis=nil end,
  })
 end)
 helix.timer.every(10000,function()if view and not detail and not diagnosis then refresh() end end)
end
