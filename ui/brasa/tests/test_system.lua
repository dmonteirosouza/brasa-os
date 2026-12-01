-- Restart controls recheck the printer. Emergency stop takes its own RPC path.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,calls={},{}
local online, print_busy = true, false
local klippy, denied = 'ready', false
local view, services, pending, notice, timer
local status={print_stats={state='standby'},extruder={target=0},heater_bed={target=0},ad5x_setup={state='idle'}}
helix={
 printer={get=function(key)return key=='klippy_state' and klippy or key=='connected' and online end},
 timer={after=function(_,fn)
  timer=fn
  return {cancel=function()timer=nil end}
 end},
 ui={
  on=function(key,handler)events[key]=handler end,
  toast=function(message)notice=message end,
  overlay=function(name,attrs)
   if name=='brasa__system' then view=attrs else services=attrs end
   return {close=function()
    attrs.on_close()
    if name=='brasa__system' then view=nil else services=nil end
   end}
  end,
 },
 moonraker={call=function(method,params)
  if method=='machine.kiln_os.info' then
   return {result={os_version='v1.0.1',kernel='6.6.18',features={'boot_recovery'}}}
  elseif method=='machine.system_info' then
   return {result={system_info={available_services={'helixscreen','klipper','moonraker'}}}}
  elseif method=='server.info' then
   return {result={klippy_state=klippy}}
  end
  calls[#calls+1]={method,params}
  if not denied then return {result='ok'} end
 end},
}
local T=require('locales.en')
local controller=require('system')(function(key)return assert(T[key],key) end,function()return online and klippy=='ready' end,
 function()return status end,function()return print_busy end,function(_,_,opts)pending=opts.on_confirm end,function()end)

events.system()
assert(view.firmware=='v1.0.1' and view.kernel=='6.6.18')
events.system_services()
assert(services.klipper_detail==T.system_klipper_detail and services.firmware==T.system_firmware_restart)
events.system_action('restart')
assert(pending and #calls==0,'Opening the confirmation must not restart anything')
print_busy=true
pending()
assert(#calls==0 and notice==T.system_busy,'A print started during confirmation must block restart')
print_busy=false
events.system_action('restart')
pending()
assert(calls[1][1]=='machine.services.restart' and calls[1][2].service=='helixscreen')
status.ad5x_setup.pending_save=true
pending=nil
events.system_action('klipper')
assert(not pending and #calls==1,'Preserve unsaved calibration before restarting Klipper')
status.ad5x_setup.pending_save=false
events.system_action('klipper')
status.virtual_sdcard={is_active=true}
pending()
assert(#calls==1,'A virtual SD job must block a restart even before print_stats updates')
status.virtual_sdcard.is_active=false
events.system_action('klipper')
pending()
assert(calls[2][2].service=='klipper' and controller.connection_label()=='system_klipper_wait')
klippy='disconnected'
assert(controller.connection_label()=='system_klipper_wait')
klippy='ready'
assert(controller.connection_label()==nil and timer==nil and notice==T.system_restart_ready)
events.system_action('moonraker')
pending()
assert(calls[3][2].service=='moonraker')
timer()
assert(controller.connection_label()==nil and notice==T.system_restart_timeout)
status.heater_bed.target=60
pending=nil
events.system_action('recovery')
assert(not pending and #calls==3,'Heating must block recovery')
status.heater_bed.target=0
events.system_action('recovery')
pending()
assert(calls[4][1]=='machine.kiln_os.boot_recovery' and not next(calls[4][2]))
klippy='shutdown'
events.system_action('firmware')
pending()
assert(calls[5][1]=='printer.firmware_restart','Allow explicit recovery from a confirmed firmware shutdown')
klippy='startup'
assert(controller.connection_label()=='system_klipper_wait')
klippy='error'
assert(controller.connection_label()==nil,'A fault after startup must remain visible')
events.system_action('firmware')
denied=true
pending()
assert(not controller.connection_label() and notice==T.system_failed)
denied=false
klippy='ready'
print_busy=true
status.extruder.target=220
events.system_emergency()
assert(#calls==6,'Opening the stop confirmation must not stop the printer')
pending()
assert(calls[7][1]=='printer.emergency_stop' and calls[7][2]==nil and notice==T.system_stop_sent)
events.system_emergency()
online=false
pending()
assert(#calls==7 and notice==T.system_stop_offline)
online=true
print_busy=false
status.extruder.target=0
events.system_action('recovery')
controller.close()
pending()
assert(#calls==7,'Closing System invalidates a pending request')
online=false
events.system()
assert(view.firmware==T.no_data)
events.system_services()
events.system_action('restart')
assert(view and notice==T.system_unavailable and #calls==7)
print('PASS: restart confirmations, live restrictions, reconnection, and out-of-band emergency stop')
