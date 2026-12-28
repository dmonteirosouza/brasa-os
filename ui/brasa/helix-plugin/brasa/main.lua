-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
-- Brasa OS: native HelixScreen XML/Lua. Rendering never heats or moves.
local model = require('model')
local messages = require('messages')
local previews = require('previews')
local timeline = require('timeline')
local calibration_active = require('calibration_plan').active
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
for _,k in ipairs({'state_text','network','network_detail','network_ip','nozzle','nozzle_target','bed','bed_target','filename','progress_text','job_time','job_remaining','job_action','ifs_state','selection','ifs_hint','fan_applied','fan_requested','fan_reason','hotend_fan','pcb_fan','stage','job_phases','thumbnail'}) do str(k) end
for _,k in ipairs({'page','selected_slot','progress','printing','can_stop','manual_locked','ifs_locked','job_disabled','has_thumbnail','preference_choice','material_choice','color_choice','temp_choice'}) do int(k) end
S.manual_locked:set(1);S.ifs_locked:set(1);S.job_disabled:set(1);S.selected_slot:set(2)
int('can_skip')
str('logo','A:/data/ad5x/helixscreen/cache/plugins/default/brasa/icons/flame.png')
for i=1,4 do
 str('material'..i);str('slot_state'..i);str('color_name'..i)
 int('color'..i,0x808080)
 int('empty_slot'..i)
end
for _,key in ipairs({'nozzle_state','bed_state','job_material','fan_nozzle','fan_draft_text',
                      'adaptive_badge','edit_color_name'}) do str(key) end
for _,key in ipairs({'loaded_slot','fan_draft','fan_locked','adaptive_on',
                      'adaptive_locked','edit_color_value','custom_color_value','has_custom_color'}) do int(key) end
int('state_color',0x70d5a1)
local labels=require('labels')
for _,key in ipairs(labels.shared) do str('t_'..key,T(key)) end
-- Only one main-panel page is visible, so its labels can share subjects.
for i=1,#labels.pages[2] do str('page_label'..i,'') end
local function update_page_labels(page)
 for i,key in ipairs(labels.pages[page]) do S['page_label'..i]:set(T(key)) end
end
local function set_page(page)
 update_page_labels(page)
 S.page:set(page)
end
update_page_labels(0)
str('theme_status','')
local function printer_name()
 local name=helix.settings.get('printer_display_name')
 return type(name)=='string' and name~='' and name or 'AD5X'
end
str('printer_name',printer_name())
int('dark_theme',-1)
int('setting_toggle',-1)
int('chamber_light',-1)
str('file_page');str('file_preview_thumb');str('job_summary');str('job_step')
int('file_count');int('job_color');int('job_stage')
for i=1,8 do str('file_name'..i);str('file_thumb'..i) end
for i=1,4 do int('job_slot'..i) end
local current_theme
local status,surface={},nil
local update_layer=require('current_layer')(T,function()return status end)
local requesting_resume
local cancelling_print=false
local resume_confirmation_open=false
local last_resume_failed=false
local resume_notice_seen,resume_notice_pending={},false
local home_enabled=false
local pending_sidebar
local startup_waiting=true
local native_menus_requested=false
local edit_surface,palette_surface,language_surface,preferences_surface,edit_slot
local pending_material={}
local saving_material_slot
local dragging_fan=false
local applied_ring=helix.canvas("fan_ring")
local print_timeline_width=255
local draw_print_stages=timeline.renderer(helix.canvas('print_timeline'),T,print_timeline_width)
local last_stage_rows
local last_ring_value
local material_options,color_options,temp_options={},{},{}
local phase,observed,last_file,last_state=nil,{},nil,nil
local track_extrusion=model.track_extrusion()
local layer_start_duration,layer_start_progress
local thumb_file,thumb_request='',0
local slicer_estimate
local thumb_timer
local preview_available=false
local network_state={};local network_heartbeat,network_stale=nil,0
local render,refresh,network,request_thumbnail,print_view,saved_files,refresh_maintenance,refresh_refill,offer_resume_notice
local function round(x)return math.floor((tonumber(x) or 0)+0.5)end
local function pct(x)return tostring(round((tonumber(x) or 0)*100))..'%'end
local function ready()return helix.printer.get('connected')==true and helix.printer.get('klippy_state')=='ready'end
local function chamber_light()
 local color=((status['led chamber_led'] or {}).color_data or {})[1]
 local white=type(color)=='table' and color[4]
 if not ready() or type(white)~='number' then return -1 end
 return white>0 and 1 or 0
end
local function busy()
 local p=model.job(status);local i=status.ifs or {}
 return requesting_resume~=nil or p.state=='printing' or p.state=='paused' or p.state=='recovering'
     or i.busy==true or (i.operation and i.operation~='')
end
local function manual_controls_allowed(s)
 return not requesting_resume and model.manual_controls_allowed(s)
end
local function can_save_material()
 return not requesting_resume and model.can_save_material(status)
end
local function interrupted_print()
 local saved=(status.ad5x_resume or {}).interrupted
 local p=status.print_stats or {}
 if not ready() or not saved or not p.state or p.state=='printing' or p.state=='paused'
    or (status.virtual_sdcard or {}).is_active then return end
 if type(saved.filename)=='string' and saved.filename~=''
    and type(saved.checkpoint)=='string' and saved.checkpoint:match('^%x+%-%x+$') then return saved end
end
local function resume_blocked()
 return busy() or calibration_active(status.ad5x_setup or {})
end
local function stoppable_job()
 if not ready() then return end
 local job,recovery=model.job(status)
 local checkpoint=recovery and recovery.checkpoint
 if job.filename and job.filename~='' and (job.state=='printing' or job.state=='paused'
       or job.state=='recovering' and checkpoint) then return job,checkpoint end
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

local function refill_guide(refill)
 return ({active='refill_guide_wait',tail='refill_guide_tail',tube='refill_guide_tail',
          failed='refill_guide_failed'})[refill.blocked]
end

local function refill_headline(refill)
 if refill.blocked=='active' then return 'refill_progress' end
 if refill.blocked=='tail' or refill.blocked=='tube' then return 'refill_tail_blocked' end
 return 'refill_failed_short'
end

local function stage_progress(file,p,recovery,refill)
 if file~=last_file or (p.state=='printing' and last_state~='printing' and last_state~='paused') then observed={};phase=nil end
 last_file,last_state=file,p.state
 local current=model.phase(status)
 local soak=status.ad5x_soak or {}
 if p.state=='printing' and soak.soak_state=='waiting' then current='phase_soak' end
 if p.state=='printing' and current~=phase then
  -- Mark only phases actually observed, never preceding indices in a fixed order.
  timeline.record_print_phase(observed,phase)
  phase=current
 end
 if p.state=='complete' then timeline.record_print_phase(observed,phase) end
 local duration=current=='phase_soak' and ((status.display_status or {}).message or ''):match('%d+:%d%d')
 if current=='phase_soak' and type(soak.soak_remaining)=='number' then
  local seconds=math.ceil(soak.soak_remaining)
  duration=('%d:%02d'):format(seconds//60,seconds%60)
 end
 local ifs=status.ifs or {}
 local swapping=p.state=='printing' and ifs.busy and ifs.operation=='swap' and (ifs.target_channel or 0)>0
 local failure=p.state=='error' and (status.print_stats or {}).message
 S.stage:set(failure and messages.describe(T,failure,'phase_error')
    or swapping and T('phase_swap',ifs.target_channel) or T(current)..(duration and ' · '..duration or ''))
 local online=ready()
 local state=online and p.state or 'idle'
 local title=recovery and 'recovery_phases' or 'print_phases'
 S.job_phases:set(T(title))
  local rows,guide
  if refill then
   local old,new=tonumber(refill.from_slot),tonumber(refill.to_slot)
   local heading=old and old>=1 and new and new>=1 and T('refill_route',old,new) or T('refill_title')
   local step='refill_step_'..(refill.step or '')
   title=heading
   S.job_phases:set(heading)
   S.stage:set(T(refill.blocked=='active' and (catalogs.en[step] and step or 'pause_wait') or 'refill_check_ifs'))
   rows,guide=timeline.refill_rows(refill),refill_guide(refill)
  else
   rows=recovery and timeline.recovery_rows(recovery,state)
        or timeline.print_rows(online and observed or {},current,phase,state,soak.soak_state)
  end
  local key={language,title,guide or ''}
 for _,row in ipairs(rows) do key[#key+1]=row.label..':'..row.state end
 key=table.concat(key,'|')
 if key~=last_stage_rows then
  last_stage_rows=key
  for i,row in ipairs(rows) do
   row.x,row.y,row.width=0,(i-1)*24,print_timeline_width
  end
  draw_print_stages(rows,guide)
 end
end
render=function()
 local p,recovery=model.job(status)
 local starting=requesting_resume and not recovery
 local saved=not recovery and (starting and requesting_resume.saved or interrupted_print())
 local ok=ready();local i=status.ifs or {};local tf=status.thermal_fan or {}
 local refill=ok and model.refill(status)
 local failed=ok and (status.ad5x_resume or {}).failed==true
 if failed and not last_resume_failed then helix.ui.toast(T('resume_failed'),'error') end
 last_resume_failed=failed
 if ok then startup_waiting=false end
 local printing=p.state=='printing' or p.state=='paused'
 local recovering=p.state=='recovering'
 local state=({printing='printing',recovering='resuming_print',paused='paused',complete='idle_done',standby='ready',cancelled='idle_cancelled',error='print_error'})[p.state] or 'ready'
 S.state_text:set(T(ok and (starting and 'resuming_print' or saved and 'interrupted_print' or state)
                    or startup_waiting and 'startup_connecting' or 'disconnected'))
 S.state_color:set(not ok and (startup_waiting and 0xb96832 or 0xb43b45) or starting and 0x3263b8 or (saved or p.state=='paused') and 0xb96832 or (p.state=='printing' or recovering) and 0x3263b8 or p.state=='error' and 0xb43b45 or 0x16865a)
 local manual_locked=not ok or not manual_controls_allowed(status)
 S.printing:set(ok and (p.state=='printing' and 1 or p.state=='paused' and 2) or 0)
 S.manual_locked:set(manual_locked and 1 or 0)
 -- 0 enables all controls, 1 locks the controls, 2 leaves only editing enabled.
 S.ifs_locked:set(not ok and 1 or not manual_locked and i.connected==true and 0
     or model.can_edit_material(status) and 2 or 1)
 S.chamber_light:set(chamber_light())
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
 local file=saved and saved.filename or p.filename or ''
 S.filename:set(file~='' and file:gsub('.*/','') or T('no_file'))
 local stats=saved and (saved.print_stats or {}) or p
 local info=stats.info or {};local seconds=stats.print_duration or 0
 local layers_started=model.layers_started(status,p,recovery)
 local preparing=p.state=='printing' and not recovery and not layers_started
 local reported=helix.printer.get('progress')
 local sd_progress=(status.virtual_sdcard or {}).progress
 local progress=recovery and (recovering and recovery.progress or sd_progress or recovery.progress)
 local prog=preparing and 0 or (progress and round(progress*100)) or reported or round((sd_progress or 0)*100)
 S.progress:set(ok and (saved and round((saved.progress or 0)*100) or prog) or 0)
 local progress_text=(starting or recovering) and T('resuming_short') or saved and T('interrupted_short') or preparing and T('preparing_short')
                     or printing and prog..'%' or T(p.state=='complete' and 'done'
                        or p.state=='error' and 'phase_error' or 'ready')
 if refill then progress_text=T(refill_headline(refill)) end
 S.progress_text:set(ok and progress_text or '--')
 local elapsed=math.floor((stats.total_duration or seconds)/60)
 local time_text=T('elapsed_short',model.minutes(elapsed))
 if saved then
  time_text=(stats.total_duration or 0)>0 and T('elapsed_short',model.duration(stats.total_duration,T)) or ''
 end
 local new_job=file~=last_file or (p.state=='printing' and last_state~='printing' and last_state~='paused')
 local just_completed=p.state=='complete' and file==last_file
    and (last_state=='printing' or last_state=='paused' or last_state=='recovering')
 if new_job then
  layer_start_duration,layer_start_progress=nil,nil
 end
 local remaining
 local file_estimate=not new_job and file==thumb_file and slicer_estimate
 if printing and layers_started and prog>=0 and prog<100 then
  if file_estimate then remaining=file_estimate*(1-prog/100) end
  -- With no slicer estimate, measure progress only after layers start.
  if not layer_start_duration then layer_start_duration,layer_start_progress=seconds,prog end
  local layer_seconds=seconds-layer_start_duration
  local layer_progress=prog-layer_start_progress
  if not remaining and layer_seconds>=30 and layer_progress>=5 then
   remaining=layer_seconds*(100-prog)/layer_progress
  end
 end
 local current_layer,total_layers=tonumber(info.current_layer),tonumber(info.total_layer)
 if current_layer and current_layer>0 and total_layers and total_layers>0 then
  local layer_text=T('layers',current_layer,total_layers)
  time_text=time_text~='' and time_text..' · '..layer_text or layer_text
 end
 S.job_time:set(ok and file~='' and time_text or T('no_data'))
 S.job_remaining:set(ok and printing and file~='' and prog<100 and
  (remaining and T('remaining_short',model.minutes(math.max(1,round(remaining/60))))
   or preparing and file_estimate and T('print_initial_estimate',model.minutes(math.max(1,round(file_estimate/60))))
   or T('remaining_pending')) or '')
 local pause_blocked=p.state=='printing' and print_view and not print_view.can_pause()
 local job_action=p.state=='printing' and 'pause' or p.state=='paused' and 'resume' or 'reprint'
 if pause_blocked then job_action=preparing and 'pause_preparing' or 'pause_wait' end
 if recovering then job_action='resuming_short' end
 if saved then job_action='resume_interrupted' end
 if requesting_resume then job_action='resuming_short' end
 if refill then job_action=refill.blocked=='active' and 'pause_wait' or 'resume' end
 S.job_action:set(T(job_action))
 S.job_disabled:set((not ok or refill or pause_blocked or recovering or requesting_resume or
   saved and resume_blocked() or not printing and file=='') and 1 or 0)
 S.can_stop:set(not cancelling_print and stoppable_job() and 1 or 0)
 local loaded=not ok and T('ifs_no_data') or i.channel and i.channel>0 and T('in_head',i.channel) or T('no_loaded')
 if S.page:get()==0 then S.page_label6:set(loaded) end
 local loaded_slot=ok and tonumber(i.channel) or 0
 S.loaded_slot:set(loaded_slot)
 local active_material=loaded_slot>0 and material(loaded_slot).type
 S.job_material:set((printing or recovering) and active_material and T('job_material',active_material,loaded_slot) or '')
 local selected=S.selected_slot:get()
 local presence_known=ok and i.connected==true and type(i.loaded_channels)=='table'
 for n=1,4 do
  local present=false
  for _,c in ipairs(i.loaded_channels or {}) do
   if c==n then present=true;break end
  end
  local empty=presence_known and not present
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
 elseif i.operation=='prefeed' and (i.target_channel or 0)>0 then
  local key=i.phase=='feeding' and 'ifs_prefeed_pull' or 'ifs_prefeed_select'
  ifs_state=T(key,i.target_channel)
 elseif model.ifs_operating(status) then
  ifs_state=T('ifs_busy')
 else
  ifs_state=T('slots_summary',loaded)
 end
 S.ifs_state:set(ifs_state)
 S.can_skip:set(ok and helix.ui.brasa_skip_objects and model.can_skip_piece(status) and 1 or 0)
 local reserve=type(i.refill_preferred)=='table' and i.refill_preferred[tostring(selected)]
 if S.page:get()==1 then
  S.page_label6:set(reserve and T('reserve_selected',reserve) or T('reserve'))
 end
 local m=material(selected);S.selection:set(T('slot_material',selected,m.type or T('undefined'))..(m.temp and ' · '..round(m.temp)..'°C' or ''))
 local ifs_hint=S.ifs_locked:get()==0 and 'ifs_idle_hint'
     or S.ifs_locked:get()==2 and 'ifs_edit_available' or 'ifs_locked_hint'
 S.ifs_hint:set(T(ifs_hint))
 local part=status['fan_generic fanM106'] or {}
 local applied=tf.applied_speed or part.speed
 local requested=tf.requested_speed or part.speed
 S.fan_applied:set(ok and applied and pct(applied) or '--%')
 S.fan_requested:set(T('requested',ok and requested and pct(requested) or '--'))
 local actual=S.nozzle:get()
 local target=S.nozzle_target:get()
 S.fan_nozzle:set(target~='' and actual..' '..target or actual)
 if S.page:get()==2 then
  draw_fan_ring(ok and math.max(0,math.min(100,round((applied or 0)*100))) or 0)
 end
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
 stage_progress(file,p,recovery,refill)
 if saved then S.stage:set(T('checkpoint_saved')) end
 if requesting_resume and not recovering then S.stage:set(T('starting_recovery')) end
 if not ok then S.stage:set(T(startup_waiting and 'startup_wait' or 'connection_guidance')) end
 if ok and (file~=thumb_file or new_job and printing) then request_thumbnail(file) end
 if print_view then print_view.update() end
 if just_completed and saved_files then saved_files.print_completed() end
 update_layer()
 if refresh_maintenance then refresh_maintenance() end
 if refresh_refill then refresh_refill() end
 if offer_resume_notice then offer_resume_notice(saved) end
end
local objects={
 print_stats=true,ifs=true,ifs_materials=true,thermal_fan=true,
 display_status={'message'},
 extruder={'temperature','target','pressure_advance'},
 heater_bed={'temperature','target'},
 virtual_sdcard={'progress','is_active','file_position'},
 gcode_move={'speed_factor','extrude_factor','homing_origin','gcode_position','absolute_coordinates'},
 motion_report={'live_velocity','live_extruder_velocity'},
 toolhead={'homed_axes','position','axis_minimum','axis_maximum'},pause_resume={'is_paused'},
 ad5x_setup={'step','state','message','progress','pending_save','prompt','action','action_arg','step_started','zoffset','soak_temperatures','purge_box'},
 ['led chamber_led']={'color_data'},
 ['fan_generic fanM106']={'speed'},
 ['heater_fan heat_fan']={'speed'},
 ['fan_generic pcb_fan']={'speed'},
}
local print_detail={ad5x_soak={'soak_state','soak_remaining'},exclude_object={'objects'}}
local function read_print_detail()
 local reply=helix.moonraker.query(print_detail)
 local result=reply and (reply.result or reply)
 return result and result.status
end
local function refresh_print_detail()
 local p=status.print_stats or {}
 if not ready() or p.state~='printing' and p.state~='paused' then return end
 local detail=read_print_detail()
 if not detail then return end
 status.ad5x_soak=detail.ad5x_soak
 status.exclude_object=detail.exclude_object
 render()
end
local function read_recovery()
 local response=helix.moonraker.query({ad5x_resume={'recovery','interrupted','preparing','failed'}})
 local result=response and (response.result or response)
 if not result or type(result.status)~='table' then return false end
 return true,result.status.ad5x_resume
end
local function settle_resume(latest)
 local request=requesting_resume
 if not request or not latest then return false end
 if latest.recovery or latest.failed==true and not request.previous_failure then
  requesting_resume=nil
  return true
 end
 if latest.failed==false then request.previous_failure=false end
 return false
end
refresh=function()
 local r,err=helix.moonraker.query(objects)
 if not r then return false,err end
 local value=r.result or r;if type(value.status)~='table' then return false,T('invalid_status') end
 local recovery_ok,recovery=read_recovery()
 if not recovery_ok then recovery=status.ad5x_resume end
 status=value.status
 if (status.print_stats or {}).state=='printing' or (status.print_stats or {}).state=='paused'
     or (status.print_stats or {}).state=='complete' then
  local detail=read_print_detail() or {}
  status.ad5x_soak=detail.ad5x_soak
  status.exclude_object=detail.exclude_object
 end
 status.ad5x_resume=recovery
 status.brasa_extruding=track_extrusion(status,status.motion_report~=nil)
 if recovery_ok then settle_resume(recovery) end
 render();return true,nil,recovery_ok
end
local function refresh_recovery()
 if not ready() then return end
 local ok,current=read_recovery()
 if not ok then return end
 local previous=status.ad5x_resume or {}
 local latest=current or {}
 local old,new=previous.recovery,latest.recovery
 local saved_before=(previous.interrupted or {}).checkpoint
 local saved_now=(latest.interrupted or {}).checkpoint
 status.ad5x_resume=current
 local settled=settle_resume(current)
 if not settled and previous.failed==latest.failed and saved_before==saved_now and (old==new or type(old)=='table' and type(new)=='table'
    and old.stage==new.stage and old.filename==new.filename and old.progress==new.progress
    and old.checkpoint==new.checkpoint) then return end
 render()
end
local function guard(idle,require_recovery)
 local ok,err,recovery_fresh=refresh()
 if not ok or not ready() then
  helix.ui.toast(messages.describe(T,err,'disconnected'),'warning')
  return false
 end
 if (idle or require_recovery) and not recovery_fresh then helix.ui.toast(T('unavailable',T('no_data')),'warning');return false end
 if idle and (not manual_controls_allowed(status) or (status.ifs or {}).connected~=true) then helix.ui.toast(T('busy_warning'),'warning');return false end
 return true,recovery_fresh
end
local function guard_material_edit()
 local ok,recovery_fresh=guard(false)
 if not ok then return false end
 if model.can_edit_material(status) then return true,recovery_fresh end
 helix.ui.toast(T('ifs_offline'),'warning')
 return false
end
local function guard_file_action(start_print)
 if not guard(false,start_print) then return false end
 if not start_print then return true end
 local block=requesting_resume and 'busy_warning' or model.print_start_block(status)
 if block then helix.ui.toast(T(block),'warning');return false end
 return true
end
local function command(line)
 local ok,err=helix.gcode(line)
 if not ok then helix.ui.toast(messages.describe(T,err),'error') end
 helix.timer.after(500,refresh)
 return ok
end
local function show_resume_confirmation(saved,notice)
 if not home_enabled or S.page:get()~=0 or resume_confirmation_open or resume_blocked() then return end
 local stats=saved.print_stats or {}
 local info=stats.info or {}
 local details={(saved.filename:gsub('[%c]',' '))}
 if info.current_layer and info.total_layer then details[#details+1]=T('layers',info.current_layer,info.total_layer) end
 if (stats.total_duration or 0)>0 then
  details[#details+1]=T('elapsed_short',model.duration(stats.total_duration,T))
 end
 details[#details+1]=''
 details[#details+1]=T('resume_safety')
 if confirm(T(notice and 'interrupted_print' or 'resume_interrupted'),table.concat(details,'\n'),{
  confirm_text=T('resume_interrupted'),
  cancel_text=notice and T('setup_later') or nil,
  on_dismiss=function()resume_confirmation_open=false end,
  on_confirm=function()
   -- Keep navigation locked across the async status check and the handoff
   -- from the accepted request to the firmware's first recovery stage.
   local ready_to_check=guard(false)
   resume_confirmation_open=false
   if not ready_to_check or not home_enabled then return end
   local current=interrupted_print()
   if not current or current.checkpoint~=saved.checkpoint then
    helix.ui.toast(T('resume_checkpoint_changed'),'warning');return
   end
   if resume_blocked() then helix.ui.toast(T('busy_warning'),'warning');return end
   local request={saved=saved,previous_failure=(status.ad5x_resume or {}).failed==true}
   requesting_resume=request
   set_page(0)
   render()
   local accepted=command('RESUME_INTERRUPTED CONFIRM=1 BACKGROUND=1 CHECKPOINT='..saved.checkpoint)
   if requesting_resume~=request then return end
   if not accepted then
    requesting_resume=nil
    render()
    return
   end
   helix.timer.after(10000,function()
    if requesting_resume~=request then return end
    refresh_recovery()
    if requesting_resume~=request then return end
    requesting_resume=nil
    helix.ui.toast(T('resume_start_timeout'),'warning')
    render()
   end)
   refresh()
  end,
 }) then
  resume_confirmation_open=true
  resume_notice_seen[saved.checkpoint]=true
 end
end
local function confirm_resume()
 if resume_confirmation_open or requesting_resume then return end
 if not guard(false) then return end
 local saved=interrupted_print()
 if not saved then return end
 if resume_blocked() then helix.ui.toast(T('busy_warning'),'warning');return end
 show_resume_confirmation(saved)
end
request_thumbnail=function(file)
 if thumb_timer then thumb_timer:cancel();thumb_timer=nil end
 thumb_file=file;thumb_request=thumb_request+1
 slicer_estimate=nil
 local request=thumb_request;preview_available=false;S.thumbnail:set('');S.has_thumbnail:set(0)
 if file=='' then return end
 local function show_thumbnail(path)
  if not path or request~=thumb_request then return end
  S.thumbnail:set(path)
  preview_available=true
  S.has_thumbnail:set(ready() and 1 or 0)
 end
 helix.timer.after(50,function()
  if request~=thumb_request then return end
  local reply=helix.moonraker.call('server.files.metadata',{filename=file})
  if request~=thumb_request then return end
  local metadata=reply and (reply.result or reply)
  local estimate=type(metadata)=='table' and tonumber(metadata.estimated_time)
  if estimate and estimate>0 and estimate<365*24*3600 then
   slicer_estimate=estimate
   render()
  end
  local embedded=previews.slicer_thumbnail(file,metadata)
  if embedded then show_thumbnail(embedded);return end
  local timer=previews.thumbnail('job_thumbnail',file,function(path)
   if request~=thumb_request then return end
   thumb_timer=nil
   show_thumbnail(path)
  end)
  if request==thumb_request then thumb_timer=timer
  elseif timer then timer:cancel() end
 end)
end
local function localized_overlay(component, labels, attrs)
 for _,key in ipairs(labels) do attrs[key]=T(key) end
 return submenus.show('brasa__'..component,attrs)
end
offer_resume_notice=function(saved)
 if not home_enabled or not surface or S.page:get()~=0 or helix.settings.get('setup_step')~='done'
    or not saved or resume_notice_seen[saved.checkpoint] or resume_notice_pending
    or pending_sidebar or resume_confirmation_open or resume_blocked() then return end
 resume_notice_pending=true
 helix.timer.after(250,function()
  resume_notice_pending=false
  if not home_enabled or not surface or not surface:is_open() or S.page:get()~=0 or pending_sidebar
      or helix.settings.get('setup_step')~='done' or resume_notice_seen[saved.checkpoint] or resume_blocked() then return end
  local current=interrupted_print()
  if current and current.checkpoint==saved.checkpoint then show_resume_confirmation(current,true) end
 end)
end
local function open(on_open)
 if not home_enabled or surface then return end
 local home
 home=helix.ui.overlay('brasa__screen',{on_open=on_open,on_close=function()
  if surface~=home then return end
  surface=nil
  -- The host can retire the whole stack on a connection or panel change.
  -- Restore Home after that navigation finishes, including while offline.
  if home_enabled then helix.timer.after(50,pending_sidebar or open) end
 end})
 surface=home
end
local function enter_brasa()
 home_enabled=true
 open()
 if print_view then print_view.update() end
 offer_resume_notice(interrupted_print())
end
local function return_home(raise_home)
 if not home_enabled then return end
 set_page(0)
 if not surface then
  open()
 elseif raise_home and surface:is_open() then
  -- An automatically opened print status can have the native panel underneath.
  surface:close()
 end
end
local more_surface
local close_system=require('system')(T,guard,function()return status end,busy,confirm)
helix.ui.on('open',function()native_menus_requested=false;enter_brasa()end)
local function open_more()
 if more_surface then return end
 more_surface=submenus.show('brasa__more',{
  title=T('more'),mesh=T('mesh_title'),mesh_detail=T('more_mesh_detail'),
  move=T('motion_title'),move_detail=T('more_motion_detail'),
  cal=T('cal_title'),cal_detail=T('more_cal_detail'),
  wifi=T('wifi_title'),wifi_detail=T('more_wifi_detail'),
  soak=T('bed_soak_title'),soak_detail=T('bed_soak_detail'),
  preferences=T('preferences'),preferences_detail=T('more_preferences_detail'),
  setup=T('setup_title'),setup_detail=T('more_setup_detail'),
  system=T('system_title'),system_detail=T('more_system_detail'),
  on_close=function()more_surface=nil end,
 })
end
helix.ui.on('more',open_more)
helix.ui.on('close',function()
 native_menus_requested=true
 home_enabled=false
 pending_sidebar=nil
 close_system()
 if more_surface then more_surface:close() end
 if surface then surface:close() end
end)
require('service_tools')(T,ready,guard,function()return status end,manual_controls_allowed,command,confirm,
 S.preference_choice,S.setting_toggle)
require('bed_mesh')(T)
local open_calibration
refresh_maintenance,open_calibration=require('maintenance')(T,ready,guard,function()return status end,command,confirm,manual_controls_allowed,S.preference_choice)
local wifi=require('wifi')(T,confirm)
require('sound')(T,ready,S.preference_choice,S.setting_toggle)
refresh_refill=require('refill')(T,ready,guard,function()return status.ifs end,command,S.setting_toggle,S.preference_choice)
require('reserve')(T,guard,function()return status.ifs end,command,S.selected_slot,S.preference_choice,
 function(slot)return S['color_name'..slot]:get() end)
require('alerts')(T,function()return status end,function()return S.network:get(),S.network_ip:get() end)
helix.ui.on('page',function(arg)
 if resume_confirmation_open or requesting_resume then return end
 local n=tonumber(arg);if n and labels.pages[n] then set_page(n);render() end
end)
helix.ui.on('select',function(arg)
 local n=tonumber(arg)
 if not edit_slot and n and n>=1 and n<=4 then S.selected_slot:set(n);render() end
end)
helix.ui.on('select_open',function(arg)
 if resume_confirmation_open or requesting_resume then return end
 local n=tonumber(arg);if n and n>=1 and n<=4 then S.selected_slot:set(n);set_page(1);render() end
end)
helix.ui.on('about',function()
 local reply=ready() and helix.moonraker.call('machine.kiln_os.info')
 local info=type(reply)=='table' and (reply.result or reply)
 local version=info and info.os_version
 local title=T('about')
 if type(version)=='string' and version~='' then title=title..' · '..version end
 confirm(title,T('credits'),{confirm_text=T('close')})
end)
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
 submenus.show('brasa__network',{title=T('network_title'),printer=T('printer_status'),note=T('network_note')})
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
end,{get=printer_name,edit=rename_printer},{open=open_calibration,read=function()
 if not ready() then return {} end
 local reply=helix.moonraker.query({ad5x_setup={'results','pending_save'},ifs={'connected'}})
 local found=reply and (reply.result or reply).status or {}
 local setup=found.ad5x_setup or {}
 local results=setup.results or {}
 return {selfcheck=results.selfcheck,ifs=(found.ifs or {}).connected==true,
         pending_save=setup.pending_save==true,
         calibrated=not setup.pending_save and results.pid and results.mesh and results.shaper
              and results.zoffset and type(results.finish)=='string' and results.finish:match('^Saved;')~=nil}
end})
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
 for _,key in ipairs(labels.shared) do S['t_'..key]:set(T(key)) end
 update_page_labels(S.page:get())
 render();network_text();update_preferences()
end)
print_view=require('print_view')(T,guard,function()return status end,command,function()
 return home_enabled
end,return_home,function()
 if resume_confirmation_open or requesting_resume then return true end
 if not interrupted_print() then return false end
 confirm_resume()
 return true
end,confirm,ready)
saved_files=require('files')(S,T,guard_file_action,function() return status end,command,color_name,print_view.started,confirm)
require('history')(T,S.file_preview_thumb,saved_files.preview)
local sidebar_pages={home=0,ifs=1,fans=2}
helix.ui.on('sidebar',function(target)
 if not home_enabled or pending_sidebar or resume_confirmation_open or requesting_resume then return end
 local page=sidebar_pages[target]
 local show=target=='more' and open_more or target=='files' and saved_files.browse
 if page==nil and not show then return end
 local function display()
  if not home_enabled then return end
  if page~=nil then set_page(page);render() else show() end
 end
 if not submenus.has_open() then return display() end
 local function arrive()
  if pending_sidebar~=arrive then return end
  if not home_enabled then pending_sidebar=nil;return end
  -- Put the Brasa Home in front before retiring the previous stack.
  open(function()
   if pending_sidebar~=arrive then return end
   submenus.dismiss(function()
    if pending_sidebar~=arrive then return end
    pending_sidebar=nil
    display()
   end)
  end)
 end
 pending_sidebar=arrive
 if surface then surface:close() else arrive() end
end)
helix.ui.on('job',function(origin)
 if resume_confirmation_open or requesting_resume then return end
 if interrupted_print() then confirm_resume();return end
 if not guard(false) then return end
 local p=status.print_stats or {}
 local refill=model.refill(status)
 if refill then helix.ui.toast(T(refill_guide(refill)),'warning');return end
 if p.state=='printing' then
  if print_view.can_pause() then command('PAUSE')
  else helix.ui.toast(T('print_pause_unavailable'),'info') end
 elseif p.state=='paused' then command('RESUME')
 elseif p.state=='complete' then
  if origin=='progress' then print_view.reprint(p.filename);return end
  local home=surface
  print_view.reprint(p.filename,function()
   return home_enabled and home and surface==home and home:is_open()
      and S.page:get()==0 and not submenus.has_open()
  end)
 elseif p.filename and p.filename~='' then saved_files.preview(p.filename) end
end)
helix.ui.on('cancel',function()
 local job,checkpoint=stoppable_job()
 if not job or cancelling_print then return end
 local file=job.filename
 confirm(T('cancel_title'),T('cancel_info'),{severity='warning',confirm_text=T('cancel_print'),cancel_text=T('keep_print'),on_confirm=function()
  if cancelling_print then return end
  cancelling_print=true
  render()
  if guard(false,checkpoint~=nil) then
   local current,current_checkpoint=stoppable_job()
   if current and current.filename==file and current_checkpoint==checkpoint then
    local result,err=helix.moonraker.call('printer.print.cancel')
    if not result then
     helix.ui.toast(T('cancel_failed',messages.describe(T,err)),'error')
    elseif current.state=='recovering' then
     helix.ui.toast(T('resume_cancelled'),'info')
     print_view.close_status()
    end
    refresh()
   end
  end
  cancelling_print=false
  render()
 end})
end)
for _,action in ipairs({'load','eject'}) do
 helix.ui.on(action,function()
  if not guard(true) then return end
  local slot=S.selected_slot:get()
  confirm(T(action..'_title',slot),T('movement_warning'),{confirm_text=T(action),on_confirm=function()
   if guard(true) then command((action=='load' and 'IFS_LOAD' or 'IFS_EJECT')..' SLOT='..slot..' HOME=1') end
  end})
 end)
end
local function write_material(slot,draft)
 local existing=material(slot)
 local changes={}
 if draft.type and draft.type~=existing.type then changes[#changes+1]='TYPE='..draft.type end
 if draft.color and draft.color~=(existing.color or ''):upper() then
  changes[#changes+1]='COLOR='..draft.color:sub(2)
 end
 if draft.temp~=nil and (draft.temp or nil)~=existing.temp then
  changes[#changes+1]='TEMP='..(draft.temp and tostring(draft.temp) or '""')
 end
 return #changes==0 or command('IFS_SET_MATERIAL SLOT='..slot..' '..table.concat(changes,' '))
end
local function save_pending_material(slot,pending)
 saving_material_slot=slot
 pending.waiting=false
 local saved=write_material(slot,pending.draft)
 saving_material_slot=nil
 if saved then
  pending_material[slot]=nil
  helix.ui.toast(T('ifs_edit_saved',slot),'success')
 end
end
local function flush_material()
 if saving_material_slot or not ready() or not can_save_material() then return end
 for slot,pending in pairs(pending_material) do
  if pending.waiting then
   local ok,_,recovery_fresh=refresh()
   if ok and recovery_fresh and ready() and can_save_material() and not saving_material_slot
      and pending==pending_material[slot] and pending.waiting then
    save_pending_material(slot,pending)
   end
   return
  end
 end
end
helix.ui.on('edit',function()
 if not guard_material_edit() then return end
 edit_slot=S.selected_slot:get()
 local m=material(edit_slot)
 local pending=pending_material[edit_slot]
 local draft=pending and pending.draft or {}
 local temp=draft.temp
 if temp==nil then temp=m.temp end
 m={type=draft.type or m.type,color=draft.color or m.color,temp=temp}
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
 edit_surface=localized_overlay('edit',{'color','edit_hint','handling_temp','material','save'},
  {title=T('edit_ifs'),slot=T('edit_slot',edit_slot),materials=table.concat(types,'\n'),
   temperatures=table.concat(temps,'\n'),on_close=function()edit_surface,edit_slot=nil,nil end})
end)
helix.ui.on('palette',function()
 local attrs={title=T('color'),current_color=T('current_color')}
 for _,color in ipairs(model.colors) do attrs[color[1]]=T(color[1]) end
 palette_surface=submenus.show('brasa__palette',attrs)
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
 local editor,slot=edit_surface,edit_slot
 if not editor or not slot then return end
 local editable,recovery_fresh=guard_material_edit()
 if not editable or editor~=edit_surface then return end
 if saving_material_slot==slot then helix.ui.toast(T('ifs_edit_saving',slot),'info');return end
 local typ=material_options[S.material_choice:get()+1];local color=color_options[S.color_choice:get()+1];local temperature=temp_options[S.temp_choice:get()+1]
 if not typ or not color or temperature==nil then helix.ui.toast(T('invalid_choice'),'warning');return end
 local existing=material(slot)
 local draft={}
 if typ~=existing.type then draft.type=typ end
 if '#'..color~=(existing.color or ''):upper() then draft.color='#'..color end
 if (temperature or nil)~=existing.temp then draft.temp=temperature end
 local pending=next(draft) and {draft=draft,waiting=true} or nil
 pending_material[slot]=pending
 editor:close()
 if not pending then return end
 if recovery_fresh and can_save_material() and not saving_material_slot then
  save_pending_material(slot,pending)
 else
  helix.ui.toast(T('ifs_edit_queued',slot),'info')
 end
end)
local function guard_manual_controls()
 if not guard(false,true) then return false end
 if manual_controls_allowed(status) then return true end
 helix.ui.toast(T('busy_warning'),'warning')
 return false
end
require('bed_soak')(T,ready,guard_manual_controls,command,S.setting_toggle)
helix.ui.on('temperature',function(arg)
 if arg~='nozzle' and arg~='bed' or not guard_manual_controls() then return end
 local heater=arg=='bed' and 'heater_bed' or 'extruder';local max=heater=='extruder' and 300 or 110
 helix.ui.edit_number({title=T(heater=='extruder' and 'nozzle_temp' or 'bed_temp'),value=(status[heater] or {}).target or 0,min=0,max=max,unit='°C',on_accept=function(n)
  if type(n)=='number' and n>=0 and n<=max and guard_manual_controls() then
   command('SET_HEATER_TEMPERATURE HEATER='..heater..' TARGET='..round(n))
  end
 end})
end)
-- Match the material targets already used for the AD5X calibration sample.
local heat_presets={
 {'PLA',220,60},{'PETG',240,70},{'TPU',230,50},{'ABS',250,90},{'ASA',250,90},
 {'SILK',230,60},{'PLA-CF',220,60},{'PETG-CF',250,70},
}
local heat_view
local function heat_view_open()return heat_view and heat_view:is_open() end
local function guard_preheat()
 if not guard_manual_controls() then return false end
 if type((status.extruder or {}).target)=='number' and type((status.heater_bed or {}).target)=='number' then return true end
 helix.ui.toast(T('unavailable',T('no_data')),'warning')
 return false
end
helix.ui.on('heat_and_light',function()
 if heat_view_open() then return end
 local options={}
 for i,preset in ipairs(heat_presets) do
  options[i]=('%s · %d / %d °C'):format(preset[1],preset[2],preset[3])
 end
 S.preference_choice:set(0)
 heat_view=localized_overlay('heat_and_light',{'chamber_light','no_data','preheat_title',
    'preheat_targets','preheat_start','preheat_stop','nozzle','bed'},
    {title=T('heat_and_light'),options=table.concat(options,'\n'),on_close=function()heat_view=nil end})
end)
helix.ui.on('chamber_light_toggle',function()
 if not heat_view_open() or S.chamber_light:get()<0 then return end
 local wanted=1-S.chamber_light:get()
 -- The switch already changed visually. Keep its subject in sync so a
 -- rejected request can restore the reading even when the LED never changed.
 S.chamber_light:set(wanted)
 if not guard_manual_controls() then S.chamber_light:set(chamber_light());return end
 local current=chamber_light()
 if current>=0 and current~=wanted then command('SET_LED LED=chamber_led WHITE='..wanted) end
end)
helix.ui.on('preheat_start',function()
 if not heat_view_open() or not guard_preheat() then return end
 local preset=heat_presets[S.preference_choice:get()+1]
 if not preset then return end
 local material_name,nozzle,bed=table.unpack(preset)
 confirm(T('preheat_start'),T('preheat_confirm',nozzle,bed,material_name),{
  confirm_text=T('preheat_start'),on_confirm=function()
   if heat_view_open() and guard_preheat() then
    command(('SET_HEATER_TEMPERATURE HEATER=heater_bed TARGET=%d\nSET_HEATER_TEMPERATURE HEATER=extruder TARGET=%d'):format(bed,nozzle))
   end
  end,
 })
end)
helix.ui.on('preheat_stop',function()
 if heat_view_open() and guard_preheat()
    and (status.extruder.target>0 or status.heater_bed.target>0) then command('TURN_OFF_HEATERS') end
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
 if snapshot then status={ad5x_resume=status.ad5x_resume} end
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
 status.brasa_extruding=track_extrusion(status,delta.motion_report~=nil)
 render()
end)
helix.printer.watch('connected',function()render();network_text()end)
helix.printer.watch('klippy_state',function()render()end)
helix.printer.watch('progress',function()render()end)
helix.timer.every(10000,network)
helix.timer.every(1000,refresh_recovery)
helix.timer.every(1500,refresh_print_detail)
helix.timer.every(1000,flush_material)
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
helix.timer.after(1,function()
 render();network_text();update_preferences()
end)
