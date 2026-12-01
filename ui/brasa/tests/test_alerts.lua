local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local handlers,labels,seen,overlays={},{},{},{}
local locale=require('locales.pt')
local function T(key,...)
 return string.format(assert(locale[key],'Missing alert translation: '..key),...)
end
local online,klippy=true,'ready'
local journal_available=true
local status={ifs={connected=true},print_stats={state='standby'}}
local historical={
 {id='heater1',time=1760000000,code='heater',component='nozzle'},
 {id='runout2',time=1760000000,code='runout'},
 {id='state3',time=1760000000,code='reconnected'},
 {id='finished4',time=1760000000,code='finished'},
 {id='ifs5',time=1760000000,code='ifs',slot=2},
}
local function has(text)
 for _,label in ipairs(labels) do if label:find(text,1,true) then return true end end
end
local function last()
 return overlays[#overlays]
end
local function close()
 local overlay=table.remove(overlays)
 overlay.attrs.on_close()
end
helix={ui={},moonraker={},printer={},timer={}}
helix.ui.on=function(key,fn)handlers[key]=fn end
helix.ui.text_width=function(s)return #s*6 end
helix.ui.overlay=function(component,attrs)
 overlays[#overlays+1]={component=component,attrs=attrs}
 return {is_open=function()return true end}
end
helix.canvas=function()
 return {clear=function()labels={}end,rect=function()end,circle=function()end,line=function()end,
  text=function(_,_,_,text)labels[#labels+1]=text end,commit=function()end}
end
helix.timer.every=function()end
helix.printer.get=function(key)
 if key=='connected' then return online elseif key=='klippy_state' then return klippy end
end
local query_count=0
local diagnosed_ifs={connected=true,loaded_channels={1,3}}
helix.moonraker.query=function(objects)
 query_count=query_count+1
 assert(objects['filament_switch_sensor toolhead'])
 return {result={status={ifs=diagnosed_ifs,
  extruder={temperature=31.5},heater_bed={temperature=30},
  ['filament_switch_sensor toolhead']={enabled=true,filament_detected=false}}}}
end
helix.moonraker.call=function(method,params)
 assert(online,'Do not call Moonraker while offline')
 assert(params.namespace=='brasa-ui')
 if method=='server.database.get_item' then
  if params.key=='alerts' then return {result={value={available=journal_available,events=historical}}} end
  assert(params.key=='alerts_seen')
  return {result={value=seen}}
 end
 assert(method=='server.database.post_item' and params.key=='alerts_seen')
 seen=params.value
 return {}
end
helix.gcode=function()error('Alerts and diagnostics must never send G-code')end
require('alerts')(T,function()return status end,function()return 'Test Wi-Fi','192.0.2.1' end)
handlers.alerts()
assert(last().component=='brasa__alerts' and has('Falha de temperatura') and has('Novo'))
assert(has('Klipper voltou a responder'))
handlers.alerts_item('1')
assert(last().attrs.event=='Falha de temperatura')
assert(last().attrs.context:find('Bico',1,true) and last().attrs.guide:find('esfriarem',1,true))
assert(seen[1]=='heater1' and last().attrs.state=='Lido')
close()
assert(has('Lido'))
handlers.alerts_page('next')
handlers.alerts_item('1')
assert(last().attrs.event=='Problema no IFS' and last().attrs.context:find('Slot 2',1,true))
close()
handlers.alerts_diagnostics()
assert(last().attrs.ifs_value=='2 slots com filamento')
assert(last().attrs.klipper_value=='Pronto')
assert(last().attrs.sensor_value=='Sem filamento no sensor')
assert(last().attrs.heaters_value:find('31.5 °C',1,true))
close()
handlers.alerts_page('previous')
online=false;handlers.alerts_refresh()
assert(has('Conexão interrompida') and has('últimos avisos') and has('Falha de temperatura'))
handlers.alerts_item('1')
assert(last().attrs.state=='Ativo' and last().attrs.guide:find('Moonraker',1,true))
close()
handlers.alerts_diagnostics()
assert(query_count==1 and last().attrs.sensor_value=='Sem leitura')
close()
close()
online=true;locale=require('locales.en')
status={ifs={connected=true,error='Slot 4: filament runout',error_channel=4},print_stats={state='paused'}}
handlers.alerts()
assert(has('Filament runout detected') and has('Print paused'))
handlers.alerts_item('1')
assert(last().attrs.state=='Active' and last().attrs.context:find('Slot 4',1,true))
assert(last().attrs.guide:find('compatible material',1,true))
close()
klippy='shutdown';handlers.alerts_refresh()
assert(has('Klipper stopped') and has('Live · 1 active'))
close()
klippy='ready';historical={};status={};handlers.alerts()
assert(has('No alerts have been recorded.'))
status.ifs={connected=true,error='load channel 2: filament did not reach the toolhead',error_channel=2}
handlers.alerts_refresh()
handlers.alerts_item('1')
assert(last().attrs.event=='Filament did not reach the toolhead')
assert(last().attrs.context:find('Slot 2',1,true) and last().attrs.context:find('Loading',1,true))
close()
locale=require('locales.pt')
status.ifs={connected=true,error='unload channel 4: filament still in the toolhead',error_channel=4}
historical={{id='ifs-load',time=1760000000,code='ifs_load',slot=2}}
handlers.alerts_refresh()
handlers.alerts_item('1')
assert(last().attrs.event=='Filamento ficou no cabeçote')
assert(last().attrs.context:find('Slot 4',1,true) and last().attrs.context:find('Recolhimento',1,true))
close()
handlers.alerts_item('2')
assert(last().attrs.event=='Filamento não chegou ao cabeçote' and last().attrs.state=='Lido')
close()
status.ifs={connected=false,error='unload channel 4: filament still in the toolhead',error_channel=4}
diagnosed_ifs={connected=false}
handlers.alerts_refresh()
handlers.alerts_item('1')
assert(last().attrs.event=='IFS sem comunicação' and not last().attrs.context:find('Slot',1,true))
close()
handlers.alerts_diagnostics()
assert(last().attrs.ifs_value=='IFS sem comunicação')
close()
status.ifs={connected=true,loaded_channels={1,2,3,4}}
handlers.alerts_refresh()
assert(has('Em tempo real · 0 ativos') and not has('IFS sem comunicação'))
assert(has('Filamento não chegou ao cabeçote'),'Recovery must preserve historical alerts')
status.ifs={connected=true,error='load channel 2 timed out (state 7, stall 0)',error_channel=2}
handlers.alerts_refresh()
handlers.alerts_item('1')
assert(last().attrs.event=='Problema no IFS')
close()
status={};historical={};locale=require('locales.en')
close()
journal_available=false
require('alerts')(T,function()return status end,function()return 'Test Wi-Fi','192.0.2.1' end)
handlers.alerts()
assert(has('History is unavailable. Tap Refresh.'))
print('PASS: alert history, read persistence, live state, diagnostics, guidance and offline display')
