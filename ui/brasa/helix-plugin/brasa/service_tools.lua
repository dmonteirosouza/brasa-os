-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
local model=require('model')

local routes={'display','nozzle','cold_pull','macros','console','power','ssh'}
local macro_names={'endstops','position','ifs','sensor'}
local macros={
 endstops='QUERY_ENDSTOPS',position='GET_POSITION',ifs='IFS_STATUS',sensor='GET_FILAMENT_VALUE',
}
local sleep_times={0,60,300,600,1200,1800,3600}
local cold_materials={'PLA','Nylon','service_cleaning'}
local power_methods={reboot='machine.reboot',shutdown='machine.shutdown'}

local function result(reply)
 return type(reply)=='table' and (reply.result or reply) or {}
end

local function native(name)
 return helix.ui[name] or function() end
end

local function trim(value)
 return (value:match('^ *(.-) *$'))
end

return function(T, ready, guard, read_status, manual_controls_allowed, command, confirm, choice, toggle)
 local hub,view,sleep_view,timer,active,last_drawing
 local console_page,console_lines=1,{}
 local console_state,console_request
 local cold,nozzle,dragging
 local display=native('brasa_display')
 local pull=native('brasa_cold_pull')
 local canvas=helix.canvas('service_readout')

 local function status_query(objects)
  return result(helix.moonraker.query(objects)).status or {}
 end
 local function warn(message)
  helix.ui.toast(T(message or 'system_unavailable'),'warning')
 end
 local function inactive(cold_machine)
  if not guard(false,true) then return false end
  local state=read_status()
  if not manual_controls_allowed(state) or (cold_machine and
      ((state.extruder or {}).target~=0 or (state.heater_bed or {}).target~=0)) then
   warn('system_busy')
   return false
  end
  return true
 end
 local function ask(title,message,action,warning)
  local owner=view
  confirm(title,message,{severity=warning and 'warning' or nil,confirm_text=T('confirm'),
   on_confirm=function() if view==owner and owner and owner:is_open() then action() end end})
 end

 local function read_nozzle()
  if not ready() then return end
  local n=status_query({ad5x_nozzle={'size','local','sizes'}}).ad5x_nozzle
  if not n or type(n.size)~='number' or type(n.sizes)~='table' then return end
  local sizes={}
  local index
  for _,size in ipairs(n.sizes) do
   if type(size)=='number' and size>=0.15 and size<=2 and #sizes<10 then
    sizes[#sizes+1]=size
    if size==n.size then index=#sizes-1 end
   end
  end
  if index then return {size=n.size,sizes=sizes,index=index,local_override=n['local']~=false} end
 end
 local function diameter(size)
  return model.decimal(size,2,T('decimal_separator'))..' mm'
 end
 local function draw(key,body)
  if key==last_drawing then return end
  last_drawing=key
  canvas:clear()
  body()
  canvas:commit()
 end
 local function text(x,y,caption,font,color)
  canvas:text(x,y,tostring(caption),{font=font or 'small',color=color or 'text'})
 end
 local function tile(x,y,w,h,selected)
  canvas:rect(x,y,w,h,{fill=selected and 'elevated_bg' or 'card_bg',
   border=selected and 'secondary' or 'border',border_width=1,radius=10})
 end
 local function centered(x,y,w,caption,color)
  text(x+(w-helix.ui.text_width(caption,'small'))/2,y,caption,'small',color)
 end
 local function bounded(caption,width,font)
  if not utf8.len(caption) then return T('no_data') end
  if helix.ui.text_width(caption,font)<=width then return caption end
  while caption~='' and helix.ui.text_width(caption..'…',font)>width do
   caption=caption:sub(1,utf8.offset(caption,-1)-1)
  end
  return caption..'…'
 end

 local function draw_console()
  local page_size=8
  local pages=math.max(1,math.ceil(#console_lines/page_size))
  console_page=math.min(math.max(1,console_page),pages)
  toggle:set((console_page>1 and 1 or 0)+(console_page<pages and 2 or 0))
  draw({},function()
   local first=(console_page-1)*page_size+1
   if #console_lines==0 then
    local state=console_state or 'empty'
    local detail=state=='loading' and 'state_wait_detail' or 'service_console_'..state..'_detail'
    model.status_card(canvas,12,12,650,T('service_console_'..state),T(detail),
                      state=='unavailable' and 'warning' or state)
    return
   end
   for i=first,math.min(#console_lines,first+page_size-1) do
    local row=console_lines[i]
    local prefix=row.kind=='command' and '>  ' or '    '
    text(12,10+(i-first)*27,bounded(prefix..row.text,644,'small'),'small',
     row.kind=='command' and 'secondary' or 'text')
   end
   centered(0,232,676,T('service_console_page',console_page,pages),'text_muted')
  end)
 end
 local function read_console()
  if active~='console' or not view or console_request==view then return end
  if helix.printer.get('connected')~=true then
   console_lines,console_state={},'unavailable'
   draw_console()
   return
  end
  local owner=view
  console_request=owner
  console_state='loading'
  if #console_lines==0 then draw_console() end
  local records=result(helix.moonraker.call('server.gcode_store',{count=30})).gcode_store
  if console_request==owner then console_request=nil end
  if owner~=view then return end
  console_lines={}
  console_state=type(records)=='table' and 'empty' or 'unavailable'
  for i=type(records)=='table' and #records or 0,1,-1 do
   local entry=records[i]
   if type(entry)=='table' and type(entry.message)=='string' then
    local message=entry.message:sub(1,1024)
    for line in message:gmatch('[^\r\n]+') do
     console_lines[#console_lines+1]={text=line:gsub('%c',' '),kind=entry.type}
     if #console_lines>=80 then break end
    end
   end
   if #console_lines>=80 then break end
  end
  draw_console()
 end

 local end_notes={[2]='timeout',[3]='target',[4]='print',[5]='offline',[6]='no_heat'}
 local function cold_actions(s)
  return ({
   [0]={'start'}, [1]=s.can_home_park==1 and {'park','ready'} or {'ready'},
   [3]={'extrude','fed'}, [5]={'pulled'}, [6]={'repeat','done'},
  })[s.stage] or {}
 end
 local function cold_description(s)
  local stage=s.stage
  if stage==0 then return T('service_cold_warning') end
  if stage==1 then return T(s.toolhead_loaded==1 and 'service_cold_loaded' or 'service_cold_unload') end
  if stage==3 then return T('service_cold_feed_'..(s.feed_mode or 0)) end
  if stage==4 and s.has_fan==0 then return T('service_cold_no_fan') end
  if stage==5 and s.toolhead_loaded==1 then return T('service_cold_detach') end
  if stage==9 and end_notes[s.end_reason] then return T('service_cold_end_'..end_notes[s.end_reason]) end
  return T('service_cold_info_'..stage)
 end
 local function lines(caption,width)
  local row,output='',{}
  for word in caption:gmatch('%S+') do
   local candidate=row=='' and word or row..' '..word
   if row~='' and helix.ui.text_width(candidate,'small')>width then output[#output+1],row=row,word
   else row=candidate end
  end
  output[#output+1]=row
  return output
 end
 local function draw_cold()
  if active~='cold_pull' or not view then return end
  local s=pull()
  if not s or type(s.stage)~='number' then return end
  cold=s
  local stage=s.stage
  if choice:get()~=stage then choice:set(stage) end
  if stage==0 and toggle:get()~=s.hold_pressure then toggle:set(s.hold_pressure or 0) end
  local key={}
  for k,v in pairs(s) do key[#key+1]=k..'='..tostring(v) end
  table.sort(key)
  draw(table.concat(key,'|'),function()
   tile(0,0,676,stage==0 and 92 or 148)
   text(51,12,T('service_cold_stage_'..stage),'body','secondary')
   for n,line in ipairs(lines(cold_description(s),638)) do text(16,43+21*(n-1),line) end
   if stage==0 then
    for i,material in ipairs(cold_materials) do
     local x=(i-1)*228
     tile(x,104,220,45,s.material==i-1)
     model.button_caption(canvas,x,104,220,45,i==3 and T(material) or material)
    end
    for n,row in ipairs({{'service_cold_soak',s.soak_text},{'service_cold_pull_target',s.pull_text}}) do
     local y=160+(n-1)*53
     tile(0,y,676,46)
     text(16,y+12,T(row[1]))
     centered(412,y+12,200,row[2] or '—','secondary')
    end
    if s.refusal~=0 then text(3,327,T('service_cold_refused_'..s.refusal),'small','warning') end
   else
    local temp=stage>=2 and stage<=5 and (s.temp_text or '—') or ''
    if temp~='' then text(16,107,temp,'heading','secondary') end
    if stage>=2 and stage<=5 then
     tile(0,159,676,58)
     canvas:rect(16,181,644,10,{fill='border',radius=5})
     local width=644*math.min(100,math.max(0,s.progress or 0))/100
     if width>1 then canvas:rect(16,181,width,10,{fill='secondary',radius=5}) end
    end
    if s.lane_needs_reseat==1 then
     for n,line in ipairs(lines(T('service_cold_reseat'),646)) do
      text(10,235+(n-1)*21,line,'small','warning')
     end
    end
   end
   tile(0,352,190,44)
   model.button_caption(canvas,0,352,190,44,T(stage<7 and 'cancel' or 'close'))
   for i,action in ipairs(cold_actions(s)) do
    local x=202+(i-1)*240
    local enabled=(action~='start' or s.refusal==0) and (action~='extrude' or s.busy~=1)
    tile(x,352,234,44,enabled)
    model.button_caption(canvas,x,352,234,44,T('service_cold_action_'..action),enabled and 'text' or 'text_muted')
   end
  end)
 end

 local function stop_view()
  if timer then timer:cancel();timer=nil end
  if dragging then display('preview',dragging);dragging=nil end
  if active=='cold_pull' then
   local s=pull()
   if s and s.stage>=1 and s.stage<=6 then pull('cancel') end
   cold=nil
  end
  view,active,last_drawing=nil,nil,nil
 end
 local function open_view(name,attrs)
  attrs.title=T('service_'..name)
  attrs.on_close=stop_view
  view=submenus.show('brasa__service_'..name,attrs)
  if view then active=name end
  return view
 end

 helix.ui.on('service_tools',function()
  if hub then return end
  local attrs={title=T('service_title'),on_close=function()hub=nil end}
  for _,route in ipairs(routes) do
   attrs[route]=T('service_'..route)
   attrs[route..'_detail']=T('service_'..route..'_detail')
  end
  hub=submenus.show('brasa__service_tools',attrs)
 end)

 local function open_console()
  console_page,console_lines,console_state=1,{},'loading'
  if open_view('console',{refresh=T('service_refresh'),previous=T('file_previous'),next=T('file_next'),
      enter=T('service_console_enter')}) then read_console() end
 end
 local function open_display()
  local value=display()
  if not value then return warn() end
  choice:set(value.brightness)
  toggle:set(value.sleep_printing)
  open_view('display',{brightness=T('service_brightness'),sleep=T('service_sleep'),
   sleep_printing=T('service_sleep_printing'),touch=T('service_touch'),
   touch_hint=T(value.touch==1 and 'service_touch_hint' or 'system_unavailable'),
   brightness_disabled=value.dimmable==1 and 'false' or 'true',
   brightness_info=value.dimmable==1 and '' or T('service_brightness_fixed')})
 end
 local function open_nozzle()
  nozzle=read_nozzle()
  local options={}
  for i,size in ipairs(nozzle and nozzle.sizes or {}) do options[i]=diameter(size) end
  choice:set(nozzle and nozzle.index or 0)
  toggle:set(nozzle and not nozzle.local_override and 0 or -1)
  open_view('nozzle',{label=T('service_nozzle_diameter'),apply=T('apply'),
   current=nozzle and T('service_nozzle_current',diameter(nozzle.size)) or T('no_data'),
   options=#options>0 and table.concat(options,'\n') or T('no_data'),
   hint=T(not nozzle and 'system_unavailable' or nozzle.local_override and 'service_nozzle_override'
       or 'service_nozzle_hint')})
 end
 helix.ui.on('service_route',function(name)
  if not hub or view then return end
  if name=='display' then open_display()
  elseif name=='nozzle' then open_nozzle()
  elseif name=='cold_pull' then
   if not pull('setup') then return warn() end
   if open_view(name,{pressure=T('service_cold_pressure')}) then
    draw_cold()
    timer=helix.timer.every(500,draw_cold)
   end
  elseif name=='macros' then
   local attrs={}
   for _,key in ipairs(macro_names) do
    attrs[key]=T('service_macro_'..key)
    attrs[key..'_code']=macros[key]
   end
   open_view(name,attrs)
  elseif name=='console' then
   open_console()
  elseif name=='power' then
   open_view(name,{reboot=T('service_reboot'),reboot_detail=T('service_reboot_detail'),
    shutdown=T('service_shutdown'),shutdown_detail=T('service_shutdown_detail')})
  elseif name=='ssh' then
   if not native('brasa_ssh_access')(T('service_ssh'),T('service_ssh_help'),
      T('service_ssh_reset'),T('service_ssh_locked'),T('close')) then warn() end
  end
 end)

 helix.ui.on('service_brightness_begin',function()
  if active~='display' or sleep_view then return end
  local current=display()
  if current and current.dimmable==1 then dragging=current.brightness end
 end)
 helix.ui.on('service_brightness_preview',function()
  if dragging then display('preview',choice:get()) end
 end)
 helix.ui.on('service_brightness_commit',function()
  if not dragging then return end
  local old=dragging
  dragging=nil
  if old~=choice:get() then display('brightness',choice:get()) end
 end)
 helix.ui.on('service_brightness_cancel',function()
  if not dragging then return end
  local old=dragging
  dragging=nil
  display('preview',old)
  choice:set(old)
 end)
 helix.ui.on('service_sleep_printing',function()
  if active~='display' or sleep_view then return end
  local current=display()
  if not current then return end
  display('sleep_printing',1-current.sleep_printing)
  toggle:set(display().sleep_printing)
 end)
 helix.ui.on('service_sleep',function()
  if active~='display' or sleep_view then return end
  local current=display()
  if not current then return end
  local labels={T('service_sleep_never')}
  local index=0
  for n=2,#sleep_times do
   labels[n]=T('service_sleep_minutes',sleep_times[n]/60)
   if current.sleep==sleep_times[n] then index=n-1 end
  end
  choice:set(index)
  sleep_view=submenus.show('brasa__service_sleep',{title=T('service_sleep'),options=table.concat(labels,'\n'),
   apply=T('apply'),hint=T('service_sleep_hint'),
   on_close=function()
    sleep_view=nil
    local current=display()
    if active=='display' and current then choice:set(current.brightness) end
   end})
  if not sleep_view then choice:set(current.brightness) end
 end)
 helix.ui.on('service_sleep_apply',function()
  if not sleep_view or not sleep_times[choice:get()+1] then return end
  if display('sleep',choice:get()) then sleep_view:close() else warn() end
 end)
 helix.ui.on('service_touch',function()
  if active~='display' or sleep_view then return end
  local s=display()
  if not s or s.touch~=1 then return warn() end
  ask(T('service_touch'),T('service_touch_prompt'),function()
   if not display('touch') then warn() end
  end)
 end)

 helix.ui.on('service_nozzle_apply',function()
  if active~='nozzle' or not nozzle or nozzle.local_override then return end
  local selected=nozzle.sizes[choice:get()+1]
  local owner=view
  if not selected or selected==nozzle.size or not inactive(true) or view~=owner then return end
  ask(T('service_nozzle'),T('service_nozzle_prompt',diameter(selected)),function()
   if not inactive(true) or view~=owner then return end
   local current=read_nozzle()
   if view~=owner then return end
   if not current or current.local_override or current.size~=nozzle.size then return warn() end
   for _,size in ipairs(current.sizes) do
    if size==selected then
     if command(('SET_NOZZLE_SIZE SIZE=%.2f'):format(size)) and view==owner then owner:close() end
     return
    end
   end
   warn()
  end,true)
 end)

 helix.ui.on('service_macro',function(name)
  local owner=view
  if active~='macros' or not macros[name] or not guard(false) or view~=owner then return end
  local allowed=result(helix.moonraker.call('printer.gcode.help'))
  if not allowed[macros[name]] then return warn() end
  if view~=owner or active~='macros' then return end
  if command(macros[name]) and view==owner then
   owner:close()
   helix.timer.after(180,function()
    if hub and not view then open_console() end
   end)
  end
 end)
 helix.ui.on('service_console_page',function(delta)
  if active~='console' then return end
  if delta=='0' then console_page=1;read_console()
  elseif delta=='1' or delta=='-1' then console_page=console_page+tonumber(delta);draw_console() end
 end)
 helix.ui.on('service_console_enter',function()
  local owner=view
  if active~='console' or not inactive(false) or view~=owner then return end
  local function valid(input)
   return type(input)=='string' and #input<=80 and not input:find('[^ -~]')
       and (trim(input):match('^[%a_][%w_]*$') or trim(input):match('^[%a_][%w_]* +.+'))~=nil
       and not input:find('[;#]')
  end
  helix.ui.edit_text({title=T('service_console_enter'),value='',max_length=80,
   validate=function(input) return valid(input),T('service_console_invalid') end,
   on_accept=function(input)
    if active~='console' or view~=owner or not valid(input) then return end
    local script=trim(input)
    helix.timer.after(150,function()
     if view~=owner then return end
     ask(T('service_console_enter'),T('service_console_confirm',script),function()
      if inactive(false) and view==owner and command(script) then
       console_page=1
       helix.timer.after(400,function() if view==owner then read_console() end end)
      end
     end,true)
    end)
   end})
 end)

 helix.ui.on('service_power',function(name)
  local method=power_methods[name]
  local owner=view
  if active~='power' or not method or not inactive(true) or view~=owner then return end
  ask(T('service_'..name),T('service_'..name..'_prompt'),function()
   if not inactive(true) or view~=owner then return end
   if helix.moonraker.call(method,{}) then helix.ui.toast(T('system_requested'),'info')
   else warn('system_failed') end
  end,true)
 end)
 helix.ui.on('service_cold_setup',function(arg)
  if active~='cold_pull' or not cold or cold.stage~=0 then return end
  if arg=='pressure' then pull('pressure',1-(cold.hold_pressure or 0))
  else
   local name,value=(arg or ''):match('^(%a+):(-?%d+)$')
   if not name or (name~='material' and name~='soak' and name~='pull') then return end
   pull(name,tonumber(value))
  end
  draw_cold()
 end)
 helix.ui.on('service_cold_action',function(arg)
  if active~='cold_pull' or not cold then return end
  if arg=='close' then
   if cold.stage>=1 and cold.stage<=6 then pull('cancel');draw_cold()
   else view:close() end
   return
  end
  local action=cold_actions(cold)[tonumber(arg)]
  if not action or (action=='extrude' and cold.busy==1) then return end
  if action=='start' or action=='park' then
   local stage,owner=cold.stage,view
   if action=='start' and (cold.refusal~=0 or not inactive(true) or view~=owner) then return end
   ask(T('service_cold_action_'..action),T('motion_confirm_bed'),function()
    if not inactive(action=='start') or view~=owner then return end
    local now=pull()
    if not now or now.stage~=stage then return end
    if action=='start' and now.refusal~=0 then return end
    pull(action)
    draw_cold()
   end,true)
  else
   pull(action)
   draw_cold()
  end
 end)
end
