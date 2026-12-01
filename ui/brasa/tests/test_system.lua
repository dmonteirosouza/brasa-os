-- The panel must not invoke either restart operation without a fresh idle check.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,calls={},{}
local online, print_busy = true, false
local view, pending, notice
local status={print_stats={state='standby'},extruder={target=0},heater_bed={target=0},ad5x_setup={state='idle'}}
helix={
 printer={get=function()return online end},
 ui={
  on=function(key,handler)events[key]=handler end,
  toast=function(message)notice=message end,
  overlay=function(_,attrs)
   view=attrs
   return {close=function()attrs.on_close();view=nil end}
  end,
 },
 moonraker={call=function(method,params)
  if method=='machine.kiln_os.info' then
   return {result={os_version='v1.0.1',kernel='6.6.18',features={'boot_recovery'}}}
  elseif method=='machine.system_info' then
   return {result={system_info={available_services={'helixscreen'}}}}
  end
  calls[#calls+1]={method,params}
  return {result='ok'}
 end},
}
local T=require('locales.en')
local close=require('system')(function(key)return assert(T[key],key) end,function()return online end,
 function()return status end,function()return print_busy end,function(_,_,opts)pending=opts.on_confirm end)

events.system()
assert(view.firmware=='v1.0.1' and view.kernel=='6.6.18')
events.system_action('restart')
assert(pending and #calls==0,'Opening the confirmation must not restart anything')
print_busy=true
pending()
assert(#calls==0 and notice==T.system_busy,'A print started during confirmation must block restart')
print_busy=false
events.system_action('restart')
pending()
assert(calls[1][1]=='machine.services.restart' and calls[1][2].service=='helixscreen')
status.heater_bed.target=60
pending=nil
events.system_action('recovery')
assert(not pending and #calls==1,'Heating must block recovery')
status.heater_bed.target=0
events.system_action('recovery')
pending()
assert(calls[2][1]=='machine.kiln_os.boot_recovery' and not next(calls[2][2]))
events.system_action('recovery')
close()
pending()
assert(#calls==2,'Closing System invalidates a pending request')
online=false
events.system()
assert(view.firmware==T.no_data)
events.system_action('restart')
assert(view and notice==T.system_unavailable and #calls==2)
print('PASS: system readings, confirmation, fresh print and heater guards, offline navigation')
