-- SPDX-License-Identifier: GPL-3.0-or-later
package.path=assert(os.getenv('BRASA_ROOT'))..'/?.lua;'..package.path
local model=require('model')
local handlers,stack,calls,commands,writes={},{},{},{},{}
local confirmation,editor,tick
local command_ok,shutdown_ok=true,true
local toast
local connected,klipper_ready=true,true
local console_response="records"
local drawn={}
local language='pt'
local locales={pt=require('locales.pt'),en=require('locales.en')}
local function T(key,...)
 local msg=assert(locales[language][key],key)
 return select('#',...)>0 and msg:format(...) or msg
end
local function subject()
 return {value=0,get=function(s)return s.value end,set=function(s,v)s.value=v end}
end
local choice,toggle=subject(),subject()
local working,leave_during_guard=false,false
local state={print_stats={state='standby'},extruder={target=0},heater_bed={target=0}}
local state_display={brightness=90,dimmable=1,sleep=0,sleep_printing=0,touch=1}
local state_cold={stage=0,material=0,hold_pressure=0,refusal=0,soak_text='220 °C',pull_text='90 °C'}
local ssh_available,ssh_dialog=true
local nozzle={size=.4,['local']=false,sizes={.2,.25,.4,.6,.8,1}}
local timer={cancel=function()end}
local function event(name,arg) assert(handlers[name],name)(arg) end
local function current() return assert(stack[#stack]) end
local function close() current():close() end
local function confirm() assert(confirmation);event('confirm_action','accept') end
local function cancel() assert(confirmation);event('confirm_action','cancel') end
local function route(name) event('service_route',name);assert(current().name=='brasa__service_'..name) end
local function display(action,value)
 if not action then return state_display end
 writes[#writes+1]={action,value}
 if action=='brightness' then state_display.brightness=value
 elseif action=='sleep_printing' then state_display.sleep_printing=value
 elseif action=='sleep' then state_display.sleep=({0,60,300,600,1200,1800,3600})[value+1] end
 return true
end
local function pull(action,value)
 if not action then return state_cold end
 writes[#writes+1]={action,value}
 if action=='start' then state_cold.stage=1;return 0 end
 if action=='cancel' then state_cold.stage=8 end
 if action=='setup' then state_cold.stage=0 end
 if action=='material' then state_cold.material=value end
 return true
end
helix={
 ui={on=function(name,fn)handlers[name]=fn end,
  toast=function(text,severity)toast={text,severity} end,text_width=function(s)return #s*8 end,
  brasa_display=display,brasa_cold_pull=pull,edit_text=function(opts)editor=opts end,
  brasa_ssh_access=function(...)ssh_dialog={...};return ssh_available end,
  dialog=function(name,attrs)
   assert(name=='brasa__confirmation' and not confirmation)
   local dialog={attrs=attrs}
   function dialog:is_open()return confirmation==self end
   function dialog:close()
    assert(self:is_open())
    confirmation=nil
    attrs.on_close('plugin')
   end
   confirmation=dialog
   return dialog
  end,
  overlay=function(name,attrs)
   local h={name=name,attrs=attrs,alive=true}
   function h:is_open()return self.alive end
   function h:close()
    assert(current()==self)
    table.remove(stack);self.alive=false;self.attrs.on_close('back')
   end
   stack[#stack+1]=h
   return h
  end},
 timer={after=function(_,f)f()end,every=function(_,f)tick=f;return timer end},
 printer={get=function(name) if name=='connected' then return connected end end},
 canvas=function()return {clear=function()drawn={} end,commit=function()end,
  text=function(_,_,_,label)drawn[label]=true end,rect=function()end}end,
 moonraker={query=function()return {status={ad5x_nozzle=nozzle}} end,call=function(method)
  calls[#calls+1]=method
  if method=='machine.shutdown' and not shutdown_ok then return nil,'request refused' end
  if method=='printer.gcode.help' then return {QUERY_ENDSTOPS='Read limit switches'} end
  if method=='server.gcode_store' then
   if console_response=='failed' then return nil end
   return {gcode_store=console_response=='empty' and {} or {{type='response',message='x:open'}}}
  end
  return {}
 end},
}
require('service_tools')(T,function()return klipper_ready and connected end,function()
 if leave_during_guard then leave_during_guard=false;close() end
 return connected and klipper_ready
end,function()return state end,
 function(s)return not working and model.manual_controls_allowed(s) end,
 function(s)commands[#commands+1]=s;return command_ok end,
 require('confirmation')(T),choice,toggle)

event('service_tools')
assert(current().attrs.title=='Manutenção')
event('service_route','ssh')
assert(current().name=='brasa__service_tools' and ssh_dialog[1]=='Acesso SSH' and #ssh_dialog==5)
assert(#calls==0 and #writes==0 and #commands==0)
ssh_available=false
event('service_route','ssh')
assert(current().name=='brasa__service_tools' and toast[2]=='warning')
ssh_available=true
route('display')
event('service_brightness_begin');choice:set(75)
event('service_brightness_preview')
assert(state_display.brightness==90 and writes[#writes][1]=='preview')
event('service_brightness_commit')
assert(state_display.brightness==75)
event('service_sleep');choice:set(3);event('service_sleep_apply')
assert(state_display.sleep==600 and choice:get()==75)
event('service_sleep_printing')
assert(state_display.sleep_printing==1)
local count=#writes
event('service_touch')
assert(#writes==count)
confirm()
assert(writes[#writes][1]=='touch')
close()

route('nozzle')
choice:set(3)
event('service_nozzle_apply')
assert(#commands==0)
working=true;confirm();working=false
assert(#commands==0)
event('service_nozzle_apply')
confirm()
assert(commands[1]=='SET_NOZZLE_SIZE SIZE=0.60' and current().name=='brasa__service_tools')

route('cold_pull')
event('service_cold_setup','material:1')
assert(state_cold.material==1)
event('service_cold_action','1')
assert(state_cold.stage==0)
confirm()
assert(state_cold.stage==1)
for stage=2,7 do state_cold.stage=stage;tick() end
state_cold.stage=9
for reason=2,6 do state_cold.end_reason=reason;tick() end
state_cold.stage=4
close()
assert(state_cold.stage==8)

route('console')
assert(drawn['    x:open'])
connected=false
event('service_console_page','0')
assert(drawn[T('service_console_unavailable')] and not drawn[T('service_console_empty')])
connected,klipper_ready=true,false
console_response='empty'
event('service_console_page','0')
assert(drawn[T('service_console_empty')],'Moonraker history must remain readable when Klipper is not ready')
console_response='failed'
event('service_console_page','0')
assert(drawn[T('service_console_unavailable')] and not drawn[T('service_console_empty')])
console_response,klipper_ready='records',true
close()

route('macros')
event('service_macro','missing')
assert(#commands==1)
event('service_macro','endstops')
assert(commands[2]=='QUERY_ENDSTOPS' and current().name=='brasa__service_console')
event('service_console_enter')
for _,bad in ipairs({'','M105\nM112','M105; M112','M105#M112',' ? ','M105=M112'}) do
 assert(not editor.validate(bad),bad)
end
assert(editor.validate(' M105 '))
editor.on_accept(' M105 ')
assert(#commands==2)
confirm()
assert(commands[3]=='M105')
event('service_console_enter');editor.on_accept('GET_POSITION')
close()
confirm()
assert(#commands==3,'stale confirmation sent a command')

route('power')
event('service_power','reboot')
state.extruder.target=220;confirm();state.extruder.target=0
assert(calls[#calls]~='machine.reboot')
event('service_power','reboot')
confirm()
assert(calls[#calls]=='machine.reboot')
event('service_power','shutdown')
confirm()
assert(calls[#calls]=='machine.shutdown')
event('service_power','reboot')
leave_during_guard=true
confirm()
assert(calls[#calls]=='machine.shutdown','an action was sent after leaving during the status check')
close()
language='en'
event('service_tools')
assert(current().attrs.title=='Maintenance')
for _,name in ipairs({'display','nozzle','cold_pull','macros','console','power'}) do route(name);close() end
close()

local function idle()
 return {print_stats={state='standby'},extruder={target=0},heater_bed={target=0}}
end
local occupied={
 printing={print_stats={state='printing'}},
 paused={print_stats={state='paused'}},
 recovering={ad5x_resume={recovery={stage='nozzle',filename='fixture.gcode'}}},
 ifs={ifs={busy=true,operation='load'}},
 hotend={extruder={target=220}},
 bed={heater_bed={target=60}},
}
local function check_blocked(event_name,arg,writes)
 for label,changes in pairs(occupied) do
  state=idle()
  for key,value in pairs(changes) do state[key]=value end
  event(event_name,arg)
  assert(not confirmation,label..': opened with the printer occupied')
  state=idle()
  event(event_name,arg)
  for key,value in pairs(changes) do state[key]=value end
  local sent=#writes
  confirm()
  assert(#writes==sent,label..': sent after the printer became occupied')
 end
 state=idle()
 local sent=#writes
 event(event_name,arg)
 connected=false
 confirm()
 connected=true
 assert(#writes==sent,'Sent after losing the printer connection')
end

for _,lang in ipairs({'pt','en'}) do
 language=lang
 state=idle()
 event('service_tools')
 route('nozzle')
 local sent=#commands
 event('service_nozzle_apply')
 assert(not confirmation and #commands==sent,'Applying the active diameter must do nothing')
 choice:set(3)
 event('service_nozzle_apply')
 assert(confirmation.attrs.title==T('service_nozzle') and confirmation.attrs.primary_variant=='danger')
 assert(confirmation.attrs.message==T('service_nozzle_prompt',lang=='pt' and '0,60 mm' or '0.60 mm'))
 cancel()
 event('confirm_action','accept')
 assert(#commands==sent,'A dismissed nozzle confirmation must not save')
 check_blocked('service_nozzle_apply',nil,commands)

 event('service_nozzle_apply')
 nozzle['local']=true
 confirm()
 assert(#commands==sent,'The current local override must win')
 nozzle['local']=false
 event('service_nozzle_apply')
 nozzle.size=.25
 confirm()
 assert(#commands==sent,'A stale current diameter must not be overwritten')
 nozzle.size=.4

 command_ok=false
 event('service_nozzle_apply')
 confirm()
 assert(#commands==sent+1 and current().name=='brasa__service_nozzle','Keep the selector open if Klipper refuses')
 command_ok=true
 event('service_nozzle_apply')
 confirm()
 event('confirm_action','accept')
 assert(#commands==sent+2 and commands[#commands]=='SET_NOZZLE_SIZE SIZE=0.60')
 assert(current().name=='brasa__service_tools')

 route('power')
 local requests=#calls
 event('service_power','shutdown')
 assert(confirmation.attrs.title==T('service_shutdown') and confirmation.attrs.primary_variant=='danger')
 assert(confirmation.attrs.message==T('service_shutdown_prompt'))
 cancel()
 assert(#calls==requests)
 check_blocked('service_power','shutdown',calls)

 shutdown_ok=false
 event('service_power','shutdown')
 confirm()
 assert(#calls==requests+1 and calls[#calls]=='machine.shutdown')
 assert(toast[1]==T('system_failed') and toast[2]=='warning')
 assert(current().name=='brasa__service_power')
 shutdown_ok=true
 event('service_power','shutdown')
 confirm()
 event('confirm_action','accept')
 assert(#calls==requests+2 and calls[#calls]=='machine.shutdown')
 assert(toast[1]==T('system_requested') and toast[2]=='info')
 close()
 close()
end
print('PASS: maintenance navigation, PT/EN nozzle and shutdown confirmations, blocking states, failures and retry')
