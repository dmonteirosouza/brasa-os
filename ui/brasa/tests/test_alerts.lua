local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local handlers,labels,seen,overlays={},{},{},{}
local rendered={}
local locale=require('locales.pt')
local function T(key,...)
 return string.format(assert(locale[key],'Missing alert translation: '..key),...)
end
local online,klippy=true,'ready'
local journal_available=true
local remote_view={name='screen',service='iframe',enabled=true,stream_url='/screen/',
                   snapshot_url='/screen/?action=snapshot'}
local camera={name='Chamber/Bed',service='mjpegstreamer-adaptive',enabled=true,
              stream_url='/webcam/stream',snapshot_url='/webcam/snapshot'}
local secondary_camera={name='Camera 2',enabled=true,stream_url='/webcam2/stream'}
local disabled_camera={name='Disabled',enabled=false,snapshot_url='/webcam/snapshot'}
local webcam_reply={webcams={remote_view}}
local info_reply={components={'database','webcam'},failed_components={}}
local timelapse_reply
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
  text=function(_,_,_,text)labels[#labels+1]=text end,
  commit=function()rendered[#rendered+1]=table.concat(labels,'\n')end}
end
helix.timer.every=function()end
helix.printer.get=function(key)
 if key=='connected' then return online elseif key=='klippy_state' then return klippy end
end
local query_count=0
helix.moonraker.query=function(objects)
 query_count=query_count+1
 assert(objects['filament_switch_sensor toolhead'])
 return {result={status={ifs={connected=true,loaded_channels={1,3}},
  extruder={temperature=31.5},heater_bed={temperature=30},
  ['filament_switch_sensor toolhead']={enabled=true,filament_detected=false}}}}
end
helix.moonraker.call=function(method,params)
 assert(online,'Do not call Moonraker while offline')
 if method=='server.webcams.list' then return webcam_reply and {result=webcam_reply} end
 if method=='server.info' then return info_reply and {result=info_reply} end
 if method=='machine.timelapse.get_settings' then
  assert(timelapse_reply~=false,'Do not query settings when the plugin is inactive')
  return timelapse_reply
 end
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
for index,event in ipairs({'Falha de temperatura','Falta de filamento detectada',
                            'Klipper voltou a responder','Impressão concluída'}) do
 if index>1 then
  handlers.alerts_item(tostring(index))
  assert(last().attrs.event==event and last().attrs.state=='Lido')
  assert(seen[index]==historical[index].id)
  close()
 end
end
handlers.alerts_page('next')
handlers.alerts_item('1')
assert(last().attrs.event=='Problema no IFS' and last().attrs.context:find('Slot 2',1,true))
close()
handlers.alerts_diagnostics()
assert(last().attrs.ifs_value=='2 slots com filamento')
assert(last().attrs.klipper_value=='Pronto')
assert(last().attrs.sensor_value=='Sem filamento no sensor')
assert(last().attrs.heaters_value:find('31.5 °C',1,true))
assert(last().attrs.camera_value=='Nenhuma câmera configurada')
assert(last().attrs.timelapse_value=='Plugin inativo')
close()
handlers.alerts_page('previous')
online=false;handlers.alerts_refresh()
assert(has('Conexão interrompida') and has('últimos avisos') and has('Falha de temperatura'))
handlers.alerts_item('1')
assert(last().attrs.state=='Ativo' and last().attrs.guide:find('Moonraker',1,true))
close()
handlers.alerts_diagnostics()
assert(query_count==1 and last().attrs.sensor_value=='Sem leitura')
assert(last().attrs.camera_value=='Sem leitura' and last().attrs.timelapse_value=='Sem leitura')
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
assert(has(locale.alerts_empty_detail))
status={ifs={connected=true,busy=true,operation='swap',phase='feeding'}}
handlers.alerts_refresh();assert(has('Live · 0 active'),'A normal swap should not trigger a fault')
status={ifs={connected=false}}
handlers.alerts_refresh();assert(has('Live · 1 active'),'IFS link loss raises a live incident')
historical={{id='ifs-fault',time=1760000000,code='ifs',slot=4}}
status={ifs={connected=true,error='IFS: load channel 4 faulted',error_channel=4}}
handlers.alerts_refresh();assert(has('Live · 1 active'),'A feeder fault is active even when the IFS is online')
local raw='IFS: load channel 3: filament did not reach the toolhead'
status={ifs={connected=true,error=raw,error_channel=3},print_stats={state='error',message=raw}}
for _,lang in ipairs({'en','pt'}) do
 locale=require('locales.'..lang)
 handlers.alerts_refresh()
 assert(has(locale.alerts_live_one) and has(locale.alert_ifs_load))
 handlers.alerts_item('1')
 assert(last().attrs.context:find('Slot 3',1,true) and last().attrs.guide==locale.alert_ifs_load_guide)
 assert(last().attrs.event~=raw)
 close()
end
locale=require('locales.en')
status={ifs={connected=true,error='',busy=false}}
handlers.alerts_refresh();assert(has('Live · 0 active') and has(locale.alert_ifs),'Recovery clears the live incident and keeps its journal entry')
close()
historical={}
for _,lang in ipairs({'pt','en'}) do
 locale=require('locales.'..lang)
 journal_available=true
 rendered={}
 require('alerts')(T,function()return status end,function()return 'Test Wi-Fi','192.0.2.1' end)
 handlers.alerts()
 assert(rendered[1]:find(locale.alerts_loading,1,true))
 assert(rendered[1]:find(locale.state_wait_detail,1,true))
 assert(has(locale.alerts_empty) and has(locale.alerts_empty_detail))
 assert(not has(T('alerts_page',1,1)))
 journal_available=false
 handlers.alerts_refresh()
 assert(has(locale.alerts_unavailable) and has(locale.history_unavailable_detail))
 assert(not has(locale.alerts_empty),'A failed refresh after an empty history must report the failure')
 close()
end
local function accessories(webcams,info,timelapse,expected_camera,expected_timelapse,count)
 webcam_reply,info_reply,timelapse_reply=webcams,info,timelapse
 handlers.alerts_diagnostics()
 local attrs=last().attrs
 assert(attrs.camera_label==T('alerts_camera_label') and attrs.timelapse_label==T('alerts_timelapse_label'))
 assert(attrs.camera_value==T(expected_camera,count),attrs.camera_value)
 assert(attrs.timelapse_value==T(expected_timelapse),attrs.timelapse_value)
 close()
end
for _,lang in ipairs({'pt','en'}) do
 locale=require('locales.'..lang)
 local inactive={components={'webcam'}}
 local active={components={'webcam','timelapse'}}
 local failed={components={'webcam'},failed_components={'timelapse'}}
 accessories({webcams={remote_view}},inactive,false,'alerts_camera_none','alerts_timelapse_inactive')
 accessories({webcams={remote_view,disabled_camera}},failed,false,'alerts_camera_disabled','alerts_timelapse_failed')
 accessories({webcams={remote_view}},active,{enabled=true},'alerts_camera_none','alerts_timelapse_no_camera')
 accessories({webcams={remote_view,camera}},active,{enabled=false},'alerts_camera_one','alerts_timelapse_disabled')
 accessories({webcams={remote_view,camera,secondary_camera}},active,
             {result={enabled=true,camera=camera.name}},'alerts_camera_many','alerts_timelapse_enabled',2)
 accessories({webcams={remote_view,camera}},active,
             {enabled=true,camera=remote_view.name},'alerts_camera_one','alerts_timelapse_select')
 accessories({webcams={camera}},active,{enabled=true,camera=camera.name,
             snapshoturl='http://printer.lan/screen/?action=snapshot'},'alerts_camera_one','alerts_timelapse_select')
 accessories({webcams={secondary_camera}},active,
             {enabled=true,camera=secondary_camera.name},'alerts_camera_one','alerts_timelapse_select')
 accessories({webcams={camera}},active,nil,'alerts_camera_one','alerts_no_reading')
 accessories(nil,nil,nil,'alerts_no_reading','alerts_no_reading')
end
print('PASS: alert history, read persistence, live state, diagnostics, guidance and offline display')
