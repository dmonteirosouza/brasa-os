local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local pt,en=require('locales.pt'),require('locales.en')
local events,prefs,timers={},{language='pt'},{}
local view,toast,opened_wifi
local current_theme='dark'
local printer_name='AD5X 2'
local rename
local network={wifi=true,ssid='Test Wi-Fi'}
local function flush()
 while #timers>0 do table.remove(timers,1)() end
end
helix={
 settings={get=function(key)return prefs[key] end,set=function(key,value)prefs[key]=value end},
 timer={after=function(_,callback)timers[#timers+1]=callback end},
 ui={
  on=function(name,callback)events[name]=callback end,
  overlay=function(name,attrs)
   assert(name=='brasa__setup' and not view)
   assert(attrs.name==nil,'The host reserves name for the XML object ID')
   for key,value in pairs(attrs) do
    assert(key=='on_close' or type(value)=='string','Native overlay option must be a string')
   end
   view=attrs
   return {close=function()view=nil;attrs.on_close()end}
  end,
  toast=function(message)toast=message end,
 },
}
local function create()
 return require('setup')(function(key)
  return assert((prefs.language=='pt' and pt or en)[key],key)
 end,function()return current_theme end,function(mode)
  assert(prefs.setup_step=='wifi','Save Wi-Fi step before a theme reload')
  current_theme=mode
 end,function()return network end,function(callback)
  opened_wifi=callback
  return true
 end,function()end,{get=function()return printer_name end,edit=function(saved)rename=saved end})
end
local resume=create()
resume()
assert(not view,'An existing installation starts from More')
prefs.setup_step='language'
resume()
assert(view.heading==pt.setup_language_heading and view.hide_later=='true')
assert(view.back_icon=='clock' and view.action_icon=='chevron_right')
events.setup_choice('right');flush()
assert(view.heading==en.setup_language_heading and prefs.language=='en')
events.setup_next();flush()
assert(view.theme_status==en.setup_current and view.language_icon=='check_circle')
events.setup_choice('left');flush()
assert(prefs.setup_theme=='light' and current_theme=='dark' and view.left_mark=='check_circle')
events.setup_later()
assert(not view and prefs.setup_step=='theme')
create()()
assert(view.heading==en.setup_theme_heading and view.left_mark=='check_circle')
events.setup_next();flush()
assert(current_theme=='light' and view.left_detail=='Test Wi-Fi' and not opened_wifi)
assert(view.back_icon=='chevron_left' and view.action_icon=='chevron_right')
events.setup_back();flush()
assert(view.heading==en.setup_theme_heading)
events.setup_next();flush()
events.setup_choice('right');flush()
assert(not view and prefs.setup_step=='wifi' and opened_wifi)
network={ethernet=true}
opened_wifi();flush()
assert(view.heading==en.setup_wifi_heading and view.left_detail==en.ethernet)
events.setup_next();flush()
assert(view.heading==en.setup_name_heading and view.left_detail=='AD5X 2' and view.hide_right=='true')
assert(prefs.setup_step=='name' and view.action_icon=='check_circle')
events.setup_choice('left')
printer_name='AD5X Studio';rename();flush()
assert(view.left_detail=='AD5X Studio')
events.setup_later()
create()()
assert(view.heading==en.setup_name_heading and view.left_detail=='AD5X Studio')
events.setup_next()
assert(not view and prefs.setup_step=='done' and toast==en.setup_finished)
create()()
assert(not view,'A completed setup stays closed after restarting')
events.setup_open();flush()
assert(view.heading==en.setup_language_heading and prefs.language=='en')
events.setup_next();flush()
network={}
events.setup_next();flush()
assert(view.left_detail==en.network_offline and view.left_mark=='alert_circle' and view.note==en.setup_wifi_offline_note)
events.setup_next();flush()
events.setup_next()
assert(prefs.setup_step=='done','Setup can finish with no Wi-Fi')
print('PASS: bilingual setup, draft persistence, theme reload, Wi-Fi return and offline finish')
