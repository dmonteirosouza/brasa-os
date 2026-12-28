-- SPDX-License-Identifier: GPL-3.0-or-later
local messages=require('messages')
local submenus=require('submenus')
-- Brasa job lifecycle, completion and guarded live adjustments.
local model=require('model')

return function(T,guard,read_status,command,brasa_enabled,open_home,offer_resume,confirm,ready)
 local status_view,tune_view,report_view,report_file
 local reprint=require('reprint')(T,ready,guard,read_status,command,confirm)
 local after_status_close,after_report_close
 local report_raises_home
 local canvas=helix.canvas('print_tuning')
 local metrics=helix.canvas('print_metrics')
 local active_file,follow,z_base,last_draw,last_metrics
 local was_recovering,saw_layer=false,false
 local step=.01
 local changes=false
 local deltas={speed={[-10]=true,[-5]=true,[5]=true,[10]=true},
               flow={[-5]=true,[-1]=true,[1]=true,[5]=true},
               pa={[-5]=true,[-1]=true,[1]=true,[5]=true}}
 local steps={[5]=.005,[10]=.01,[25]=.025,[50]=.05}
 local function layer_active(s)
  local p,recovery=model.job(s)
  local ifs=s.ifs or {}
  return p.state=='printing' and model.layers_started(s,p,recovery) and not ifs.busy
      and (not ifs.operation or ifs.operation=='') and not (s.pause_resume or {}).is_paused
 end
 local function rounded(value)
  return math.floor(value+.5)
 end
 local function clamp(value,lower,upper)
  return math.max(lower,math.min(upper,value))
 end
 local function readouts(s)
  local moves=s.gcode_move or {}
  local motion=s.motion_report or {}
  local e=s.extruder or {}
  local origin=moves.homing_origin or {}
  return moves.speed_factor,moves.extrude_factor,e.pressure_advance,origin[3],
         motion.live_velocity,motion.live_extruder_velocity
 end
 local function rates(velocity,extrusion)
  return velocity and ('%d mm/s'):format(rounded(velocity)) or '',
         extrusion and ('%.1f mm³/s'):format(math.max(0,extrusion)*math.pi*(1.75/2)^2) or ''
 end
 local function draw_metrics()
  local s=read_status()
  local _,_,_,_,velocity,extrusion=readouts(s)
  local speed,flow=rates(velocity,extrusion)
  local text=(s.print_stats or {}).state=='printing' and
             (speed~='' and flow~='' and speed..' · '..flow or speed..flow) or ''
  if text~=last_metrics then
   last_metrics=text
   metrics:clear()
   metrics:text(0,0,text,{font='xs',color='text_muted'})
   metrics:commit()
  end
 end
 local function draw_tune(force)
  local s=read_status()
  local speed,flow,pa,z,velocity,extrusion=readouts(s)
  local ready=layer_active(s)
  local speed_text=speed and ('%d%%'):format(rounded(speed*100)) or '—'
  local flow_text=flow and ('%d%%'):format(rounded(flow*100)) or '—'
  local pa_text=pa and ('%.4f'):format(pa) or '—'
  local z_text=z and ('%+.3f mm'):format(z) or '—'
  local speed_live,flow_live=rates(velocity,extrusion)
  local step_text=T('tune_step',step)
  local note=T(ready and 'tune_saved_z' or 'tune_layer_only')
  local key=table.concat({speed_text,flow_text,pa_text,z_text,speed_live,flow_live,step_text,note},'/')
  if not force and key==last_draw then return end
  last_draw=key
  canvas:clear()
  canvas:text(16,40,speed_text,{font='heading'})
  canvas:text(211,48,speed_live,{font='small',color='text_muted'})
  canvas:text(360,40,flow_text,{font='heading'})
  canvas:text(535,48,flow_live,{font='small',color='text_muted'})
  canvas:text(16,184,pa_text,{font='heading'})
  canvas:text(360,184,z_text,{font='heading'})
  canvas:text(360,218,step_text,{font='xs',color='text_muted'})
  canvas:text(244,333,note,{font='small',color='text_muted'})
  canvas:commit()
 end
 local function adjust(arg)
  local name,raw=(arg or ''):match('^([a-z_]+):([%+%-]?%d+)$')
  local value=tonumber(raw)
  if name=='step' and steps[value] then step=steps[value];draw_tune(true);return end
  if changes or not guard(false) then return end
  local s=read_status()
  if not layer_active(s) then helix.ui.toast(T('tune_layer_only'),'info');return end
  local speed,flow,pa,z=readouts(s)
  local script
  if name=='reset' and value==1 then script='M220 S100\nM221 S100'
  elseif name=='z' and (value==1 or value==-1) and z then
   if not ((s.toolhead or {}).homed_axes or ''):find('z',1,true) then return end
   z_base=z_base or z
   local low,high=math.min(z_base-.1,z),math.max(z_base+.1,z)
   local delta=clamp(z+value*step,low,high)-z
   if math.abs(delta)<.0001 then helix.ui.toast(T('tune_z_limit'),'info');return end
   script=('SET_GCODE_OFFSET Z_ADJUST=%+.3f MOVE=1'):format(delta)
  elseif deltas[name] and deltas[name][value] then
   if name=='speed' and speed then script=('M220 S%d'):format(clamp(rounded(speed*100)+value,50,200))
   elseif name=='flow' and flow then script=('M221 S%d'):format(clamp(rounded(flow*100)+value,75,125))
   elseif name=='pa' and pa then script=('SET_PRESSURE_ADVANCE ADVANCE=%.4f'):format(clamp(pa+value/1000,0,2)) end
  end
  if not script then return end
  changes=true
  local ok,err=pcall(command,script)
  changes=false
  if not ok then helix.ui.toast(messages.describe(T,err),'error') end
 end
 local function close_report(reopen)
  if not report_view then return end
  after_report_close=reopen or after_report_close
  if report_view:is_open() then report_view:close() end
 end
 local home_pending,raise_after_close=false,false
 local function return_home(raise_home)
  if not open_home then return end
  raise_after_close=raise_after_close or raise_home==true
  if home_pending then return end
  home_pending=true
  helix.timer.after(150,function()
   local raise=raise_after_close
   home_pending=false
   raise_after_close=false
   if not status_view and not report_view then open_home(raise) end
  end)
 end
 local open_status,started
 local function report(raise_home)
  local p=model.job(read_status())
  if report_view then return end
  if p.state~='complete' or not p.filename or p.filename=='' then return end
  if tune_view then tune_view:close() end
  local result=helix.moonraker.call('server.files.metadata',{filename=p.filename})
  local meta=result and (result.result or result) or {}
  local language=helix.settings.get('language') or 'pt'
  local actual=tonumber(p.filament_used)
  local mass=actual and model.mass(meta,actual)
  local estimate=tonumber(meta.estimated_time)
  local name=p.filename:match('[^/]+$') or p.filename
  report_raises_home=raise_home==true
  report_file=p.filename
  report_view=submenus.show('brasa__print_report',{
   title=T('phase_complete'),filename=name,elapsed_label=T('report_elapsed'),
   elapsed=model.duration(p.total_duration or p.print_duration,T),
   estimate=estimate and estimate>0 and T('report_slicer_time',model.duration(estimate,T)) or '',
   layers_label=T('file_layers'),layers=tostring((p.info or {}).total_layer or meta.layer_count or '—'),
   material_label=T('report_material'),material=model.weight_text(mass,language),
   done=T('close'),status=T('report_status'),reprint=T('reprint'),on_close=function(reason)
    local reopen=after_report_close
    after_report_close=nil
    report_view=nil;report_file=nil;report_raises_home=nil
    if reason=='sidebar' then return end
    if reopen then reopen() else return_home(raise_home) end
   end,
  })
 end
 open_status=function(raise_home)
  if status_view then return end
  draw_metrics()
  local view
  view=submenus.show('brasa__progress',{
   title=T('preparation'),fan_title=T('print_part_fan'),
   current_layer=T('layer_view'),
   skip_piece=T('skip_piece'),
   tune=T('tune_title'),light=T('print_light'),
   cancel=T('stop_print_short'),on_close=function(reason)
    if status_view~=view then return end
    status_view=nil
    local reopen=after_status_close
    after_status_close=nil
    if reason=='sidebar' then return end
    if reopen then reopen() else return_home(raise_home) end
   end,
  })
  status_view=view
 end
 local function follow_status(file,replace)
  local previous_view=replace and status_view
  local function followed_job()
   local p=model.job(read_status())
   if brasa_enabled() and follow and active_file==file and p.filename==file
      and (p.state=='recovering' or p.state=='printing' or p.state=='paused')
      and not tune_view and not report_view then return p end
  end
  helix.timer.after(850,function()
   local p=followed_job()
   if not p then return end
   if replace then
    if not previous_view or status_view~=previous_view or not previous_view:is_open() then return end
    -- The host deduplicates overlays until their queued close finishes.
    -- Reopen from the close callback so the new view lands above native status.
    after_status_close=function()
     if followed_job() then open_status(true) end
    end
    previous_view:close()
   else
    open_status(p.state~='recovering')
   end
  end)
 end
 helix.ui.on('progress',function()
  if offer_resume and offer_resume() then return end
  if (read_status().print_stats or {}).state=='complete' then report() else open_status() end
 end)
 helix.ui.on('print_status',open_status)
 helix.ui.on('skip_piece',function()
  if not status_view or not status_view:is_open() or not guard(false) then return end
  if not model.can_skip_piece(read_status()) then return end
  if not helix.ui.brasa_skip_objects then
   helix.ui.toast(T('skip_piece_legacy'),'info')
  elseif not helix.ui.brasa_skip_objects() then
   helix.ui.toast(T('skip_piece_unavailable'),'info')
  end
 end)
 helix.ui.on('print_report',report)
 helix.ui.on('print_report_reprint',function()
  local view=report_view
  if not view then return end
  reprint.request(report_file,function()return report_view==view and view:is_open() end,function(file)
   started(file)
   if report_view==view then close_report(function()end) end
  end)
 end)
 helix.ui.on('print_report_status',function()
  local raise_home=report_raises_home
  close_report()
  if not status_view then open_status(raise_home) end
 end)
 helix.ui.on('print_report_close',function()
  close_report()
  if status_view then status_view:close() end
 end)
 helix.ui.on('tune',function()
  guard(false)
  draw_tune(true)
  tune_view=submenus.show('brasa__tuning',{
   title=T('tune_title'),speed=T('tune_speed'),flow=T('tune_flow'),pa=T('tune_pa'),
   z=T('tune_z'),reset=T('tune_reset'),on_close=function() tune_view=nil end,
  })
 end)
 helix.ui.on('tune_adjust',adjust)
 helix.ui.on('print_light',function()
  if not guard(false) then return end
  local color=((read_status()['led chamber_led'] or {}).color_data or {})[1]
  if color and color[4] then command('SET_LED LED=chamber_led WHITE='..(color[4]>0 and '0' or '1')) end
 end)
 local function update()
  reprint.observe()
  local s=read_status()
  local p,recovery=model.job(s)
  local warming=p.state=='recovering'
  local resumed=was_recovering and recovery and p.state=='printing' and p.filename==active_file
  local in_layer=p.state=='printing' and ((p.info or {}).current_layer or 0)>0
  was_recovering=warming
  local active=p.state=='printing' or p.state=='paused' or warming
  if active and p.filename and p.filename~='' and
     (p.filename~=active_file or recovery and not follow and brasa_enabled()) then
   active_file=p.filename
   z_base=nil
   saw_layer=in_layer
   if brasa_enabled() then
    follow=true
    follow_status(p.filename,status_view~=nil)
   end
  elseif follow and (resumed or in_layer and not saw_layer) then
   -- Native print navigation can land over Brasa when preparation ends.
   follow_status(p.filename,true)
  elseif not active and active_file and p.state then
   if follow and p.state=='complete' and active_file==p.filename then
    local file=p.filename
    helix.timer.after(500,function()
     local current=read_status().print_stats or {}
     if brasa_enabled() and current.filename==file and current.state=='complete' then report(true) end
    end)
   end
   active_file,follow,z_base=nil,false,nil
   saw_layer=false
  end
  if in_layer then saw_layer=true end
  if active and report_view and not after_report_close then
   close_report(function()
    if follow and active_file and brasa_enabled() then
     follow_status(active_file,status_view~=nil)
    else
     return_home()
    end
   end)
  end
  if tune_view then draw_tune(false) end
  if status_view then draw_metrics() end
 end
 started=function(file)
  follow=true
  helix.timer.after(850,function()
   local p=read_status().print_stats or {}
   if brasa_enabled() and p.filename==file and (p.state=='printing' or p.state=='paused') and not status_view then open_status(true) end
  end)
 end
 local function reprint_job(file,home_visible)
  if home_visible then return reprint.request(file,home_visible,started) end
  local view=status_view
  if view then reprint.request(file,function()return status_view==view and view:is_open()end,started) end
 end
 return {update=update,started=started,can_pause=function()return layer_active(read_status())end,
         reprint=reprint_job,
         close_status=function()if status_view then status_view:close() end end}
end
