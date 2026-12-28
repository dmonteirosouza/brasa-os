-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
local model=require('model')
local plan=require('calibration_plan')
local timeline=require('timeline')
local states={idle='cal_idle',running='cal_running',waiting_user='cal_waiting',
 done='cal_done',failed='cal_failed',aborted='cal_aborted',paused='cal_flow_pause',
 next='cal_flow_next',unconfirmed='cal_flow_unconfirmed',stopping='cal_stopping'}
local colors={done='success',running='secondary',waiting='warning',failed='danger',aborted='warning'}
local thermal_steps={selfcheck=true,pid=true,mesh=true,zoffset=true,soak=true}

return function(T,ready,guard,read_status,clear_to_work,activity,confirm,style,preference_choice)
 local menu,details,flow,observation,next_timer,accepted,repeat_pending
 local soak_target,soak_temperatures
 local menu_key,detail_key,timeline_key
 local menu_canvas=helix.canvas('calibration')
 local run_canvas=helix.canvas('cal_run')
 local draw_stages=timeline.renderer(helix.canvas('cal_timeline'),T)
 local label,tile,badge,button=style.label,style.tile,style.badge,style.button
 local update,advance

 local function setup_now()
  return read_status().ad5x_setup or {}
 end
 local function belongs(setup)
  return not flow or flow.started==setup.step_started and setup.step==plan.sequence[flow.index]
 end
 local function accept_key(setup)
  if setup.step~='zoffset' or not belongs(setup) then return nil end
  if plan.clear_bed_prompt(setup) then return tostring(setup.step_started)..':clear_bed' end
  if plan.review_sample(setup) then
   return tostring(setup.step_started)..':height'
  end
 end
 local function sample_number(setup)
  if observation and observation.step==setup.step and observation.start==setup.step_started then
   return observation.sample
  end
 end
 local function can_repeat(setup)
  local sample=sample_number(setup)
  return plan.review_sample(setup) and sample and sample<plan.sample_limit
 end
 local function percentage(setup)
  return math.min(100,math.max(0,math.floor((tonumber(setup.progress) or 0)*100+.5)))
 end
 local function fit(canvas,x,y,value,width,font,color)
  label(canvas,x,y,model.title_lines(value,width,1,font),font,color)
 end
 local function available(require_heaters_off)
  if not menu or activity.busy or not guard(false) then return false end
  local status=read_status()
  if not status.ad5x_setup or not clear_to_work(status) then
   helix.ui.toast(T('motion_busy'),'warning')
   return false
  end
  if require_heaters_off and ((status.extruder or {}).target~=0 or (status.heater_bed or {}).target~=0) then
   helix.ui.toast(T('system_busy'),'warning')
   return false
  end
  return true
 end
 local function rpc(params)
  activity.busy=true
  local response=helix.moonraker.call('printer.ad5x_setup.control',params)
  activity.busy=false
  if not response then helix.ui.toast(T('cal_request_failed'),'warning') end
  return response
 end
 local function stop_automatic()
  if next_timer then next_timer:cancel();next_timer=nil end
  if flow then
   flow.auto=false
   if flow.state=='next' then flow.state='paused' end
  end
 end
 local function open_details()
  if details then return end
  detail_key=nil
  timeline_key=nil
  details=submenus.show('brasa__cal_run',{title=T('cal_timeline'),on_close=function()
   details=nil
   stop_automatic()
  end})
 end
 local function can_stop_setup(setup)
  if not plan.active(setup) then return false end
  if setup.step~='soak' then return true end
  return #(setup.soak_temperatures or {})>0 and setup.action~='saving' and setup.action~='stopping'
 end
 local function start_member()
  flow.state,flow.before,flow.started='running',setup_now().step_started,nil
  update()
  local ok=rpc({step=plan.sequence[flow.index],action='start'})
  if not ok then flow.state='unconfirmed';flow.auto=false end
 end

 advance=function()
  if not flow or (flow.state~='next' and flow.state~='paused') or not details then return end
  local run=flow
  local safe=available()
  if flow~=run then return end
  local last=setup_now()
  if not details or not safe or last.step~=plan.sequence[run.index] or last.state~='done'
     or last.step_started~=run.started then
   run.state,run.auto='paused',false
  else
   run.index,run.auto=run.index+1,true
   start_member()
  end
  update()
 end
 local function track(setup)
  if not flow or activity.busy then return end
  if not ready() then stop_automatic();return end
  if flow.state=='stopping' then
   if not plan.active(setup) then flow.state='aborted' end
   return
  end
  if flow.state~='running' and flow.state~='unconfirmed' then return end
  local stamp=tonumber(setup.step_started)
  if setup.step~=plan.sequence[flow.index] or not stamp or stamp<=0 or stamp==flow.before then
   if flow.started then flow.state,flow.auto='aborted',false end
   return
  end
  if flow.started and flow.started~=stamp then
   flow.state,flow.auto='aborted',false
   return
  end
  flow.started=stamp
  if plan.active(setup) then
   flow.state='running'
  elseif setup.state=='failed' or setup.state=='aborted' then
   flow.state,flow.auto=setup.state,false
  elseif setup.state=='done' then
   flow.completed=flow.index
   flow.state=flow.index==#plan.sequence and 'done' or flow.auto and details and 'next' or 'paused'
   if flow.state=='next' and not next_timer then
    next_timer=helix.timer.after(250,function()
     next_timer=nil
     if flow and flow.state=='next' then advance() end
    end)
   end
  end
 end

 local function caption(state)
  return T(not ready() and 'motion_offline' or states[state] or 'cal_unavailable')
 end
 local function draw_menu(setup)
  if not menu then return end
  local state=flow and flow.state or setup.state
  local has_step=flow or plan.names[setup.step]
  local enabled=not activity.busy and clear_to_work(read_status()) and state~='next' and state~='paused'
  local key=table.concat({tostring(state),setup.step or '',tostring(enabled),tostring(setup.pending_save),
                          tostring(ready()),T('cal_full')},'|')
  if key==menu_key then return end
  menu_key=key
  local c=menu_canvas
  c:clear()
  tile(c,0,0,676,80,enabled)
  badge(c,14,18,44,44,'secondary')
  label(c,72,13,T('cal_full'),'heading',enabled and 'text' or 'text_muted')
  label(c,73,49,T('cal_full_detail'),'small','text_muted')
  for i,kind in ipairs({'mesh','pid','shaper','zoffset'}) do
   local x=(i-1)%2*344
   local y=i<=2 and 93 or 166
   tile(c,x,y,332,62)
   badge(c,x+12,y+13,36,36,'secondary')
   label(c,x+61,y+8,T(plan.names[kind]),'body',enabled and 'text' or 'text_muted')
   label(c,x+61,y+35,T(plan.names[kind]..'_detail'),'xs','text_muted')
  end
  tile(c,0,242,676,68)
  label(c,17,253,has_step and T(flow and 'cal_full' or plan.names[setup.step]) or T('cal_printer'),'body')
  label(c,17,280,caption(state),'small',colors[state] or 'text_muted')
  label(c,643-helix.ui.text_width(T('cal_view_steps'),'small'),265,T('cal_view_steps'),'small',
        has_step and 'secondary' or 'text_muted')
  button(c,0,323,235,46,T('cal_selfcheck'),false,enabled,22)
  if setup.pending_save and enabled then
   button(c,441,323,235,46,T('cal_save'),true,true)
  end
  c:commit()
 end

 local function detail_text(setup,shown)
  if not ready() then return '' end
  if flow and (flow.state=='paused' or flow.state=='next') then
   return T('cal_next_named',T(plan.names[plan.sequence[flow.index+1]]))
  end
  if flow and flow.state=='unconfirmed' then return T('cal_request_failed') end
  if setup.state=='failed' then return (setup.message or ''):gsub('[%c]',' ') end
  if setup.state=='aborted' then return T('cal_aborted') end
  if setup.step=='soak' and setup.action=='stopping' then return T('cal_stopping') end
  if plan.sample_on_bed(setup) then
   return T((sample_number(setup) or 0)>1 and 'cal_remove_samples' or 'cal_remove_sample')
  end
  if repeat_pending and plan.review_sample(setup) then return T('cal_reprint_pending') end
  local height=tonumber(setup.zoffset)
  if height and (plan.review_sample(setup) or setup.step=='zoffset' and setup.action=='printing_patch') then
   local value=model.decimal(height,3,T('decimal_separator'))
   local sample=sample_number(setup)
   if plan.review_sample(setup) then
    if not sample then return T('cal_sample_unknown',value) end
    if sample>=plan.sample_limit then return T('cal_sample_limit',value) end
   end
   if sample then
    return T(plan.review_sample(setup) and 'cal_review_sample' or 'cal_printing_sample',sample,value)
   end
  end
  if setup.state=='done' then
   return T(setup.step=='finish' and 'cal_applied' or setup.pending_save and 'cal_results_ready' or 'cal_done')
  end
  local phase=observation and observation.current and (plan.stages[shown] or {})[observation.current]
  return phase and T('cal_phase_'..phase[1]) or T('cal_starting')
 end
 local function temperature_label(title,heater)
  local current=ready() and type(heater)=='table' and tonumber(heater.temperature)
  local target=ready() and type(heater)=='table' and tonumber(heater.target)
  if not current then return T('cal_temperature_unavailable',T(title)),false end
  local separator=T('decimal_separator')
  local reading=model.decimal(current,1,separator)
  if target and target>0 then
   return T('cal_temperature_target',T(title),reading,model.decimal(target,0,separator)),true
  end
  return T('cal_temperature',T(title),reading),false
 end
 local function draw_details(setup)
  if not details then return end
  local state=flow and flow.state or setup.state
  local shown=flow and plan.sequence[flow.index] or setup.step
  local matching=shown==setup.step and belongs(setup)
  local current=matching and setup or {step=shown}
  local observed=matching and observation or nil
  if flow and (flow.state=='next' or flow.state=='paused') then
   shown=plan.sequence[flow.index+1]
   current,observed={step=shown},nil
  end
  local steps=plan.timeline(current,observed)
  local pct=matching and percentage(setup) or 0
  local prefix=flow and (flow.index-1) or 0
  if flow then
   local fraction=flow.state=='next' or flow.state=='paused'
   pct=math.floor((prefix+(fraction and 1 or (shown==setup.step and pct/100 or 0)))*100/#plan.sequence+.5)
  end
  local status_state=state
  if plan.active(current) and (state=='running' or state=='waiting_user') then
   status_state=current.action=='printing_patch' and 'running'
     or current.step=='soak' and current.action=='stopping' and 'stopping' or current.state
  end
  local run_caption=caption(status_state)
  local subtitle=detail_text(current,shown)
  if shown=='soak' and type(current.action_arg)=='number' and current.action_arg>=60
      and (plan.active(current) or current.state=='done') then
   subtitle=('%d °C · %s'):format(current.action_arg,subtitle)
  end
  local confirmation_key=accept_key(current)
  local reviewing=plan.review_sample(current)
  local confirming=confirmation_key and accepted==confirmation_key
  local can_adjust=ready() and not activity.busy and not confirming and not repeat_pending
  local show_temperatures=flow~=nil or thermal_steps[shown]
  local nozzle,bed,nozzle_active,bed_active
  if show_temperatures then
   local readings=read_status()
   nozzle,nozzle_active=temperature_label('nozzle',readings.extruder)
   bed,bed_active=temperature_label('bed',readings.heater_bed)
  end
  local key={shown or '',run_caption,subtitle,pct,tostring(setup.prompt),tostring(setup.pending_save),
             tostring(activity.busy),tostring(setup.zoffset),flow and flow.state or '',flow and flow.completed or 0,
             nozzle or '',bed or '',accepted or '',tostring(reviewing),tostring(repeat_pending~=nil)}
  for _,phase in ipairs(steps) do key[#key+1]=phase.state end
  key=table.concat(key,'|')
  if detail_key==key then return end
  detail_key=key
  local c=run_canvas
  local accent=colors[state] or 'secondary'
  local header_height=show_temperatures and 117 or 100
  local list_y=header_height+10
  c:clear()
  tile(c,0,0,676,header_height,plan.active(current))
  badge(c,14,12,38,38,accent)
  label(c,65,11,T(flow and 'cal_full' or plan.names[shown] or 'cal_printer'),'body')
  local status_text=run_caption..((plan.active(current) or state=='done' or flow) and (' · %d%%'):format(pct) or '')
  label(c,659-helix.ui.text_width(status_text,'small'),15,status_text,'small',accent)
  fit(c,65,39,subtitle,590,'small','text_muted')
  if show_temperatures then
   for i,reading in ipairs({{nozzle,nozzle_active},{bed,bed_active}}) do
    local left=14+(i-1)*328
    badge(c,left,64,320,32,reading[2] and 'secondary' or 'border')
    fit(c,left+12,70,reading[1],296,'small',reading[2] and 'text' or 'text_muted')
   end
  end
  local bar_y=show_temperatures and 105 or 79
  c:rect(14,bar_y,648,6,{fill='border',radius=3})
  if pct>0 then c:rect(14,bar_y,648*pct/100,6,{fill=accent,radius=3}) end

  local x=0
  local rows={}
  if flow then
   x=262
   tile(c,0,list_y,250,310-list_y)
   label(c,15,list_y+10,T('cal_run_sequence'),'body')
   for i,kind in ipairs(plan.sequence) do
    local y=list_y+42+(i-1)*32
    local phase=i<=flow.completed and 'done' or i==flow.index and (colors[state] and state or 'todo') or 'todo'
    rows[#rows+1]={label=kind=='shaper' and 'stage_vibration' or plan.names[kind],
                   state=phase,x=8,y=y-2,width=234,compact=true}
   end
  end
  tile(c,x,list_y,676-x,310-list_y)
  label(c,x+16,list_y+10,T(flow and plan.names[shown] or 'cal_run_sequence'),'body')
  for i,phase in ipairs(steps) do
   local y=list_y+37+(i-1)*23
   local phase_key=phase.key=='cal_phase_remove_patch' and (sample_number(current) or 0)>1
                   and 'cal_phase_remove_patches' or phase.key
   rows[#rows+1]={label=phase_key,state=phase.state,x=x+11,y=y-2,width=654-x}
  end
  local stage_key={x,list_y,T('cal_todo')}
  for _,r in ipairs(rows) do stage_key[#stage_key+1]=T(r.label)..'|'..r.state end
  stage_key=table.concat(stage_key,'|')
  if stage_key~=timeline_key then
   timeline_key=stage_key
   draw_stages(rows)
  end

  if current.step=='zoffset' and (current.state=='waiting_user' or plan.clear_bed_prompt(current)) then
   if setup.state=='waiting_user' and not setup.prompt then
    local increment=model.decimal(.01,2,T('decimal_separator'))
    button(c,0,323,96,46,T('motion_position','- '..increment),false,can_adjust)
    button(c,105,323,96,46,T('motion_position','+ '..increment),false,can_adjust)
   end
   if reviewing then
    local reprint_enabled=can_adjust and can_repeat(current)
    local color=reprint_enabled and 'secondary' or 'text_muted'
    button(c,212,323,150,46,T('cal_another_sample'),false,reprint_enabled,22)
    c:arc(230,346,7,45,320,{color=color,width=2})
    c:line(235,342,235,336,{color=color,width=2})
    c:line(235,342,229,342,{color=color,width=2})
    button(c,372,323,126,46,T(confirming and 'cal_confirming' or 'cal_accept_z'),can_adjust,can_adjust)
   elseif confirmation_key then
    button(c,212,323,150,46,T(confirming and 'cal_confirming' or 'cal_bed_cleared'),can_adjust,can_adjust)
   end
  elseif flow and flow.state=='paused' then
   button(c,0,323,207,46,T('cal_resume'),true,ready())
  elseif setup.pending_save and clear_to_work(read_status()) and state~='next' and state~='running' and state~='unconfirmed' then
   button(c,212,323,286,46,T('cal_save'),true,true)
  end
  if can_stop_setup(current) or flow and (flow.state=='next' or flow.state=='paused') then
   local stop=T(current.step=='soak' and 'bed_soak_stop' or 'cal_abort')
   local font=helix.ui.text_width(stop,'small')<=130 and 'small' or 'xs'
   local icon_x=508+(168-18-helix.ui.text_width(stop,font))/2
   tile(c,508,323,168,46)
   c:rect(icon_x,341,10,10,{fill='danger',radius=2})
   label(c,icon_x+18,font=='xs' and 338 or 336,stop,font,ready() and 'text' or 'text_muted')
  end
  c:commit()
 end

 update=function()
  local setup=setup_now()
  if ready() then
   local key=accept_key(setup)
   if repeat_pending~=key then repeat_pending=nil end
   if accepted~=key then accepted=nil end
   observation=plan.observe(observation,setup)
  elseif observation then
   -- A print may have finished while the panel could not see its position.
   observation.sample=nil
   repeat_pending=nil
  end
  track(setup)
  draw_menu(setup)
  draw_details(setup)
 end
 local function open_menu(on_close)
  if menu or activity.busy then return false end
  menu_key=nil
  menu=submenus.show('brasa__calibration',{title=T('cal_title'),on_close=function(reason)
   menu=nil
   stop_automatic()
   if on_close then on_close(reason) end
  end})
  update()
  return menu~=nil
 end
 helix.ui.on('calibration',function()open_menu()end)
 helix.ui.on('cal_review',function()
  if not menu or not (flow or plan.names[setup_now().step]) then return end
  open_details()
  update()
 end)
 local function request_start(kind)
  local selfcheck=kind=='selfcheck'
  if kind=='soak' or (kind~='full' and not plan.names[kind]) or not available(selfcheck) then return end
  if flow and (flow.state=='paused' or flow.state=='next') then return end
  if kind=='finish' and not setup_now().pending_save then return end
  local title=kind=='full' and 'cal_full' or plan.names[kind]
  local message=kind=='full' and 'cal_full_confirm' or kind=='finish' and 'cal_save_confirm'
                or kind=='zoffset' and 'cal_z_confirm' or 'cal_run_confirm'
  confirm(T(title),T(message),{confirm_text=T('confirm'),on_confirm=function()
   if not available(selfcheck) or kind=='finish' and not setup_now().pending_save then return end
   stop_automatic()
   if kind=='full' then
    flow={state='running',index=1,completed=0,auto=true}
    open_details()
    if details then start_member() else flow=nil end
   elseif kind=='finish' then
    flow=nil
    rpc({step='finish',action='start'})
   else
    flow=nil
    open_details()
    if details then rpc({step=kind,action='start'}) end
   end
   update()
  end})
 end
 helix.ui.on('cal_start',request_start)
 local function soak_allowed(temperature)
  if not guard(false,true) then return false end
  local live=read_status()
  if not clear_to_work(live) then helix.ui.toast(T('motion_busy'),'warning');return false end
  local supported=false
  for _,value in ipairs(setup_now().soak_temperatures or {}) do
   if value==temperature then supported=true;break end
  end
  if not supported then helix.ui.toast(T('bed_soak_measure_unavailable'),'warning');return false end
  local bed,nozzle=live.heater_bed or {},live.extruder or {}
  if bed.target~=0 or nozzle.target~=0 then
   helix.ui.toast(T('bed_soak_cold_targets'),'warning');return false
  end
  if not (type(bed.temperature)=='number' and bed.temperature<40) then
   helix.ui.toast(T('bed_soak_cold_bed'),'warning');return false
  end
  return true
 end
 helix.ui.on('bed_soak_measure',function()
  if not preference_choice or soak_target or activity.busy or not guard(false) then return end
  local setup=setup_now()
  if setup.step=='soak' and plan.active(setup) then
   open_details();update();return
  end
  if flow and (flow.state=='paused' or flow.state=='next') then
   helix.ui.toast(T('motion_busy'),'warning');return
  end
  soak_temperatures={}
  local options={}
  for _,value in ipairs(setup.soak_temperatures or {}) do
   if type(value)=='number' and value%1==0 and value>=60 and value<=110 then
    soak_temperatures[#soak_temperatures+1]=value
    options[#options+1]=('%d °C'):format(value)
   end
  end
  if #options==0 then helix.ui.toast(T('bed_soak_measure_unavailable'),'warning');return end
  preference_choice:set(0)
  soak_target=submenus.show('brasa__bed_soak_target',{
   title=T('bed_soak_measure'),temperature=T('bed_temp'),options=table.concat(options,'\n'),
   start=T('bed_soak_measure_start'),hint=T('bed_soak_measure_hint'),
   on_close=function()soak_target=nil end,
  })
 end)
 helix.ui.on('bed_soak_start',function()
  if not soak_target or activity.busy then return end
  local owner=soak_target
  local temperature=soak_temperatures[preference_choice:get()+1]
  if not temperature or not soak_allowed(temperature) or soak_target~=owner then return end
  confirm(T('bed_soak_measure'),T('bed_soak_measure_confirm',temperature),{
   confirm_text=T('bed_soak_measure_start'),on_confirm=function()
    if soak_target~=owner or activity.busy or not soak_allowed(temperature) or soak_target~=owner then return end
    owner:close()
    flow=nil
    open_details()
    if details and rpc({step='soak',action='start',bed=temperature}) then guard(false) end
    update()
   end,
  })
 end)
 helix.ui.on('cal_abort',function()
  if not details or activity.busy or not ready() or not guard(false) then return end
  stop_automatic()
  local setup=setup_now()
  local active=belongs(setup) and can_stop_setup(setup)
  if flow then flow.state=active and 'stopping' or 'aborted' end
  if active then
   local params={action='abort'}
   if setup.step=='soak' then
    params.step,params.expected_start='soak',setup.step_started
   end
   if rpc(params) and setup.step=='soak' then guard(false) end
  end
  update()
 end)
 helix.ui.on('cal_left',function(arg)
  if not details or activity.busy then return end
  if flow and flow.state=='paused' then advance();return end
  if repeat_pending or not guard(false) then return end
  local setup=setup_now()
  if not belongs(setup) or setup.step~='zoffset' or setup.state~='waiting_user' or setup.prompt then return end
  if not details or activity.busy or accepted or repeat_pending then return end
  local delta=arg=='down' and -.01 or arg=='up' and .01
  if delta then rpc({action='adjust',delta=delta});update() end
 end)
 helix.ui.on('cal_primary',function(side)
  if not details or activity.busy or repeat_pending then return end
  local setup=setup_now()
  local key=accept_key(setup)
  if side=='right' and plan.clear_bed_prompt(setup) then return end
  if key and accepted~=key then
   if guard(false) and details and not activity.busy and not repeat_pending then
    local current=setup_now()
    if accept_key(current)==key and accepted~=key then
     if plan.review_sample(setup) and side=='left' then
      if not can_repeat(current) then return end
      repeat_pending=key
      update()
      if not rpc({step='zoffset',action='start'}) then repeat_pending=nil end
     else
      accepted=key
      update()
      if not rpc({action='accept'}) then accepted=nil end
     end
     update()
    end
   end
  elseif not key and not plan.active(setup) and setup.pending_save
      and (not flow or flow.state=='done' or flow.state=='aborted' or flow.state=='failed') then
   request_start('finish')
  end
 end)
 return update,function(on_close,start)
  if not open_menu(on_close) then return false end
  local owner=menu
  if start=='selfcheck' then
   helix.timer.after(150,function()if menu==owner then request_start(start) end end)
  end
  return true
 end
end
