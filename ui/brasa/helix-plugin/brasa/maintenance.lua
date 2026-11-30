-- SPDX-License-Identifier: GPL-3.0-or-later
-- Manual movement and the AD5X's existing calibration state machine.
local model=require('model')

return function(T,ready,guard,read_status,command)
 local motion_view,cal_view
 local motion=helix.canvas('motion')
 local calibration=helix.canvas('calibration')
 local setup_names={mesh='cal_mesh',pid='cal_pid',shaper='cal_shaper',zoffset='cal_zoffset',finish='cal_save'}
 local mesh_phases={heating='cal_mesh_heating',cleaning='cal_mesh_cleaning',homing='cal_mesh_homing',probing='cal_mesh_probing'}
 local setup_states={idle='cal_idle',running='cal_running',waiting_user='cal_waiting',done='cal_done',failed='cal_failed',aborted='cal_aborted'}
 local steps={0.1,1,10}
 local axis_indices={X=1,Y=2,Z=3}
 local step,working,unlocked=1,false,false
 local motion_key,cal_key

 local function setup_active(s)
  return s.state=='running' or s.state=='waiting_user'
 end
 local function homed_all(s)
  local axes=(s.toolhead or {}).homed_axes or ''
  return axes:find('x',1,true) and axes:find('y',1,true) and axes:find('z',1,true)
 end

 local function clear_to_work(s)
  local p,i=s.print_stats or {},s.ifs or {}
  return ready() and p.state and p.state~='printing' and p.state~='paused' and p.state~='error'
      and not (s.virtual_sdcard or {}).is_active and not (s.pause_resume or {}).is_paused
      and not i.busy and (not i.operation or i.operation=='')
      and not setup_active(s.ad5x_setup or {})
 end

 local function label(canvas,x,y,value,font,color)
  canvas:text(x,y,value,{font=font or 'small',color=color or 'text'})
 end
 local function tile(canvas,x,y,w,h,primary)
  canvas:rect(x,y,w,h,{fill=primary and 'elevated_bg' or 'card_bg',
                       border=primary and 'secondary' or 'border',border_width=1,radius=11})
 end
 local function badge(canvas,x,y,w,h,color)
  canvas:rect(x,y,w,h,{fill=color,opa=44,radius=9})
 end
 local function button(canvas,x,y,w,h,name,selected,enabled,inset)
  tile(canvas,x,y,w,h,selected)
  label(canvas,x+(w+(inset or 0)-helix.ui.text_width(name,'small'))/2,y+(h-20)/2,name,'small',
        enabled and 'text' or 'text_muted')
 end

 local function draw_motion()
  if not motion_view then return end
  local s=read_status()
  local axes=(s.toolhead or {}).homed_axes or ''
  local pos=(s.gcode_move or {}).gcode_position or {}
  local allowed=clear_to_work(s) and not working
  local has_home=homed_all(s)
  local hint=not ready() and 'motion_offline' or working and 'motion_running' or not allowed and 'motion_busy'
              or not has_home and 'motion_home_first' or not unlocked and 'motion_clear_first' or 'motion_ready'
  local values={}
  for n,axis in ipairs({'x','y','z'}) do
   values[n]=ready() and axes:find(axis,1,true) and type(pos[n])=='number' and ('%.2f mm'):format(pos[n]) or '—'
  end
  local key=table.concat(values,'|')..'|'..hint..'|'..step
  if key==motion_key then return end
  motion_key=key
  motion:clear()
  tile(motion,0,0,676,42)
  local status_color=hint=='motion_ready' and 'success' or 'secondary'
  badge(motion,10,6,30,30,status_color)
  label(motion,51,10,T(hint),'small',hint=='motion_ready' and 'success' or 'text')
  for n,axis in ipairs({'X','Y','Z'}) do
   local x=(n-1)*229
   local accent=({'info','secondary','warning'})[n]
   tile(motion,x,55,218,162)
   badge(motion,x+15,67,32,32,accent)
   label(motion,x+31-helix.ui.text_width(axis,'body')/2,71,axis,'body',accent)
   label(motion,x+57,72,T('motion_axis_'..axis:lower()),'small','text_muted')
   label(motion,x+15,109,values[n],'heading')
   local jog_color=allowed and has_home and 'text' or 'text_muted'
   for j=1,2 do
    local left=x+15+(j-1)*98
    tile(motion,left,156,90,47)
    local center=left+45
    motion:rect(center-7,178,14,2,{fill=jog_color,radius=1})
    if j==2 then motion:rect(center-1,172,2,14,{fill=jog_color,radius=1}) end
   end
  end
  tile(motion,0,229,676,43)
  label(motion,42,240,T('motion_step'),'small')
  for n,caption in ipairs({T('motion_tenth'),'1 mm','10 mm'}) do
   button(motion,177+(n-1)*105,229,96,43,caption,n==step,true)
  end
  button(motion,0,285,220,52,T('motion_home_all'),true,allowed,20)
  button(motion,456,285,220,52,T('motion_disable'),false,allowed,20)
  motion:commit()
 end

 local function draw_calibration()
  if not cal_view then return end
  local s=read_status()
  local setup=s.ad5x_setup or {}
  local current=setup.step or ''
  local state=setup.state or 'idle'
  local active=setup_active(setup)
  local can_start=clear_to_work(s) and s.ad5x_setup and not working
  local percent=math.max(0,math.min(100,math.floor((tonumber(setup.progress) or 0)*100+.5)))
  local caption=not ready() and T('motion_offline') or not s.ad5x_setup and T('cal_unavailable')
      or T(setup_states[state] or 'cal_idle')
  local detail=not ready() and '' or setup.message or ''
  if current=='mesh' and ready() then
   if state=='done' then
    detail=T('cal_mesh_saved_next')
   elseif active and mesh_phases[setup.action] then
    local bed,bed_target,nozzle,nozzle_target=detail:match('^Heating: bed (%d+)/(%d+) C, nozzle (%d+)/(%d+) C$')
    detail=bed and T('cal_mesh_heat_targets',bed,bed_target,nozzle,nozzle_target) or T(mesh_phases[setup.action])
   end
  end
  local prompt=setup.prompt
  local key=table.concat({caption,detail,current,percent,tostring(setup.pending_save),tostring(can_start),tostring(prompt)},'|')
  if key==cal_key then return end
  cal_key=key
  calibration:clear()
  tile(calibration,0,0,676,116,active)
  local accent=state=='failed' and 'danger' or state=='done' and 'success' or 'secondary'
  badge(calibration,14,14,40,40,accent)
  local name=setup_names[current] and T(setup_names[current]) or T('cal_printer')
  label(calibration,67,12,name,'body')
  local status_text=caption..(active and (' · %d%%'):format(percent) or '')
  label(calibration,659-helix.ui.text_width(status_text,'small'),17,status_text,'small',accent)
  local lines=model.title_lines(detail:gsub('[%c]',' '),592,2,'small')
  for n,line in ipairs({lines:match('([^\n]*)\n?(.*)')}) do
   label(calibration,67,43+(n-1)*21,line,'small','text_muted')
  end
  if active or state=='done' then
   calibration:rect(14,94,648,7,{fill='border',radius=3})
   if percent>0 then calibration:rect(14,94,648*percent/100,7,{fill=accent,radius=3}) end
  end
  for n,kind in ipairs({'mesh','pid','shaper','zoffset'}) do
   local x=(n-1)%2*344
   local y=n<=2 and 128 or 201
   tile(calibration,x,y,332,62,active and current==kind)
   badge(calibration,x+12,y+13,36,36,current==kind and accent or 'secondary')
   label(calibration,x+61,y+8,T(setup_names[kind]),'body',can_start and 'text' or 'text_muted')
   label(calibration,x+61,y+35,T(setup_names[kind]..'_detail'),'xs','text_muted')
  end
  if current=='zoffset' and (state=='waiting_user' or prompt=='clear_bed') then
   if state=='waiting_user' and not prompt then
    button(calibration,0,281,101,51,'-0.01 mm',false,true)
    button(calibration,111,281,101,51,'+0.01 mm',false,true)
   end
   button(calibration,223,281,221,51,T(prompt=='clear_bed' and 'cal_bed_cleared' or 'cal_accept_z'),true,true)
  elseif setup.pending_save then
   button(calibration,223,281,221,51,T('cal_save'),true,not not can_start)
  else
   label(calibration,0,294,T('cal_tip'),'small','text_muted')
  end
  if active then
   button(calibration,477,281,199,51,T('cal_abort'),false,ready(),16)
   calibration:rect(495,301,10,10,{fill='danger',radius=2})
  end
  calibration:commit()
 end

 local function finish_work()
  working=false
  draw_motion()
  draw_calibration()
 end
 local function move_command(script)
  working=true
  draw_motion()
  local ok=command(script)
  finish_work()
  return ok
 end

 local function permitted(view)
  if not view or working or not guard(false) then return false end
  if not clear_to_work(read_status()) then
   helix.ui.toast(T('motion_busy'),'warning')
   return false
  end
  return true
 end

 helix.ui.on('motion',function()
  if motion_view or working then return end
  motion_key,unlocked,step=nil,false,1
  motion_view=helix.ui.overlay('brasa__motion',{title=T('motion_title'),on_close=function() motion_view=nil end})
  draw_motion()
 end)
 helix.ui.on('motion_step',function(arg)
  local n=tonumber(arg)
  if motion_view and steps[n] then step=n;draw_motion() end
 end)
 helix.ui.on('motion_home',function()
  if not permitted(motion_view) then return end
  helix.ui.confirm(T('motion_home_all'),T('motion_confirm_bed'),{
   confirm_text=T('confirm'),on_confirm=function()
    if permitted(motion_view) then
     unlocked=move_command('G28\nM400')==true
     draw_motion()
    end
   end,
  })
 end)
 helix.ui.on('motion_disable',function()
  if not permitted(motion_view) then return end
  helix.ui.confirm(T('motion_disable'),T('motion_motor_hint'),{
   confirm_text=T('confirm'),on_confirm=function()
    if permitted(motion_view) then unlocked=false;move_command('M84') end
   end,
  })
 end)
 helix.ui.on('motion_jog',function(arg)
  local axis,sign=(arg or ''):match('^([XYZ])([+-])$')
  if not axis or not permitted(motion_view) then return end
  if not homed_all(read_status()) then
   helix.ui.toast(T('motion_home_first'),'warning')
   return
  end
  local function jog()
   local s=read_status()
   local toolhead=s.toolhead or {}
   if not homed_all(s) then
    helix.ui.toast(T('motion_home_first'),'warning')
    return
   end
   local index=axis_indices[axis]
   local target=(sign=='+' and 1 or -1)*steps[step]
   local start=(toolhead.position or {})[index]
   local lower,upper=(toolhead.axis_minimum or {})[index],(toolhead.axis_maximum or {})[index]
   local moves=s.gcode_move or {}
   local gcode=(moves.gcode_position or {})[index]
   if type(lower)~='number' or type(upper)~='number' or type(start)~='number'
     or type(gcode)~='number' or type(moves.absolute_coordinates)~='boolean' or start+target<lower or start+target>upper
     or (axis=='Z' and gcode+target<0) then
    helix.ui.toast(T('motion_limit'),'warning')
    return
   end
   local position=moves.absolute_coordinates and gcode+target or target
   working=true
   draw_motion()
   local script=('SAVE_GCODE_STATE NAME=BRASA_JOG\nG1 %s%.3f F%d\nRESTORE_GCODE_STATE NAME=BRASA_JOG\nM400')
       :format(axis,position,axis=='Z' and 300 or 1800)
   if not command(script) and ready() then command('RESTORE_GCODE_STATE NAME=BRASA_JOG') end
   finish_work()
  end
  if unlocked then jog();return end
  helix.ui.confirm(T('motion_title'),T('motion_confirm_bed'),{
   confirm_text=T('confirm'),on_confirm=function()
    if permitted(motion_view) then unlocked=true;jog() end
   end,
  })
 end)

 local function run_calibration(params)
  working=true
  draw_calibration()
  local response=helix.moonraker.call('printer.ad5x_setup.control',params)
  finish_work()
  if not response then helix.ui.toast(T('cal_request_failed'),'warning') end
 end

 helix.ui.on('calibration',function()
  if cal_view or working then return end
  cal_key=nil
  cal_view=helix.ui.overlay('brasa__calibration',{title=T('cal_title'),on_close=function()cal_view=nil end})
  draw_calibration()
 end)
 helix.ui.on('cal_start',function(kind)
  if not setup_names[kind] or not permitted(cal_view) then return end
  local setup=read_status().ad5x_setup
  if not setup or (kind=='finish' and not setup.pending_save) then return end
  local message=kind=='finish' and 'cal_save_confirm' or kind=='zoffset' and 'cal_z_confirm' or 'cal_run_confirm'
  helix.ui.confirm(T(setup_names[kind]),T(message),{
   confirm_text=T('confirm'),on_confirm=function()
    if not permitted(cal_view) then return end
    local latest=read_status().ad5x_setup
    if latest and (kind~='finish' or latest.pending_save) then run_calibration({step=kind,action='start'}) end
   end,
  })
 end)
 helix.ui.on('cal_abort',function()
  if not cal_view or working or not ready() or not guard(false) then return end
  if setup_active(read_status().ad5x_setup or {}) then run_calibration({action='abort'}) end
 end)
 helix.ui.on('cal_adjust',function(arg)
  if not cal_view or working or not guard(false) then return end
  local setup=read_status().ad5x_setup or {}
  if setup.step~='zoffset' or setup.state~='waiting_user' or setup.prompt then return end
  local delta=arg=='down' and -.01 or arg=='up' and .01
  if delta then run_calibration({action='adjust',delta=delta}) end
 end)
 helix.ui.on('cal_accept',function()
  if not cal_view or working or not guard(false) then return end
  local setup=read_status().ad5x_setup or {}
  if setup.step=='zoffset' and (setup.state=='waiting_user' or setup.prompt=='clear_bed') then
   run_calibration({action='accept'})
   return
  end
  if not setup.pending_save or not clear_to_work(read_status()) then return end
  helix.ui.confirm(T('cal_save'),T('cal_save_confirm'),{
   confirm_text=T('confirm'),on_confirm=function()
    if permitted(cal_view) and (read_status().ad5x_setup or {}).pending_save then
     run_calibration({step='finish',action='start'})
    end
   end,
  })
 end)

 return function()
  draw_motion()
  draw_calibration()
 end
end
