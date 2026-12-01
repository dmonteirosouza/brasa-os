-- SPDX-License-Identifier: GPL-3.0-or-later
-- Brasa OS: native HelixScreen XML/Lua. Rendering never heats or moves.
local model = require('model')
local registry = require('locales.index')
local catalogs = {}
for _,locale in ipairs(registry) do catalogs[locale.code]=require(locale.module) end
local language = helix.settings.get('language') or 'pt'
local function T(key,...)
 local text=(catalogs[language] or catalogs.en)[key] or catalogs.en[key] or key
 if select('#',...)>0 then return string.format(text,...) end
 return text
end
local confirm=require('confirmation')(T)
local S={}
local function str(k,v) S[k]=helix.subject.string(k,v or '--');return S[k] end
local function int(k,v) S[k]=helix.subject.int(k,v or 0);return S[k] end
for _,k in ipairs({'state_text','network','network_detail','network_ip','nozzle','nozzle_target','bed','bed_target','filename','progress_text','job_time','job_layers','job_action','loaded','ifs_state','selection','ifs_hint','fan_applied','fan_requested','fan_reason','hotend_fan','pcb_fan','stage','thumbnail'}) do str(k) end
for _,k in ipairs({'page','selected_slot','progress','printing','ifs_locked','job_disabled','has_thumbnail','preference_choice','material_choice','color_choice','temp_choice'}) do int(k) end
S.ifs_locked:set(1);S.job_disabled:set(1);S.selected_slot:set(2)
for i=1,4 do
 str('material'..i);str('slot_state'..i);str('color_name'..i)
 int('color'..i,0x808080)
 int('empty_slot'..i)
end
for _,key in ipairs({'nozzle_state','bed_state','job_material','fan_nozzle','fan_draft_text',
                      'adaptive_badge','edit_color_name'}) do str(key) end
for _,key in ipairs({'loaded_slot','fan_draft','fan_locked','adaptive_on',
                      'adaptive_locked','edit_color_value','custom_color_value','has_custom_color'}) do int(key) end
for i=1,#model.steps do str('step'..i) end
int('state_color',0x70d5a1)
str('logo','A:/data/ad5x/helixscreen/cache/plugins/default/brasa/icons/flame.png')
for _,key in ipairs(require('labels')) do str('t_'..key,T(key)) end
str('theme_status','')
local function printer_name()
 local name=helix.settings.get('printer_display_name')
 return type(name)=='string' and name~='' and name or 'AD5X'
end
str('printer_name',printer_name())
int('dark_theme',-1)
int('sound_enabled',-1)
int('phase_index')
str('file_page');str('file_preview_thumb');str('job_summary');str('job_step')
int('file_count');int('job_color');int('job_stage')
for i=1,3 do str('file_name'..i);str('file_thumb'..i) end
for i=1,4 do int('job_slot'..i) end
local current_theme
local status,surface={},nil
local startup_waiting=true
local native_menus_requested=false
local edit_surface,palette_surface,language_surface,preferences_surface,edit_slot
local dragging_fan=false
local applied_ring=helix.canvas("fan_ring")
local last_ring_value
local material_options,color_options,temp_options={},{},{}
local phase,observed,last_file,last_state=nil,{},nil,nil
local layer_start_duration,layer_start_progress
local thumb_file,thumb_request='',0
local preview_available=false
local network_state={};local network_heartbeat,network_stale=nil,0
local render,refresh,network,request_thumbnail,print_view,refresh_maintenance,system
local function round(x)return math.floor((tonumber(x) or 0)+0.5)end
local function pct(x)return tostring(round((tonumber(x) or 0)*100))..'%'end
local function ready()return helix.printer.get('connected')==true and helix.printer.get('klippy_state')=='ready'end
local function ifs_working(i)
 return i.busy==true or (type(i.operation)=='string' and i.operation~='')
end
local function busy()
 local p=status.print_stats or {}
 return p.state=='printing' or p.state=='paused' or ifs_working(status.ifs or {})
end
local function material(n)return ((status.ifs_materials or {}).slots or {})[tostring(n)] or {}end
local function color_name(hex)
 if not hex then return T('undefined') end
 for _,color in ipairs(model.colors) do
  if color[2]==hex:upper() then return T(color[1]) end
 end
 return '#'..hex:upper()
end

local function draw_fan_ring(percent)
 if percent==last_ring_value then return end
 last_ring_value=percent
 applied_ring:circle(58,58,52,{fill='card_bg',border='border',border_width=7})
 if percent==100 then
  applied_ring:circle(58,58,52,{fill='card_bg',border='primary',border_width=7})
 elseif percent>0 then
  applied_ring:arc(58,58,52,270,270+percent*3.6,{color='primary',width=7})
 end
 applied_ring:commit()
end

local function stage_progress(file,p)
 if file~=last_file or (p.state=='printing' and last_state~='printing' and last_state~='paused') then observed={};phase=nil end
 last_file,last_state=file,p.state
 local current=model.phase(status)
 if p.state=='printing' and current~=phase then
  -- Mark only phases actually observed, never preceding indices in a fixed order.
  if phase then observed[phase]='done' end
  if phase=='phase_both' then observed.phase_bed='done';observed.phase_nozzle='done' end
  phase=current
 end
 if p.state=='complete' and phase then observed[phase]='done' end
 local duration=current=='phase_soak' and ((status.display_status or {}).message or ''):match('%d+:%d%d')
 local ifs=status.ifs or {}
 local swapping=p.state=='printing' and ifs.busy and ifs.operation=='swap' and (ifs.target_channel or 0)>0
 S.stage:set(swapping and T('phase_swap',ifs.target_channel) or T(current)..(duration and ' · '..duration or ''))
 local phase_index=0
 if p.state=='printing' and current=='phase_both' then phase_index=10 end
 for n,key in ipairs(model.steps) do
  if p.state=='printing' and current==key then phase_index=n end
  local active=p.state=='printing' and (current==key or current=='phase_both' and (key=='phase_bed' or key=='phase_nozzle'))
  local mark=active and '> ' or observed[key]=='done' and 'OK · ' or '— '
  S['step'..n]:set(mark..T(key))
 end
 S.phase_index:set(ready() and phase_index or 0)
end
render=function()
 local ok=ready();local p=status.print_stats or {};local i=status.ifs or {};local tf=status.thermal_fan or {}
 if ok then startup_waiting=false end
 local printing=p.state=='printing' or p.state=='paused'
 local state=({printing='printing',paused='paused',complete='idle_done',standby='ready',cancelled='idle_cancelled',error='print_error'})[p.state] or 'ready'
 local restarting=system and system.connection_label()
 local klippy=helix.printer.get('klippy_state')
 local connected=helix.printer.get('connected')==true
 local fault=connected and (klippy=='shutdown' or klippy=='error')
 local waiting=startup_waiting and not fault
 local offline=fault and 'system_firmware_fault' or waiting and 'startup_connecting'
  or not connected and 'system_moonraker_offline' or 'disconnected'
 S.state_text:set(T(restarting or (ok and state or offline)))
 S.state_color:set(restarting and 0xb96832 or not ok and (waiting and 0xb96832 or 0xb43b45) or p.state=='paused' and 0xb96832 or p.state=='printing' and 0x3263b8 or p.state=='error' and 0xb43b45 or 0x16865a)
 S.printing:set(ok and (p.state=='printing' and 1 or p.state=='paused' and 2) or 0);S.ifs_locked:set((not ok or busy() or i.connected~=true) and 1 or 0)
 for _,q in ipairs({{'nozzle','extruder'},{'bed','heater_bed'}}) do
  local h=status[q[2]] or {}
  S[q[1]]:set(ok and h.temperature and string.format('%.1f°C',h.temperature) or '--°C')
  S[q[1]..'_target']:set(ok and h.target and (h.target>0 and '/ '..round(h.target)..'°C' or '') or '')
  local target=h.target or 0
  local current=h.temperature
  local state=target==0 and 'off' or current and math.abs(current-target)<=2 and 'stable'
      or current and current>target and 'cooling' or 'heating'
  S[q[1]..'_state']:set(T(ok and state or 'no_data'))
 end
 local file=p.filename or '';S.filename:set(file~='' and file:gsub('.*/','') or T('no_file'))
 local info=p.info or {};local seconds=p.print_duration or 0
 local preparing=p.state=='printing' and (info.current_layer or 0)==0
 local reported=helix.printer.get('progress')
 local prog=preparing and 0 or reported or round(((status.virtual_sdcard or {}).progress or 0)*100)
 S.progress:set(ok and prog or 0)
 local progress_text=preparing and T('preparing_short') or printing and prog..'%' or T(p.state=='complete' and 'done' or 'ready')
 S.progress_text:set(ok and progress_text or '--')
 local elapsed=math.floor((p.total_duration or seconds)/60)
 local time_text=T('elapsed_short',model.minutes(elapsed))
 if file~=last_file or (p.state=='printing' and last_state~='printing' and last_state~='paused') then
  layer_start_duration,layer_start_progress=nil,nil
 end
 if printing and (info.current_layer or 0)>0 then
  if not layer_start_duration then layer_start_duration,layer_start_progress=seconds,prog end
  local layer_seconds=seconds-layer_start_duration
  local layer_progress=prog-layer_start_progress
  if layer_seconds>=30 and layer_progress>=5 and prog<100 then
   time_text=T('remaining_short',model.minutes(round(layer_seconds*(100-prog)/layer_progress/60)))
  end
 end
 local current_layer,total_layers=tonumber(info.current_layer),tonumber(info.total_layer)
 S.job_time:set(ok and file~='' and time_text or T('no_data'))
 S.job_layers:set(ok and file~='' and current_layer and current_layer>0 and total_layers and total_layers>0
                  and T('layers',current_layer,total_layers) or '')
 local pause_blocked=p.state=='printing' and print_view and not print_view.can_pause()
 local job_action=p.state=='printing' and 'pause' or p.state=='paused' and 'resume' or 'reprint'
 if pause_blocked then job_action=preparing and 'pause_preparing' or 'pause_wait' end
 S.job_action:set(T(job_action))
 S.job_disabled:set((not ok or pause_blocked or not printing and file=='') and 1 or 0)
 S.loaded:set(not ok and T('ifs_no_data') or i.channel and i.channel>0 and T('in_head',i.channel) or T('no_loaded'))
 local loaded_slot=ok and tonumber(i.channel) or 0
 S.loaded_slot:set(loaded_slot)
 local active_material=loaded_slot>0 and material(loaded_slot).type
 S.job_material:set(printing and active_material and T('job_material',active_material,loaded_slot) or '')
 local selected=S.selected_slot:get()
 for n=1,4 do
  local present
  if ok then present=model.ifs_presence(i,n) end
  local presence_known=present~=nil
  local empty=present==false
  local m=material(n)
  local rgb=m.color or (i.colors or {})[n]
  local color=type(rgb)=='string' and rgb:match('^#(%x%x%x%x%x%x)$')
  S['empty_slot'..n]:set(empty and 1 or 0)
  S['material'..n]:set(not presence_known and '--' or empty and T('empty_short') or (m.type or T('material_unset')))
  S['color'..n]:set(presence_known and present and color and tonumber(color,16) or 0x85959D)
  S['color_name'..n]:set(not presence_known and T('no_data') or empty and '—' or color_name(color))
  S['slot_state'..n]:set(T(not presence_known and 'no_data' or empty and 'empty' or i.channel==n and 'loaded' or 'available'))
 end
 local ifs_state
 if not ok then
  ifs_state=T('ifs_no_data')
 elseif i.connected~=true then
  ifs_state=T('ifs_offline')
 elseif ifs_working(i) then
  local key,slot=model.ifs_stage(i)
  ifs_state=slot and T('ifs_phase_slot',T(key),slot) or T(key)
 else
  ifs_state=T('slots_summary',S.loaded:get())
 end
 S.ifs_state:set(ifs_state)
 local empty=S['empty_slot'..selected]:get()==1
 local m=material(selected)
 S.selection:set(T('slot_material',selected,empty and T('empty_short') or m.type or T('undefined'))..
                 (not empty and m.temp and ' · '..round(m.temp)..'°C' or ''))
 local hint=ok and i.connected==true and ifs_working(i) and 'ifs_running_hint'
  or S.ifs_locked:get()==1 and 'ifs_locked_hint' or empty and 'ifs_empty_hint' or 'ifs_idle_hint'
 S.ifs_hint:set(T(hint))
 local part=status['fan_generic fanM106'] or {}
 local applied=tf.applied_speed or part.speed
 local requested=tf.requested_speed or part.speed
 S.fan_applied:set(ok and applied and pct(applied) or '--%')
 S.fan_requested:set(T('requested',ok and requested and pct(requested) or '--'))
 local actual=S.nozzle:get()
 local target=S.nozzle_target:get()
 S.fan_nozzle:set(target~='' and actual..' '..target or actual)
 draw_fan_ring(ok and math.max(0,math.min(100,round((applied or 0)*100))) or 0)
 S.fan_locked:set(ok and part.speed~=nil and 0 or 1)
 S.adaptive_locked:set(ok and tf.enabled~=nil and 0 or 1)
 S.adaptive_on:set(ok and tf.enabled==true and 1 or 0)
 S.adaptive_badge:set(T(ok and tf.enabled==true and 'adaptive_badge' or 'manual_badge'))
 if not dragging_fan then
  S.fan_draft:set(ok and round((requested or 0)*100) or 0)
  S.fan_draft_text:set(ok and requested and pct(requested) or '--%')
 end
 local reason='thermal_'..(tf.reason or 'inactive')
 if not catalogs.en[reason] then reason='thermal_active' end
 S.fan_reason:set(T(not ok and 'controls_offline' or reason))
 S.hotend_fan:set(ok and pct((status['heater_fan heat_fan'] or {}).speed) or '--%')
 S.pcb_fan:set(ok and pct((status['fan_generic pcb_fan'] or {}).speed) or '--%')
 S.has_thumbnail:set(ok and preview_available and 1 or 0)
 stage_progress(file,p)
 if restarting or not ok then
  S.stage:set(T(restarting or (fault and 'system_firmware_fault_help' or waiting and 'startup_wait' or 'connection_guidance')))
 end
 if ok and file~=thumb_file then request_thumbnail(file) end
 if print_view then print_view.update() end
 if refresh_maintenance then refresh_maintenance() end
end
local objects={
 print_stats=true,ifs=true,ifs_materials=true,thermal_fan=true,
 display_status={'message'},
 extruder={'temperature','target','pressure_advance'},
 heater_bed={'temperature','target'},
 virtual_sdcard={'progress','is_active'},
 gcode_move={'speed_factor','extrude_factor','homing_origin','gcode_position','absolute_coordinates'},
 motion_report={'live_velocity','live_extruder_velocity'},
 toolhead={'homed_axes','position','axis_minimum','axis_maximum'},pause_resume={'is_paused'},
 ad5x_setup={'step','state','message','progress','pending_save','prompt','action','action_arg','step_started','zoffset'},
 ['led chamber_led']={'color_data'},
 ['fan_generic fanM106']={'speed'},
 ['heater_fan heat_fan']={'speed'},
 ['fan_generic pcb_fan']={'speed'},
}
refresh=function()
 local r,err=helix.moonraker.query(objects)
 if not r then return false,err end
 local value=r.result or r;if type(value.status)~='table' then return false,T('invalid_status') end
 status=value.status;render();return true
end
local function guard(idle)
 local ok,err=refresh()
 if not ok or not ready() then helix.ui.toast(T('unavailable',tostring(err or T('disconnected'))),'warning');return false end
 if idle and (busy() or (status.ifs or {}).connected~=true) then helix.ui.toast(T('busy_warning'),'warning');return false end
 return true
end
local function command(line)
 local ok,err=helix.gcode(line)
 if not ok then helix.ui.toast(tostring(err),'error') end
 helix.timer.after(500,refresh)
 return ok
end
request_thumbnail=function(file)
 thumb_file=file;thumb_request=thumb_request+1
 local request=thumb_request;preview_available=false;S.thumbnail:set('');S.has_thumbnail:set(0)
 if file=='' then return end
 helix.timer.after(50,function()
  local response=helix.moonraker.call('server.files.metadata',{filename=file})
  if request~=thumb_request then return end
  local metadata=response and (response.result or response) or {}
  local path=model.thumbnail(file,metadata)
  if path then S.thumbnail:set(path);preview_available=true end
  S.has_thumbnail:set(ready() and preview_available and 1 or 0)
 end)
end
local function localized_overlay(component, labels, attrs)
 for _,key in ipairs(labels) do attrs[key]=T(key) end
 return helix.ui.overlay('brasa__'..component,attrs)
end
local home_enabled=false
local function open()
 if not home_enabled or surface then return end
 local home
 home=helix.ui.overlay('brasa__screen',{on_close=function()
  if surface~=home then return end
  surface=nil
  -- The host can retire the whole stack on a connection or panel change.
  -- Restore Home after that navigation finishes, including while offline.
  if home_enabled then helix.timer.after(50,open) end
 end})
 surface=home
end
local function enter_brasa()
 home_enabled=true
 open()
end
local function return_home()
 if not home_enabled then return end
 S.page:set(0)
 -- The native print panel can be stacked above a Brasa home that is still open.
 -- Reopen it at the top once the old overlay has finished closing.
 if surface and surface:is_open() then surface:close() else open() end
end
local more_surface
system=require('system')(T,guard,function()return status end,busy,confirm,render)
helix.ui.on('open',function()native_menus_requested=false;enter_brasa()end)
helix.ui.on('more',function()
 if more_surface then return end
 more_surface=helix.ui.overlay('brasa__more',{
  title=T('more'),mesh=T('mesh_title'),mesh_detail=T('more_mesh_detail'),
  move=T('motion_title'),move_detail=T('more_motion_detail'),
  cal=T('cal_title'),cal_detail=T('more_cal_detail'),
  wifi=T('wifi_title'),wifi_detail=T('more_wifi_detail'),
  preferences=T('preferences'),preferences_detail=T('more_preferences_detail'),
  setup=T('setup_title'),setup_detail=T('more_setup_detail'),
  system=T('system_title'),system_detail=T('more_system_detail'),
  on_close=function()more_surface=nil end,
 })
end)
helix.ui.on('close',function()
 native_menus_requested=true
 home_enabled=false
 system.close()
 if more_surface then more_surface:close() end
 if surface then surface:close() end
end)
require('bed_mesh')(T)
refresh_maintenance=require('maintenance')(T,ready,guard,function()return status end,command,confirm)
local wifi=require('wifi')(T,confirm)
require('sound')(T,ready,S.preference_choice,S.sound_enabled)
require('alerts')(T,function()return status end,function()return S.network:get(),S.network_ip:get() end)
helix.ui.on('page',function(arg)local n=tonumber(arg);if n and n>=0 and n<=2 then S.page:set(n);render() end end)
helix.ui.on('select',function(arg)local n=math.tointeger(arg);if n and n>=1 and n<=4 then S.selected_slot:set(n);render() end end)
helix.ui.on('select_open',function(arg)local n=math.tointeger(arg);if n and n>=1 and n<=4 then S.selected_slot:set(n);S.page:set(1);render() end end)
helix.ui.on('about',function()confirm(T('about'),T('credits'),{confirm_text=T('close')})end)
local function update_preferences()
 S.dark_theme:set(current_theme=='dark' and 1 or current_theme=='light' and 0 or -1)
end
local function network_text()
 local n=network_state
 local connected=helix.printer.get('connected')
 local ip=n.ip or '--'
 local ssid=n.ssid or ''
 S.network:set(not connected and T('network_offline') or n.wifi and (ssid~='' and ssid or T('ssid_unknown')) or n.ethernet and T('ethernet') or T('no_address'))
 S.network_detail:set(not connected and 'Moonraker' or n.wifi and T('wifi_connected') or n.ethernet and T('connected') or T('no_address'))
 S.network_ip:set(connected and ip or '--')
end
network=function()
 if not helix.printer.get('connected') then network_state={};network_text();return end
 local response=helix.moonraker.call('machine.system_info');local value=response and (response.result or response) or {}
 local net=(value.system_info or {}).network or {}
 local function address(v)for _,ip in ipairs((v or {}).ip_addresses or {}) do if ip.family=='ipv4' and not ip.is_link_local then return ip.address end end end
 local ip=address(net.wlan0);local ethernet=address(net.eth0)
 local r=helix.moonraker.call('server.database.get_item',{namespace='brasa-ui',key='network'})
 local entry=r and (r.result or r) or {};local v=entry.value or {}
 if network_heartbeat==v.updated_at then network_stale=network_stale+1 else network_stale=0;network_heartbeat=v.updated_at end
 local ssid=ip and network_stale<3 and v.connected==true and type(v.ssid)=='string' and v.ssid or ''
 network_state={ip=ip or ethernet,wifi=ip~=nil,ethernet=ethernet~=nil,ssid=ssid}
 if network_stale<3 and (v.appearance=='light' or v.appearance=='dark') then
  current_theme=v.appearance
 end
 network_text()
 update_preferences()
end
helix.ui.on('network',function()
 network()
 helix.ui.overlay('brasa__network',{title=T('network_title'),printer=T('printer_status'),note=T('network_note')})
end)
local function open_preferences()
 update_preferences()
 local current_language=language
 for _,locale in ipairs(registry) do
  if locale.code==language then current_language=locale.label;break end
 end
 preferences_surface=localized_overlay('preferences',{'appearance','language','theme_dark','theme_light','sounds','printer_name'},{
  title=T('preferences'),note=T('theme_hint'),current_language=current_language,on_close=function()preferences_surface=nil end
 })
end
helix.ui.on('preferences',open_preferences)
local function rename_printer(on_saved)
 local function normalize(input) return input:match('^ *(.-) *$') end
 local name=printer_name()
 local limit=utf8.offset(name,33)
 helix.ui.edit_text({
  title=T('printer_name'),value=limit and name:sub(1,limit-1) or name,max_length=32,
  validate=function(input)
   local length=utf8.len(normalize(input))
   return length and length>0 and length<=32 and not input:find('%c') or false,T('printer_name_invalid')
  end,
  on_accept=function(input)
   local name=normalize(input)
   helix.settings.set('printer_display_name',name)
   S.printer_name:set(name)
   if on_saved then on_saved() end
  end,
 })
end
helix.ui.on('rename_printer',function() if preferences_surface then rename_printer() end end)
local function apply_theme(mode)
 if mode~='light' and mode~='dark' then return end
 if mode==current_theme then
  helix.settings.set('appearance_request','none')
  S.theme_status:set('')
  return
 end
 helix.settings.set('appearance_request',mode)
 S.theme_status:set(T(busy() and 'theme_pending' or 'theme_applying'))
end
helix.ui.on('theme',apply_theme)
local resume_setup=require('setup')(T,function()return current_theme end,apply_theme,function()
 network()
 return network_state
end,wifi,function()
 if more_surface then more_surface:close() end
end,{get=printer_name,edit=rename_printer})
helix.ui.on('language',function()
 local opts={};for n,locale in ipairs(registry) do opts[#opts+1]=locale.label;if locale.code==language then S.preference_choice:set(n-1) end end
 language_surface=localized_overlay('language',{'apply','select_language'},{title=T('language'),options=table.concat(opts,'\n')})
end)
helix.ui.on('language_save',function()
 local locale=registry[S.preference_choice:get()+1];if not locale then return end
 helix.settings.set('language',locale.code)
 if language_surface then language_surface:close() end
 if preferences_surface then
  preferences_surface:close()
  helix.timer.after(150,open_preferences)
 end
end)
helix.settings.on_change('language',function(code)
 if not catalogs[code] then return end
 language=code
 for _,key in ipairs(require('labels')) do S['t_'..key]:set(T(key)) end
 render();network_text();update_preferences()
end)
print_view=require('print_view')(T,guard,function()return status end,command,function()
 return home_enabled
end,return_home)
local saved_files=require('files')(S,T,guard,function() return status end,command,color_name,print_view.started,confirm)
require('history')(T,S.file_preview_thumb,saved_files.preview)
helix.ui.on('job',function()
 if not guard(false) then return end
 local p=status.print_stats or {}
 if p.state=='printing' then
  if print_view.can_pause() then command('PAUSE')
  else helix.ui.toast(T('print_pause_unavailable'),'info') end
 elseif p.state=='paused' then command('RESUME')
 elseif p.filename and p.filename~='' then saved_files.preview(p.filename) end
end)
helix.ui.on('cancel',function()
 confirm(T('cancel_title'),T('cancel_info'),{severity='warning',confirm_text=T('cancel_print'),cancel_text=T('keep_print'),on_confirm=function()
  if not guard(false) then return end
  local state=(status.print_stats or {}).state;if state=='printing' or state=='paused' then command('CANCEL_PRINT') end
 end})
end)
local function can_move_ifs(action,slot)
 if not guard(true) then return false end
 if action=='eject' then return true end
 local present=model.ifs_presence(status.ifs,slot)
 if present then return true end
 helix.ui.toast(present==false and T('ifs_load_empty',slot) or T('ifs_presence_unavailable'),'warning')
 return false
end
for _,action in ipairs({'load','eject'}) do
 helix.ui.on(action,function()
  local slot=S.selected_slot:get()
  if not can_move_ifs(action,slot) then return end
  confirm(T(action..'_title',slot),T('movement_warning'),{confirm_text=T(action),on_confirm=function()
   if can_move_ifs(action,slot) then command((action=='load' and 'IFS_LOAD' or 'IFS_EJECT')..' SLOT='..slot..' HOME=1') end
  end})
 end)
end
helix.ui.on('edit',function()
 if not guard(true) then return end
 edit_slot=S.selected_slot:get();local m=material(edit_slot)
 material_options={};for _,v in ipairs(model.materials)do material_options[#material_options+1]=v end
 local types={};local material_index=0
 for n,v in ipairs(material_options)do types[#types+1]=v;if v==m.type then material_index=n-1 end end
 if m.type and not table.concat(types,'|'):find('|'..m.type..'|',1,true) then
  local exists=false;for _,v in ipairs(types)do if v==m.type then exists=true end end
  if not exists and m.type:match('^[%w%-]+$') then types[#types+1]=m.type;material_options[#material_options+1]=m.type;material_index=#types-1 end
 end
 S.material_choice:set(material_index)
 color_options={}
 local color_index=0
 for n,color in ipairs(model.colors) do
  color_options[n]=color[2]
  if '#'..color[2]==(m.color or ''):upper() then color_index=n-1 end
 end
 local current=(m.color or ''):match('^#(%x%x%x%x%x%x)$')
 S.has_custom_color:set(0)
 if current then
  local found=false
  for _,value in ipairs(color_options) do
   if value==current:upper() then found=true;break end
  end
  if not found then
   color_options[#color_options+1]=current:upper()
   color_index=#color_options-1
   S.custom_color_value:set(tonumber(current,16))
   S.has_custom_color:set(1)
  end
 end
 S.color_choice:set(color_index)
 S.edit_color_value:set(tonumber(color_options[color_index+1],16))
 S.edit_color_name:set(color_name(color_options[color_index+1]))
 temp_options={false};local temps={T('automatic')};local temp_index=0
 for n=180,300,5 do temp_options[#temp_options+1]=n;temps[#temps+1]=n..'°C';if m.temp and round(m.temp)==n then temp_index=#temps-1 end end
 if m.temp and temp_index==0 and m.temp>=150 and m.temp<=350 then temp_options[#temp_options+1]=round(m.temp);temps[#temps+1]=round(m.temp)..'°C';temp_index=#temps-1 end
 S.temp_choice:set(temp_index)
 edit_surface=localized_overlay('edit',{'color','edit_hint','handling_temp','material','save'},{title=T('edit_ifs'),materials=table.concat(types,'\n'),temperatures=table.concat(temps,'\n')})
end)
helix.ui.on('palette',function()
 local attrs={title=T('color'),current_color=T('current_color')}
 for _,color in ipairs(model.colors) do attrs[color[1]]=T(color[1]) end
 palette_surface=helix.ui.overlay('brasa__palette',attrs)
end)
helix.ui.on('choose_color',function(arg)
 local choice=tonumber(arg)
 local hex=choice and color_options[choice+1]
 if not hex then return end
 S.color_choice:set(choice)
 S.edit_color_value:set(tonumber(hex,16))
 S.edit_color_name:set(color_name(hex))
 if palette_surface then palette_surface:close() end
end)
helix.ui.on('material_changed',function()S.temp_choice:set(0)end)
helix.ui.on('edit_save',function()
 if not guard(true) or not edit_slot then return end
 local typ=material_options[S.material_choice:get()+1];local color=color_options[S.color_choice:get()+1];local temperature=temp_options[S.temp_choice:get()+1]
 if not typ or not color or temperature==nil then helix.ui.toast(T('invalid_choice'),'warning');return end
 local existing=material(edit_slot)
 local changes={}
 if typ~=existing.type then changes[#changes+1]='TYPE='..typ end
 if '#'..color~=(existing.color or ''):upper() then changes[#changes+1]='COLOR='..color end
 if (temperature or nil)~=existing.temp then changes[#changes+1]='TEMP='..(temperature and tostring(temperature) or '""') end
 if #changes>0 and not command('IFS_SET_MATERIAL SLOT='..edit_slot..' '..table.concat(changes,' ')) then return end
 if edit_surface then edit_surface:close() end
end)
helix.ui.on('temperature',function(arg)
 if not guard(false) then return end
 local heater=arg=='bed' and 'heater_bed' or 'extruder';local max=heater=='extruder' and 300 or 110
 helix.ui.edit_number({title=T(heater=='extruder' and 'nozzle_temp' or 'bed_temp'),value=(status[heater] or {}).target or 0,min=0,max=max,unit='°C',on_accept=function(n)
  if guard(false) then command('SET_HEATER_TEMPERATURE HEATER='..heater..' TARGET='..round(n)) end
 end})
end)
local function set_fan(n)if guard(false) then command('SET_FAN_SPEED FAN=fanM106 SPEED='..string.format('%.3f',math.max(0,math.min(100,n))/100))end end
-- The live value updates the slider while idle. Dragging is only a draft,
-- and releasing once sends a command after fetching fresh printer status.
helix.ui.on('fan_press',function() dragging_fan=true end)
helix.ui.on('fan_change',function()
 if dragging_fan then S.fan_draft_text:set(S.fan_draft:get()..'%') end
end)
helix.ui.on('fan_release',function()
 if not dragging_fan then return end
 local requested=S.fan_draft:get()
 dragging_fan=false
 set_fan(requested)
end)
helix.ui.on('fan_abort',function()
 dragging_fan=false
 render()
end)
helix.ui.on('fan_set',function()
 if not guard(false) then return end
 local t=status.thermal_fan or {};local part=status['fan_generic fanM106'] or {}
 helix.ui.edit_number({title=T('fan_set'),value=round((t.requested_speed or part.speed or 0)*100),min=0,max=100,unit='%',on_accept=set_fan})
end)
helix.ui.on('adaptive',function()
 if not guard(false) then return end
 local t=status.thermal_fan or {};if t.enabled==nil then helix.ui.toast(T('adaptive_missing'),'warning');return end
 local enabled=t.enabled
 confirm(T(enabled and 'adaptive_disable' or 'adaptive_enable'),T('adaptive_info'),{confirm_text=T('confirm'),on_confirm=function()if guard(false)then command('THERMAL_FAN ENABLE='..(enabled and '0' or '1'))end end})
end)
local subscriptions={}
for name,fields in pairs(objects) do
 if name~='pause_resume' then subscriptions[name]=fields end
end
helix.moonraker.subscribe(subscriptions,function(delta,snapshot)
 if type(delta)~='table' then return end
 if snapshot then status={} end
 for object,fields in pairs(delta)do
  if object=='display_status' then status[object]=fields -- a null M117 clears the sole subscribed field
  else
   local previous=status[object] or {}
   if object=='ad5x_setup' and (fields.state=='done' or fields.state=='idle' or fields.state=='running'
          or fields.step_started and fields.step_started~=previous.step_started) then
    previous.prompt=nil -- Null prompt values are omitted in Lua subscription deltas.
   end
   for k,v in pairs(fields)do previous[k]=v end
   status[object]=previous
  end
 end
 render()
end)
helix.printer.watch('connected',function()render();network_text()end)
helix.printer.watch('klippy_state',function()render()end)
helix.printer.watch('progress',function()render()end)
helix.timer.every(10000,network)
helix.timer.after(1000,function()network();refresh()end)
local host_boot_managed=false
local function open_at_startup()
 if native_menus_requested then return end
 enter_brasa()
 helix.timer.after(150,function()
  local state=(status.ad5x_setup or {}).state
  if not native_menus_requested and surface and surface:is_open()
      and not busy() and state~='running' and state~='waiting_user' then
   resume_setup()
  end
 end)
end
helix.ui.on('boot',function(state)
 host_boot_managed=true
 if state=='ready' then
  open_at_startup()
 elseif state=='wizard' then
  home_enabled=false
  if surface then surface:close() end
 end
end)
-- Keep the timed handoff on older builds of the panel that do not send the boot event.
if helix.settings.get('setup_step')=='done' then
 helix.timer.after(150,function()
  if not host_boot_managed and not native_menus_requested then enter_brasa() end
 end)
end
helix.timer.after(4000,function()
 if not host_boot_managed then open_at_startup() end
end)
helix.timer.after(8000,function()
 if startup_waiting then
  startup_waiting=false
  render()
 end
end)
render();network_text();update_preferences()
