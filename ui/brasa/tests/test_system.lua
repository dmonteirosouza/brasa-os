-- Checking releases is opt-in. Restart operations require a fresh idle check.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,calls,refreshes,installs,timers={},{},{},{},{}
local online,print_busy,update_busy,refresh_failed=true,false,false,false
local view,pending,notice,details,options,during_refresh,install_refusal
local update={is_valid=true,remote_url='https://github.com/dmonteirosouza/brasa-os',version='v1.0.1',
              remote_version='?',warnings={}}
local status={print_stats={state='standby'},extruder={target=0},heater_bed={target=0},ad5x_setup={state='idle'}}
helix={
 printer={get=function()return online end},
 timer={after=function(_,callback)timers[#timers+1]=callback end},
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
   return {result={system_info={available_services={'helixscreen','klipper','moonraker'}}}}
  elseif method=='machine.update.status' then
   return {result={version_info={['Brasa OS']=update},busy=update_busy}}
  elseif method=='machine.update.refresh' then
   refreshes[#refreshes+1]=params
   if during_refresh then during_refresh() end
   if refresh_failed then return nil,'Connection lost' end
   return {result={version_info={['Brasa OS']=update},busy=update_busy}}
  elseif method=='machine.kiln_os.install_update' then
   installs[#installs+1]=params
   if install_refusal then return nil,'['..install_refusal..'] Request refused' end
   update.panel_update={state='downloading',version=params.version}
   return {result=update.panel_update}
  end
  calls[#calls+1]={method,params}
  return {result='ok'}
 end},
}
local lang=arg[1] or 'en'
local T=require('locales.'..lang)
local close=require('system')(function(key,...)return assert(T[key],key):format(...) end,function()return online end,
 function()return status end,function()return print_busy end,function(_,message,opts)
  details,pending,options=message,opts.on_confirm,opts
 end)

events.system()
assert(view.firmware==T.system_updates_installed:format('v1.0.1') and view.kernel=='6.6.18')
events.system_updates()
assert(pending and options.confirm_text==T.system_updates_check and #refreshes==0)
assert(details:find(T.system_updates_empty,1,true))
update.remote_version='v1.0.2'
update.update_available=true
pending()
assert(#refreshes==1 and refreshes[1].name=='Brasa OS')
assert(not pending and options.confirm_text==T.close and notice==T.system_updates_checking)
assert(details:find(T.system_updates_available:format('v1.0.2'),1,true))
update.remote_version='v1.0.0'
update.update_available=false
events.system_updates()
assert(details:find(T.system_updates_current,1,true))
update.remote_version='v1.0.2'
update.update_available=nil -- The older Moonraker image exposes the published version alone.
events.system_updates()
assert(details:find(T.system_updates_published:format('v1.0.2'),1,true))
update.warnings={'Update check failed'}
events.system_updates()
assert(details:find(T.system_updates_unavailable,1,true) and pending)
assert(not details:find(T.system_updates_empty,1,true))
refresh_failed=true
pending()
assert(#refreshes==2 and not pending and details:find(T.system_updates_unavailable,1,true))
refresh_failed=false
update.warnings={}
update_busy=true
events.system_updates()
assert(not pending and details:find(T.system_updates_busy,1,true) and #refreshes==2)
update_busy=false
events.system_updates()
print_busy=true
pending()
assert(#refreshes==2 and notice==T.system_updates_busy)
events.system_updates()
assert(not pending and details:find(T.system_updates_busy,1,true))
print_busy=false
events.system_updates()
local discarded_check=pending
close()
events.system()
discarded_check()
assert(#refreshes==2,'A confirmation belongs to the original System overlay')
events.system_updates()
during_refresh=function()
 close()
 events.system()
 events.system_updates()
end
local previous_details=details
pending()
assert(#refreshes==3 and details==previous_details,'Discard results after leaving System')
during_refresh=nil
update.remote_url='https://example.invalid/another-firmware'
events.system_updates()
assert(not pending and details:find(T.system_updates_unavailable,1,true) and #calls==0)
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
assert(view.firmware==T.system_updates_installed:format(T.no_data))
events.system_updates()
assert(not pending and details:find(T.system_updates_unavailable,1,true) and #refreshes==3)
events.system_action('restart')
assert(view and notice==T.system_unavailable and #calls==2)
close()
online=true
events.system()
events.system_action('klipper')
status.virtual_sdcard={is_active=true}
pending()
assert(#calls==2 and notice==T.system_busy,'An active virtual SD job blocks a service restart')
status.virtual_sdcard.is_active=false
for _,service in ipairs({'klipper','moonraker'}) do
 events.system_action(service)
 pending()
 assert(calls[#calls][1]=='machine.services.restart' and calls[#calls][2].service==service)
end
assert(#calls==4)

update.remote_url='https://github.com/dmonteirosouza/brasa-os'
update.channel='stable'
update.remote_version='v1.0.2'
update.update_available=true
update.panel_update={state='idle'}
events.system_updates()
assert(options.confirm_text==T.system_updates_review and options.alternate_text==T.system_updates_check)
options.on_alternate()
assert(#refreshes==4 and #installs==0 and pending,'Checking a release must never install it')
pending()
assert(options.severity=='warning' and options.confirm_text==T.system_updates_install)
assert(details:find('v1.0.2',1,true) and #installs==0,'Review must name the version before sending anything')
local dismissed_install=pending
close()
events.system()
dismissed_install()
assert(#installs==0,'Closing System discards the old install confirmation')

events.system_updates()
pending()
print_busy=true
pending()
assert(#installs==0 and notice==T.system_busy,'Recheck print state after confirmation')
events.system_updates()
assert(not pending and details:find(T.system_updates_busy,1,true))
print_busy=false
events.system_updates()
pending()
status.ad5x_resume={interrupted={checkpoint='9-1'}}
pending()
assert(#installs==0 and notice==T.system_updates_resume,'Protect the saved print')
status.ad5x_resume=nil

events.system_updates()
pending()
install_refusal='update_changed'
update.remote_version='v1.0.3'
pending()
assert(#installs==1 and installs[1].version=='v1.0.2' and installs[1].channel=='stable')
assert(#timers==0 and notice==T.system_updates_changed,'Show a stale confirmation as refused')
install_refusal=nil
events.system_updates()
pending()
pending()
assert(#installs==2 and installs[2].version=='v1.0.3')
assert(#timers==1 and notice==T.system_updates_downloading:format('v1.0.3'))
events.system_updates()
assert(not pending and details:find(T.system_updates_downloading:format('v1.0.3'),1,true))
update.panel_update.state='staging'
table.remove(timers,1)()
assert(#timers==1)
events.system_updates()
assert(not pending and details:find(T.system_updates_staging:format('v1.0.3'),1,true))
update.panel_update.state='failed'
update.panel_update.reason='download_failed'
table.remove(timers,1)()
assert(#timers==0 and notice==T.system_updates_download_failed)
events.system_updates()
assert(pending and details:find(T.system_updates_download_failed,1,true),'Retry remains explicit')
pending()
pending()
update.panel_update.state='rebooting'
table.remove(timers,1)()
assert(#installs==3 and #timers==0 and notice==T.system_updates_rebooting)
events.system_updates()
assert(not pending and details:find(T.system_updates_rebooting,1,true))

local dialog,confirmed,alternate
helix.ui.dialog=function(_,attrs)
 dialog=attrs
 return {is_open=function()return true end,close=function()attrs.on_close('plugin')end}
end
local confirm=require('confirmation')(function(key)return assert(T[key],key) end)
local actions={on_confirm=function()confirmed=true end,on_alternate=function()alternate=true end,
               alternate_text=T.system_updates_check}
assert(confirm('Fixture','Fixture',actions))
assert(dialog.alternate==T.system_updates_check and dialog.hide_alternate=='false')
events.confirm_action('cancel')
assert(not confirmed and not alternate)
assert(confirm('Fixture','Fixture',actions))
events.confirm_action('alternate')
assert(alternate and not confirmed)
assert(confirm('Fixture','Fixture',actions))
events.confirm_action('accept')
assert(confirmed)
print('PASS ('..lang..'): firmware checks, confirmation and install status, busy and offline guards')
