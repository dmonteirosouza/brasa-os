-- SPDX-License-Identifier: GPL-3.0-or-later
local model=require('model')
local colors={
 offline='warning', klipper='danger', mcu='danger', ifs='warning', runout='warning',
 ifs_load='warning', ifs_retract='warning', ifs_offline='warning',
 pause='warning', heater='danger', homing='danger', motion='danger', filament='warning',
 command='danger', job_error='danger', interrupted='warning', reconnected='success',
 finished='success', restart='secondary', cancelled='text_muted', event='secondary',
}
local rows_per_page=4
local row_start,row_height=30,62
local seen_limit=64
local ifs_phases={ifs_load='alerts_ifs_loading',ifs_retract='alerts_ifs_retracting'}

local function slot_number(slot)
 return type(slot)=='number' and slot%1==0 and slot>=1 and slot<=4 and slot or nil
end

-- Match the specific observations recognized by the history bridge in alerts.py.
local function ifs_reason(message)
 local text=message:lower()
 if text:find('runout',1,true) or text:find('run out',1,true) or text:find('filament ran out',1,true) then
  return 'runout'
 end
 if text:find('filament did not reach the toolhead',1,true)
  or text:find('no filament at the toolhead after',1,true) and not text:find('no head_sensor',1,true) then
  return 'ifs_load'
 end
 if text:find('filament still in the toolhead',1,true) then return 'ifs_retract' end
 return 'ifs'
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
 if ifs.connected==false then add('ifs_offline')
 elseif type(ifs.error)=='string' and ifs.error~='' then
  add(ifs_reason(ifs.error),ifs.error_channel)
 end
 local print_state=(snapshot.print_stats or {}).state
 if print_state=='paused' then add('pause')
 elseif print_state=='error' then add('job_error') end
 return result
end

return function(T,snapshot,network)
 local view,detail,diagnosis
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
 local function context(item)
  local text=item.active and T('alerts_live_source') or model.utc_date(item.time,T)
  if item.slot then text=text..'  ·  '..T('alerts_slot',item.slot) end
  local phase=ifs_phases[item.code]
  if phase then text=text..'  ·  '..T(phase) end
  return text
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
    local y=row_start+(i-1)*row_height
    local color=colors[item.code]
    canvas:rect(0,y,676,55,{fill='card_bg',border='border',border_width=1,radius=12})
    canvas:circle(20,y+18,4,{fill=color})
    canvas:text(33,y+7,model.title_lines(T('alert_'..item.code),402,1,'small'),{font='small'})
    local subtitle=context(item)
    canvas:text(33,y+31,model.title_lines(subtitle,453,1,'xs'),{font='xs',color='text_muted'})
    local state=item.active and 'alerts_active' or (seen[item.id] and 'alerts_read' or 'alerts_new')
    canvas:text(509,y+16,T(state),{font='small',color=item.active and color or 'secondary'})
    canvas:line(648,y+21,654,y+27,{width=2,color='secondary'})
    canvas:line(654,y+27,648,y+33,{width=2,color='secondary'})
   end
  end
  if #entries==0 then
   canvas:rect(0,row_start,676,81,{fill='card_bg',border='border',border_width=1,radius=12})
   local message=loading and 'alerts_loading' or (available and 'alerts_empty' or 'alerts_unavailable')
   canvas:text(16,55,model.title_lines(T(message),632,1,'small'),{font='small',color='text_muted'})
  end
  canvas:rect(0,282,134,42,{fill='card_bg',border='border',border_width=1,radius=12})
  canvas:text(15,293,T('file_previous'),{font='small',color=page>1 and 'text' or 'text_muted'})
  canvas:rect(542,282,134,42,{fill='card_bg',border='border',border_width=1,radius=12})
  canvas:text(558,293,T('file_next'),{font='small',color=page<pages and 'text' or 'text_muted'})
  local label=T('alerts_page',page,pages)
  canvas:text((676-helix.ui.text_width(label,'small'))//2,293,label,{font='small',color='text_muted'})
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
  if type(journal)=='table' and journal.available==true and type(journal.events)=='table' then
   available=true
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
  view=helix.ui.overlay('brasa__alerts',{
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
  local description=context(item)
  if item.component=='nozzle' or item.component=='bed' then description=description..'  ·  '..T(item.component) end
  detail=helix.ui.overlay('brasa__alert_detail',{
   title=T('alerts_details'),event=T('alert_'..item.code),context=description,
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
  if diagnosis then return end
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
  elseif ifs.connected==false then ifs_state=T('alert_ifs_offline') end
  local sensor_key='alerts_no_reading'
  if sensor.enabled==false then sensor_key='alerts_sensor_disabled'
  elseif sensor.enabled==true and type(sensor.filament_detected)=='boolean' then
   sensor_key=sensor.filament_detected and 'alerts_sensor_present' or 'alerts_sensor_empty'
  end
  local function fan(value)
   return type(value)=='table' and type(value.speed)=='number' and ('%d%%'):format(math.floor(value.speed*100+0.5)) or '—'
  end
  diagnosis=helix.ui.overlay('brasa__diagnostics',{
   title=T('alerts_diagnostics'),network_label=T('alerts_network_label'),
   network_value=online and (network_name..'  ·  '..ip) or T('disconnected'),
   klipper_label='Klipper',klipper_value=T(not online and 'disconnected' or
    (klippy=='ready' and 'alerts_klipper_ready' or (klippy=='shutdown' or klippy=='error') and 'alerts_klipper_fault' or 'alerts_waiting')),
   ifs_value=ifs_state,sensor_label=T('alerts_sensor_label'),sensor_value=T(sensor_key),
   heaters_label=T('alerts_heaters_label'),heaters_value=T('alerts_heaters_value',temperature(data.extruder),temperature(data.heater_bed)),
   fans_label=T('alerts_fans_label'),fans_value=T('alerts_fans_value',fan(data['heater_fan heat_fan']),fan(data['fan_generic pcb_fan'])),
   source=T('alerts_diagnostic_source'),on_close=function()diagnosis=nil end,
  })
 end)
 helix.timer.every(10000,function()if view and not detail and not diagnosis then refresh() end end)
end
