-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
-- Manual movement and the AD5X's existing calibration state machine.
local model=require('model')

return function(T,ready,guard,read_status,command,confirm,manual_controls_allowed,preference_choice)
 local motion_view
 local motion=helix.canvas('motion')
 local activity={busy=false}
 local steps={0.1,1,10}
 local axis_indices={X=1,Y=2,Z=3}
 local step,unlocked=1,false
 local motion_key
 manual_controls_allowed=manual_controls_allowed or model.manual_controls_allowed

 local function homed_all(s)
  local axes=(s.toolhead or {}).homed_axes or ''
  return axes:find('x',1,true) and axes:find('y',1,true) and axes:find('z',1,true)
 end

 local function clear_to_work(s)
  return ready() and manual_controls_allowed(s)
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
  model.button_caption(canvas,x,y,w,h,name,enabled and 'text' or 'text_muted',inset)
 end

 local function draw_motion()
  if not motion_view then return end
  local s=read_status()
  local axes=(s.toolhead or {}).homed_axes or ''
  local pos=(s.gcode_move or {}).gcode_position or {}
  local allowed=clear_to_work(s) and not activity.busy
  local has_home=homed_all(s)
  local hint=not ready() and 'motion_offline' or activity.busy and 'motion_running' or not allowed and 'motion_busy'
              or not has_home and 'motion_home_first' or not unlocked and 'motion_clear_first' or 'motion_ready'
  local values={}
  for n,axis in ipairs({'x','y','z'}) do
   values[n]=ready() and axes:find(axis,1,true) and type(pos[n])=='number'
      and T('motion_position',model.decimal(pos[n],2,T('decimal_separator'))) or '—'
  end
  local key=table.concat(values,'|')..'|'..hint..'|'..step..'|'..T('motion_step')
  if key==motion_key then return end
  motion_key=key
  motion:clear()
  tile(motion,0,0,676,43)
  local status_color=hint=='motion_ready' and 'success' or 'secondary'
  badge(motion,10,5,32,32,status_color)
  label(motion,55,11,T(hint),'small',hint=='motion_ready' and 'success' or 'text')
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
  tile(motion,0,229,676,62)
  label(motion,58,249,T('motion_step'),'small')
  for n,caption in ipairs({T('motion_tenth'),'1 mm','10 mm'}) do
   button(motion,250+(n-1)*138,239,124,42,caption,n==step,true)
  end
  button(motion,0,303,220,52,T('motion_home_all'),true,allowed,28)
  button(motion,456,303,220,52,T('motion_disable'),false,allowed,28)
  motion:commit()
 end

 local update_calibration,open_calibration=require('calibration')(T,ready,guard,read_status,clear_to_work,activity,confirm,
  {label=label,tile=tile,badge=badge,button=button},preference_choice)
 local update_purge=require('purge_box')(T,ready,guard,read_status,clear_to_work,activity,confirm,
  {label=label,tile=tile,button=button},preference_choice)

 local function finish_work()
  activity.busy=false
  draw_motion()
  update_calibration()
 end
 local function move_command(script)
  activity.busy=true
  draw_motion()
  local ok=command(script)
  finish_work()
  return ok
 end

 local function permitted(view)
  if not view or activity.busy or not guard(false,true) then return false end
  if not clear_to_work(read_status()) then
   helix.ui.toast(T('motion_busy'),'warning')
   return false
  end
  return true
 end

 helix.ui.on('motion',function()
  if motion_view or activity.busy then return end
  motion_key,unlocked,step=nil,false,1
  motion_view=submenus.show('brasa__motion',{title=T('motion_title'),purge=T('purge_title'),
   on_close=function() motion_view=nil end})
  draw_motion()
 end)
 helix.ui.on('motion_step',function(arg)
  local n=tonumber(arg)
  if motion_view and steps[n] then step=n;draw_motion() end
 end)
 helix.ui.on('motion_home',function()
  if not permitted(motion_view) then return end
  confirm(T('motion_home_all'),T('motion_confirm_bed'),{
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
  confirm(T('motion_disable'),T('motion_motor_hint'),{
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
   activity.busy=true
   draw_motion()
   local script=('SAVE_GCODE_STATE NAME=BRASA_JOG\nG1 %s%.3f F%d\nRESTORE_GCODE_STATE NAME=BRASA_JOG\nM400')
       :format(axis,position,axis=='Z' and 300 or 1800)
   if not command(script) and ready() then command('RESTORE_GCODE_STATE NAME=BRASA_JOG') end
   finish_work()
  end
  if unlocked then jog();return end
  confirm(T('motion_title'),T('motion_confirm_bed'),{
   confirm_text=T('confirm'),on_confirm=function()
    if permitted(motion_view) then unlocked=true;jog() end
   end,
  })
 end)

 return function()
  draw_motion()
  update_calibration()
  update_purge()
 end,open_calibration
end
