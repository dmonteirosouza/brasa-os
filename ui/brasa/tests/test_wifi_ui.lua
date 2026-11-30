local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,requests={},{}
local timer,editor
local list={
 {ssid='Connected example',active=true,security='wpa-psk',signal=80},
 {ssid='Private example',active=false,security='wpa-psk',signal=70},
}
local surface
local signal_bars={}
helix={
 canvas=function()return {
  clear=function()signal_bars={} end,
  rect=function(_,x,_y,w,_h,style)
   assert(not style.opa or style.opa>=0 and style.opa<=100, 'Canvas opacity is a percentage')
   if x>=17 and x<=38 and w==4 then signal_bars[#signal_bars+1]=style.opa end
  end,
  text=function()end,line=function()end,commit=function()end,
 }end,
 ui={on=function(name,f)events[name]=f end,toast=function()end,overlay=function(_,args)surface=args;return {}end,
     text_width=function(s)return #s*8 end,edit_text=function(args)editor=args end},
 timer={every=function(_,f)timer=f;return {cancel=function()end}end},
 moonraker={call=function(method,params)
  requests[#requests+1]={method,params}
  if method=='server.brasa_wifi.status' then return {networks=list,operation='idle',result='scanned'} end
  return {result='started'}
 end},
}
local pt=require('locales.pt')
require('wifi')(function(k,...)return select('#',...)>0 and pt[k]:format(...) or pt[k]end)
events.wifi()
assert(requests[1][1]=='server.brasa_wifi.list' and not requests[1][2].rescan)
timer()
assert(table.concat(signal_bars,',')=='100,100,100,100,100,100,100,35')
events.wifi_select('1')
assert(not editor and #requests==2)
events.wifi_select('2')
assert(editor.password and not editor.validate('short') and editor.validate('synthetic-password'))
assert(#requests==2,'Opening the editor must not change networks')
editor.on_accept('synthetic-password')
assert(requests[3][1]=='server.brasa_wifi.join' and requests[3][2].ssid=='Private example')
surface.on_close()
print('PASS: cached list, current network guard and masked credential entry')
