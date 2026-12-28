-- SPDX-License-Identifier: GPL-3.0-or-later
local model=require('model')
local submenus=require('submenus')
local steps={.1,1}
local jog={xm={'X',-1},xp={'X',1},ym={'Y',-1},yp={'Y',1}}
local errors={limit='motion_limit',heaters_active='purge_heaters',busy='motion_busy',stale_step='purge_changed'}

return function(T,ready,guard,read_status,clear_to_work,activity,confirm,style,choice)
 local view,drawing
 local canvas=helix.canvas('purge_box')
 local label,tile,button=style.label,style.tile,style.button

 local function current()
  local live=read_status()
  local setup=live.ad5x_setup or {}
  local box=ready() and type(setup.purge_box)=='table' and setup.purge_box or nil
  return live,setup,box
 end

 local function heaters_off(live)
  return (live.extruder or {}).target==0 and (live.heater_bed or {}).target==0
 end

 local function owns_preview(setup,box)
  return box and type(box.preview)=='table' and setup.step=='trash'
     and type(setup.step_started)=='number' and setup.step_started>0
 end

 local function position(point)
  if type(point)~='table' or type(point[1])~='number' or type(point[2])~='number' then return '—' end
  local separator=T('decimal_separator')
  return 'X '..model.decimal(point[1],1,separator)..'  ·  Y '..model.decimal(point[2],1,separator)..' mm'
 end

 local function draw()
  if not view then return end
  local live,setup,box=current()
  local active=owns_preview(setup,box)
  local moving=activity.busy or active and (setup.state=='running' or box.pending)
  local editable=active and setup.state=='waiting_user' and not moving and setup.action~='stopping'
     and heaters_off(live)
  local startable=box and clear_to_work(live) and heaters_off(live) and not activity.busy
  local discard=active and setup.action~='saving' and setup.action~='stopping' and not activity.busy
  local hint=not ready() and 'motion_offline' or not box and 'purge_unavailable'
     or active and setup.action=='stopping' and 'purge_stopping'
     or active and setup.action=='saving' and 'purge_saving' or moving and 'purge_moving'
     or editable and 'purge_align' or not heaters_off(live) and 'purge_heaters'
     or not clear_to_work(live) and 'motion_busy'
     or setup.step=='trash' and setup.state=='done' and 'purge_saved'
     or setup.step=='trash' and setup.state=='aborted' and 'purge_discarded'
     or setup.step=='trash' and setup.state=='failed' and 'purge_failed' or 'purge_hint'
  local saved,preview=position(box and box.saved),position(active and box.preview)
  local key=table.concat({T(hint),saved,preview,tostring(startable),tostring(editable),tostring(discard)},'|')
  if key==drawing then return end
  drawing=key
  canvas:clear()
  tile(canvas,0,0,676,50,editable)
  label(canvas,62,15,model.title_lines(T(hint),594,1,'small'),'small',editable and 'secondary' or 'text')
  tile(canvas,0,62,332,76)
  tile(canvas,344,62,332,76,editable)
  label(canvas,14,71,T('purge_saved_position'),'xs','text_muted')
  label(canvas,358,71,T('purge_preview_position'),'xs','text_muted')
  label(canvas,14,94,saved,'body')
  label(canvas,358,94,preview,'body',editable and 'secondary' or 'text')
  for i,name in ipairs({'X-','X+','Y-','Y+',T('purge_factory')}) do
   button(canvas,(i-1)*137,213,128,48,name,false,editable,18)
  end
  button(canvas,0,285,220,54,T('purge_position'),startable,startable,20)
  button(canvas,228,285,220,54,T('purge_save'),editable,editable,20)
  button(canvas,456,285,220,54,T('purge_discard'),false,discard,20)
  canvas:commit()
 end

 local function rpc(params)
  activity.busy=true
  draw()
  local response,err=helix.moonraker.call('printer.ad5x_setup.control',params)
  if not response then
   local code=tostring(err):match('%[([%w_]+)%]')
   helix.ui.toast(T(errors[code] or 'cal_request_failed'),'warning')
  end
  if ready() then guard(false) end
  activity.busy=false
  draw()
 end

 helix.ui.on('purge_box',function()
  if view or not choice then return end
  drawing=nil
  choice:set(0)
  view=submenus.show('brasa__purge_box',{
   title=T('purge_title'),step=T('motion_step'),options=T('motion_tenth')..'\n1 mm',
   on_close=function()view=nil end,
  })
  if ready() then guard(false) end
  draw()
 end)

 local function can_start(owner)
  if not owner or view~=owner or not owner:is_open() or activity.busy or not guard(false,true)
     or view~=owner or not owner:is_open() or activity.busy then return false end
  local live,_,box=current()
  if not box then helix.ui.toast(T('purge_unavailable'),'warning');return false end
  if not clear_to_work(live) then helix.ui.toast(T('motion_busy'),'warning');return false end
  if not heaters_off(live) then helix.ui.toast(T('purge_heaters'),'warning');return false end
  return true
 end

 helix.ui.on('purge_position',function()
  local owner=view
  if not can_start(owner) then return end
  confirm(T('purge_title'),T('purge_confirm'),{
   confirm_text=T('purge_position'),on_confirm=function()
    if can_start(owner) then rpc({step='trash',action='start',preview=1}) end
   end,
  })
 end)

 helix.ui.on('purge_adjust',function(direction)
  local owner=view
  if not owner or not owner:is_open() or activity.busy or not guard(false)
     or view~=owner or not owner:is_open() or activity.busy then return end
  local live,setup,box=current()
  if not owns_preview(setup,box) then return end
  local params={step='trash',expected_start=setup.step_started}
  if direction=='discard' then
   if setup.action~='stopping' and setup.action~='saving' then
    params.action='abort';rpc(params)
   end
   return
  end
  if setup.state~='waiting_user' or box.pending or setup.action=='stopping' or not heaters_off(live) then return end
  if direction=='save' then
   params.action='purge_save'
  else
   params.action='purge_preview'
   local op,step=jog[direction],steps[choice:get()+1]
   if direction=='factory' then params.direction='factory'
   elseif op and step then params.direction,params.delta=op[1],op[2]*step
   else return end
  end
  rpc(params)
 end)

 return draw
end
