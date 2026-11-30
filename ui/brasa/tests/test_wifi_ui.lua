local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,requests={},{}
local timer,editor,auto_hide
local list={
 {ssid='Connected example',active=true,security='wpa-psk',signal=80},
 {ssid='Private example',active=false,security='wpa-psk',signal=70},
 {ssid='Saved example',saved=true,active=false,security='wpa-psk',signal=50},
}
local surfaces,drawn={},{}
local status={networks=list,operation='idle',result='scanned'}
local signal_bars={}
helix={
 canvas=function(name)return {
  clear=function()drawn[name]={};if name=='wifi' then signal_bars={} end end,
  rect=function(_,x,_y,w,_h,style)
   assert(not style.opa or style.opa>=0 and style.opa<=100, 'Canvas opacity is a percentage')
   if x>=17 and x<=38 and w==4 then signal_bars[#signal_bars+1]=style.opa end
  end,
  text=function(_,_,_,value)drawn[name][value]=true end,line=function()end,commit=function()end,
 }end,
 ui={on=function(name,f)events[name]=f end,toast=function()end,overlay=function(name,args)
      surfaces[name]=args;return {close=args.on_close}
     end,
     text_width=function(s)return #s*8 end,edit_text=function(args)editor=args end},
 timer={every=function(_,f)timer=f;return {cancel=function()end}end,
        after=function(delay,f)
         assert(delay==12000);auto_hide=f;return {cancel=function()auto_hide=nil end}
        end},
 moonraker={call=function(method,params)
  requests[#requests+1]={method,params}
  if method=='server.brasa_wifi.status' then return status end
  return {result='started'}
 end},
}
local pt=require('locales.pt')
require('wifi')(function(k,...)return select('#',...)>0 and pt[k]:format(...) or pt[k]end)
events.wifi()
assert(requests[1][1]=='server.brasa_wifi.list' and not requests[1][2].rescan)
timer()
assert(table.concat(signal_bars,',')=='100,100,100,100,100,100,100,35,100,100,35,35')
events.wifi_select('1')
assert(not editor and #requests==2)
events.wifi_select('2')
for _,key in ipairs({11,12,13,14,15,16,17,18}) do events.wifi_key(tostring(key)) end
assert(drawn.wifi_password['••••••••'] and not drawn.wifi_password.qwertyui)
events.wifi_keyboard_action('eye')
assert(drawn.wifi_password.qwertyui)
auto_hide()
assert(drawn.wifi_password['••••••••'] and not drawn.wifi_password.qwertyui)
events.wifi_keyboard_action('system')
assert(editor.password and editor.value=='qwertyui' and not editor.validate(('x'):rep(65)))
assert(#requests==2,'Typing and revealing must never send credentials')
events.wifi_keyboard_action('connect')
assert(requests[3][1]=='server.brasa_wifi.join' and requests[3][2].ssid=='Private example')
assert(requests[3][2].password=='qwertyui' and next(drawn.wifi_password)==nil)
status={networks=list,operation='join',target={ssid='Private example',security='wpa-psk'},phase='address'}
timer()
assert(drawn.wifi[pt.wifi_address] and drawn.wifi[pt.wifi_joining])
events.wifi_select('3')
assert(#requests==4,'Do not send a second join while obtaining an address')
status={networks=list,operation='idle',result='connected'}
timer()
events.wifi_select('3')
assert(requests[6][1]=='server.brasa_wifi.join' and requests[6][2].ssid=='Saved example')
assert(requests[6][2].password==nil,'Reuse the saved profile without sending a password')
surfaces.brasa__wifi.on_close()
print('PASS: saved profiles, progress, password reveal, automatic mask and draft cleanup')
