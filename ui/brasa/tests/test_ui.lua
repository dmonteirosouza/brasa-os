-- Behavioral tests at the Helix/Moonraker boundary, using actual controller/modules.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local subjects,handlers,watches,timers,commands,rpcs,toasts={},{},{},{},{},{},{}
local connected,klippy=false,'ready'
local settings={language='pt',setup_step='done'};local change_handlers={}
local snapshot={print_stats={state='complete',filename='test.gcode',info={current_layer=10,total_layer=10},print_duration=120},ifs={connected=true,busy=false,channel=2,loaded_channels={1,2,3,4}},ifs_materials={slots={['1']={type='PLA',color='#000000',temp=220},['2']={type='PETG',color='#FFFFFF',temp=255},['3']={type='PLA',color='#AA7733',temp=220},['4']={type='PLA',color='#FFFFFF',temp=220}}},thermal_fan={enabled=true,active=false,requested_speed=.9,applied_speed=.45,reason='temperature_low'},extruder={temperature=35.2,target=0},heater_bed={temperature=29,target=0},virtual_sdcard={progress=1},['heater_fan heat_fan']={speed=0},['fan_generic pcb_fan']={speed=1},['fan_generic fanM106']={speed=.45},display_status={}}
local deliver,dialog,dialog_closing,edit,edit_text,last_overlay,last_handle
local delay_home,show_home
helix={subject={},ui={},printer={},moonraker={},timer={},settings={}}
local function subject(k,v)
 assert(not subjects[k],'Duplicate subject: '..k)
 local s={v=v};function s:get()return self.v end;function s:set(x)self.v=x end;subjects[k]=s;return s
end
local painted={}
local ring_commits=0
helix.canvas=function(name)
 return {circle=function()end,arc=function()end,clear=function()painted[name]={} end,
  text=function(_,x,y,value)
   local labels=painted[name] or {}; painted[name]=labels; labels[#labels+1]=value
  end,rect=function()end,line=function()end,polyline=function()end,commit=function()
   if name=='fan_ring' then ring_commits=ring_commits+1 end
  end}
end
helix.subject.int=subject;helix.subject.string=subject
helix.ui.on=function(k,f)handlers[k]=f end
helix.ui.toast=function(text)toasts[#toasts+1]=text end
helix.ui.text_width=function(text,font)return assert(utf8.len(text))*(font=='xs' and 6 or 8)end
helix.ui.overlay=function(component,attrs)
 last_overlay={component,attrs}
 local open=true
 local handle={is_open=function()return open end,close=function()
  if not open then return end
  open=false
  if attrs and attrs.on_close then attrs.on_close() end
 end}
 last_handle=handle
 if attrs and attrs.on_open then
  if delay_home and component=='brasa__screen' then show_home=attrs.on_open else attrs.on_open() end
 end
 return handle
end
helix.ui.dialog=function(component,attrs)
 assert(component=='brasa__confirmation' and not dialog)
 dialog,dialog_closing=attrs,false
 return {is_open=function()return not dialog_closing end,close=function()dialog_closing=true end}
end
local function finish_dialog(reason)
 local closed=dialog
 dialog=nil
 closed.on_close(reason)
end
helix.ui.edit_number=function(opts)edit=opts.on_accept end
helix.ui.edit_text=function(options)
 assert(options.title=='Nome da impressora','Free-form IFS editor forbidden')
 edit_text=options
end
helix.printer.get=function(k)if k=='connected'then return connected elseif k=='klippy_state'then return klippy end end
helix.printer.watch=function(k,f)watches[k]=f end
helix.settings.get=function(k)return settings[k]end
helix.settings.set=function(k,v)settings[k]=v;if change_handlers[k] then change_handlers[k](v)end end
helix.settings.on_change=function(k,f)change_handlers[k]=f end
helix.moonraker.query=function()
 local response={}
 for name,fields in pairs(snapshot) do response[name]=fields end
 return {result={status=response}}
end
helix.moonraker.subscribe=function(objects,f)
 local count=0
 for _ in pairs(objects) do count=count+1 end
 assert(count<=16,'Native printer object subscription quota exceeded')
 deliver=f
end
local heartbeat=100
local job_thumbnail,thumbnail_heartbeat
helix.moonraker.call=function(m,p)
 rpcs[#rpcs+1]={m,p}
 if m=='machine.system_info' then return {result={system_info={network={wlan0={ip_addresses={{family='ipv4',address='192.0.2.2',is_link_local=false}}}}}}} end
 if m=='server.database.post_item' and p.key=='job_thumbnail_request' then
  job_thumbnail=p.value
  return {}
 end
 if m=='server.database.get_item' and p.key=='job_thumbnail' then
  local name=job_thumbnail.files[1]
  if thumbnail_heartbeat then
   return {result={value={id=job_thumbnail.id,pending=true,heartbeat=thumbnail_heartbeat}}}
  end
  return {result={value={id=job_thumbnail.id,images={[name]=name=='test.gcode' and 'brasa-thumb-fedc.png' or 'brasa-thumb-abcd.png'}}}}
 end
 if m=='server.database.get_item' then return {result={value={ssid='Test Wi-Fi',connected=true,updated_at=heartbeat}}} end
 if m=='server.files.metadata' and p.filename=='conectores.gcode' then return {result={estimated_time=9407}} end
 if m=='server.files.metadata' and p.filename=='toolpath.gcode' then return {result={}} end
 if m=='server.files.metadata' and p.filename=='placas/Peça de teste.gcode' then
  return {result={thumbnails={{width=32,height=25,relative_path='.thumbs/small.png'},
   {width=140,height=110,relative_path='.thumbs/Peça de teste.png'},
   {width=200,height=200,relative_path='../outside.png'}}}}
 end
 if m=='server.files.metadata' then return {result={}} end
 return {}
end
helix.gcode=function(s)commands[#commands+1]=s;return true end
helix.timer.every=function(ms,f)timers[#timers+1]={ms,f};return {cancel=function()end}end
helix.timer.after=function(ms,f)
 if ms==1 then f() else
  local handle=helix.timer.every(ms,f)
  timers[#timers].once=true
  return handle
 end
end
assert(loadfile(root..'/main.lua'))()
assert(#commands==0 and #rpcs==0,'Startup/render must not operate printer')
assert(ring_commits==0,'The fan canvas must wait for the fans page')
assert(subjects.state_text:get()=='Conectando à impressora')
assert(subjects.stage:get()=='Aguardando o Klipper')
local function run_startup_timer(delay)
 for _,timer in ipairs(timers) do
  if timer[1]==delay then timer[2]();return end
 end
 error('Missing startup timer: '..delay)
end
run_startup_timer(150)
assert(last_overlay[1]=='brasa__screen','Home must open while waiting for Klipper')
last_handle:close()
local pending_startup_home=timers[#timers][2]
last_overlay=nil
handlers.boot('wizard')
pending_startup_home()
run_startup_timer(4000)
assert(last_overlay==nil,'Startup must leave the native wizard in front')
handlers.boot('ready')
assert(last_overlay[1]=='brasa__screen','The host must be able to show Brasa before the first refresh')
handlers.close()
last_overlay=nil
handlers.boot('ready')
assert(last_overlay==nil,'Startup must respect a deliberate return to native menus')
handlers.open()
assert(last_overlay[1]=='brasa__screen','Brasa must remain accessible from native menus')
local home=last_handle
handlers.preferences();handlers.rename_printer()
assert(edit_text.value=='AD5X' and not edit_text.validate('   ') and not edit_text.validate(('a'):rep(33)))
assert(not edit_text.validate('line\nbreak') and edit_text.validate('  AD5X Produção  '))
edit_text.on_accept('  AD5X Produção  ')
assert(settings.printer_display_name=='AD5X Produção' and subjects.printer_name:get()=='AD5X Produção')
last_handle:close()
run_startup_timer(8000)
assert(subjects.state_text:get()=='Sem conexão com Klipper')
assert(subjects.stage:get()=='Abra Avisos para detalhes')
connected=true
watches.connected()
connected=false
watches.connected()
home:close()
last_overlay=nil
assert(timers[#timers][1]==50,'Host dismissal must schedule Home restoration')
timers[#timers][2]()
assert(last_overlay[1]=='brasa__screen' and subjects.ifs_locked:get()==1,'Home stays accessible with controls locked while offline')
home=last_handle
connected=true
watches.connected()
assert(last_handle==home,'Reconnection must not duplicate Home')
home:close()
local pending_recovery=timers[#timers][2]
handlers.close()
last_overlay=nil
pending_recovery()
assert(last_overlay==nil,'Explicit printer menus cancel a queued Home restoration')
handlers.open()
local count=0;for _ in pairs(subjects)do count=count+1 end;assert(count<=128,'Native subject quota exceeded')
deliver(snapshot,true)
assert(subjects.material2:get()=='PETG' and subjects.color3:get()==0xAA7733)
assert(subjects.page_label6:get()=='No bico: slot 2')
deliver({ifs={loaded_channels={1,2,3}}},false)
assert(subjects.empty_slot4:get()==1 and subjects.material4:get()=='Vazio' and subjects.color4:get()==0x85959D)
assert(subjects.empty_slot2:get()==0 and subjects.color2:get()==0xFFFFFF,'A white spool must look occupied')
deliver({ifs={connected=false,loaded_channels={}}},false)
assert(subjects.empty_slot4:get()==0 and subjects.material4:get()=='--','A missing IFS must not report an empty slot')
deliver(snapshot,true)
assert(subjects.empty_slot4:get()==0 and subjects.color4:get()==0xFFFFFF,'Reinsertion must restore the configured color')
deliver({ifs_materials={slots={['2']={type='PETG',color='#FFFFFF'}}}},false)
assert(subjects.material1:get()=='Sem tipo' and subjects.slot_state1:get()=='Disponível')
deliver(snapshot,true)
assert(subjects.fan_applied:get()=='45%' and subjects.fan_requested:get()=='Solicitado: 90%')
assert(ring_commits==0,'Live updates must not redraw a hidden fan canvas')
handlers.page('2')
assert(ring_commits==1,'Opening Fans must draw the current speed')
handlers.page('0')
handlers.select('3');assert(#commands==0,'Selection must not move filament')
snapshot.print_stats.state='printing';deliver({print_stats={state='printing'}},false)
handlers.load();assert(dialog==nil and #commands==0,'Printing must lock loading')
snapshot.print_stats.state='complete';snapshot.ifs.busy=true;handlers.eject();assert(dialog==nil and #commands==0)
snapshot.ifs.busy=false;handlers.load();assert(dialog and dialog.cancel=='Cancelar','Loading needs localized confirmation')
handlers.eject();assert(dialog.primary=='Carregar','A duplicate request must keep the original action')
handlers.confirm_action('cancel')
finish_dialog('plugin')
assert(#commands==0,'Cancel must not move filament')
handlers.load();finish_dialog('user')
assert(#commands==0,'Dismissing must not move filament')
handlers.load()
snapshot.print_stats.state='printing';handlers.confirm_action('accept');finish_dialog('plugin')
assert(#commands==0,'Print-start race must refuse load')
snapshot.print_stats.state='complete';handlers.load()
handlers.confirm_action('accept')
handlers.confirm_action('accept')
assert(#commands==0,'Close the dialog before moving filament')
finish_dialog('plugin')
assert(#commands==1 and commands[1]=='IFS_LOAD SLOT=3 HOME=1')
handlers.fan_press();subjects.fan_draft:set(95);handlers.fan_change()
assert(#commands==1 and subjects.fan_draft_text:get()=='95%','Dragging should only update the draft')
handlers.fan_release()
assert(commands[2]=='SET_FAN_SPEED FAN=fanM106 SPEED=0.950')
handlers.fan_release();assert(#commands==2,'A duplicate release must not send again')
handlers.edit();assert(last_overlay[1]=='brasa__edit' and last_overlay[2].materials:find('PETG'))
subjects.material_choice:set(999);handlers.edit_save();assert(#commands==2,'Invalid dropdown index refused')
handlers.edit();handlers.palette()
assert(last_overlay[1]=='brasa__palette' and last_overlay[2].red=='Vermelho')
for index,color in ipairs(require('model').colors) do
 handlers.choose_color(tostring(index-1))
 assert(subjects.edit_color_value:get()==tonumber(color[2],16))
end
handlers.choose_color('16')
assert(subjects.has_custom_color:get()==1 and subjects.edit_color_value:get()==0xAA7733)
handlers.choose_color('2')
assert(subjects.edit_color_value:get()==0xFF0000 and #commands==2,'Color selection is a draft')
subjects.material_choice:set(1);subjects.temp_choice:set(10);handlers.material_changed()
assert(subjects.temp_choice:get()==0,'Changing material must restore automatic temperature')
handlers.edit_save()
assert(commands[3]=='IFS_SET_MATERIAL SLOT=3 TYPE=PETG COLOR=FF0000 TEMP=""','Selection must map to bounded values only')
local function material_poll()
 for _,timer in ipairs(timers) do
  if timer[1]==1000 and not timer.once then timer[2]() end
 end
end
snapshot.ifs.operation='prefeed';snapshot.ifs.busy=true
deliver(snapshot,true)
assert(subjects.ifs_locked:get()==2)
handlers.edit();assert(last_overlay[1]=='brasa__edit' and last_overlay[2].slot=='Slot 3')
handlers.select('1');assert(subjects.selected_slot:get()==3,'A background tap cannot change the slot in the editor')
handlers.choose_color('2');handlers.edit_save()
assert(#commands==3 and toasts[#toasts]=='As alterações do slot 3 serão salvas após a operação.')
handlers.edit();assert(subjects.edit_color_value:get()==0xFF0000,'Reopening should preserve the queued color')
last_handle:close()
material_poll();assert(#commands==3,'Queued material must wait for IFS')
snapshot.ifs.operation='';snapshot.ifs.busy=false
snapshot.print_stats.state='printing';deliver(snapshot,true)
assert(subjects.ifs_locked:get()==2)
material_poll();material_poll()
assert(table.remove(commands)=='IFS_SET_MATERIAL SLOT=3 COLOR=FF0000' and #commands==3,
       'Save the queued material as soon as the IFS is free, during printing')
for _,state in ipairs({'printing','paused'}) do
 snapshot.print_stats.state=state
 snapshot.display_status={message=state=='printing' and 'Heating' or ''}
 deliver(snapshot,true)
 assert(subjects.manual_locked:get()==1 and subjects.ifs_locked:get()==2)
 handlers.load();handlers.eject();assert(not dialog and #commands==3)
 handlers.edit();assert(last_overlay[1]=='brasa__edit')
 handlers.choose_color('2');handlers.edit_save()
 assert(table.remove(commands)=='IFS_SET_MATERIAL SLOT=3 COLOR=FF0000' and #commands==3)
end
snapshot.print_stats.state='printing';snapshot.display_status={}
for _,activity in ipairs({{operation='swap',busy=true},{refill_status={blocked='active'}}}) do
 snapshot.ifs={connected=true,busy=activity.busy,operation=activity.operation,refill_status=activity.refill_status}
 deliver(snapshot,true)
 handlers.edit();assert(last_overlay[1]=='brasa__edit' and subjects.ifs_locked:get()==2)
 handlers.choose_color('2');handlers.edit_save();material_poll()
 assert(#commands==3,'Keep the changes queued during an IFS transfer')
 snapshot.ifs={connected=true,busy=false,channel=2,loaded_channels={1,2,3,4}}
 deliver(snapshot,true);material_poll()
 assert(table.remove(commands)=='IFS_SET_MATERIAL SLOT=3 COLOR=FF0000' and #commands==3)
end
snapshot.ifs.connected=false;deliver(snapshot,true)
local before_offline_edit=last_overlay
handlers.edit();assert(last_overlay==before_offline_edit and subjects.ifs_locked:get()==1)
snapshot.ifs.connected=true;deliver(snapshot,true)
local send_material=helix.gcode
helix.gcode=function()return false,'Command refused' end
handlers.edit();handlers.choose_color('2');handlers.edit_save();material_poll()
assert(#commands==3 and toasts[#toasts]=='O comando falhou. Confira os Avisos do Brasa.')
helix.gcode=send_material
handlers.edit();assert(subjects.edit_color_value:get()==0xFF0000,'A failed write keeps the draft for retry')
handlers.edit_save()
assert(table.remove(commands)=='IFS_SET_MATERIAL SLOT=3 COLOR=FF0000' and #commands==3)
helix.gcode=function(line)
 commands[#commands+1]=line
 return coroutine.yield()
end
handlers.edit();handlers.choose_color('2')
local saving=coroutine.create(handlers.edit_save)
assert(coroutine.resume(saving) and coroutine.status(saving)=='suspended')
handlers.edit();handlers.edit_save();material_poll()
assert(#commands==4 and toasts[#toasts]=='Salvando alterações do slot 3…')
assert(coroutine.resume(saving,true) and coroutine.status(saving)=='dead')
last_handle:close();helix.gcode=send_material
assert(table.remove(commands)=='IFS_SET_MATERIAL SLOT=3 COLOR=FF0000' and #commands==3)
snapshot.print_stats.state='complete';deliver(snapshot,true)
handlers.language();subjects.preference_choice:set(1);handlers.language_save()
assert(settings.language=='en' and subjects.t_home:get()=='Home')
assert(subjects.job_action:get()=='Reprint' and subjects.page_label6:get()=='In nozzle: slot 2')
handlers.cancel()
assert(not dialog and subjects.can_stop:get()==0,'Completed jobs cannot be stopped')
snapshot.print_stats.state='printing';deliver(snapshot,true)
snapshot.ifs.operation='swap';snapshot.ifs.busy=true;deliver(snapshot,true)
handlers.edit();assert(last_overlay[2].title=='Edit IFS filament')
handlers.choose_color('2');handlers.edit_save()
assert(toasts[#toasts]=='Slot 3 changes will be saved after the operation.' and #commands==3)
snapshot.ifs.operation='';snapshot.ifs.busy=false;deliver(snapshot,true);material_poll()
assert(table.remove(commands)=='IFS_SET_MATERIAL SLOT=3 COLOR=FF0000' and #commands==3)
handlers.cancel()
assert(dialog.cancel=='Keep printing' and dialog.primary=='Stop print' and dialog.primary_variant=='danger')
handlers.confirm_action('cancel');finish_dialog('plugin')
assert(#commands==3)
snapshot.print_stats.state='complete';deliver(snapshot,true)
handlers.about()
assert(dialog.primary=='Close' and dialog.hide_cancel=='true')
handlers.confirm_action('accept');finish_dialog('plugin')
subjects.preference_choice:set(0);handlers.language_save();assert(subjects.t_home:get()=='Inicial')
for _,timer in ipairs(timers)do if timer[1]==50 then timer[2]()end end
local function run_latest_timer(delay)
 for i=#timers,1,-1 do
  if timers[i][1]==delay then timers[i][2]();return end
 end
 error('Missing timer: '..delay)
end
run_latest_timer(1000)
assert(job_thumbnail.files[1]=='test.gcode')
assert(subjects.thumbnail:get()=='A:/data/ad5x/printer_data/gcodes/.thumbs/brasa-thumb-fedc.png' and subjects.has_thumbnail:get()==1)
snapshot.print_stats.filename='toolpath.gcode';deliver(snapshot,true)
assert(subjects.has_thumbnail:get()==0)
run_latest_timer(50)
assert(job_thumbnail.files[1]=='toolpath.gcode')
for tick=1,130 do
 thumbnail_heartbeat=math.floor(tick/5)*5
 run_latest_timer(1000)
end
assert(subjects.has_thumbnail:get()==0,'Wait for the slow renderer without consuming the request')
thumbnail_heartbeat=nil
run_latest_timer(1000)
assert(subjects.thumbnail:get():match('/%.thumbs/brasa%-thumb%-abcd%.png$') and subjects.has_thumbnail:get()==1)
snapshot.print_stats.filename='placas/Peça de teste.gcode';deliver(snapshot,true)
assert(subjects.has_thumbnail:get()==0)
run_latest_timer(50)
assert(subjects.has_thumbnail:get()==1 and job_thumbnail.files[1]=='toolpath.gcode')
assert(subjects.thumbnail:get()=='A:/data/ad5x/printer_data/gcodes/placas/.thumbs/Peça de teste.png')
snapshot.print_stats.filename='test.gcode';deliver(snapshot,true)
run_latest_timer(50)
-- Preparation messages are actual firmware reports, not a simulated sequence.
snapshot.print_stats.state='printing';snapshot.print_stats.info.current_layer=0
snapshot.print_stats.print_duration=180;snapshot.virtual_sdcard.progress=.01
snapshot.display_status={message='Homing'};deliver(snapshot,true);assert(subjects.stage:get()=='Referenciando eixos')
assert(subjects.job_action:get()=='Em preparo' and subjects.job_disabled:get()==1)
assert(subjects.job_time:get()=='Decorridos 3 min' and subjects.job_remaining:get()=='Estimando tempo restante…','Preparation must not extrapolate from setup time')
local function cancel_requests()
 local count=0
 for _,rpc in ipairs(rpcs) do if rpc[1]=='printer.print.cancel' then count=count+1 end end
 return count
end
handlers.cancel();handlers.confirm_action('cancel');finish_dialog('plugin')
assert(cancel_requests()==0,'Keep printing must not call the cancel endpoint')
handlers.cancel()
snapshot.print_stats.filename='replacement.gcode'
handlers.confirm_action('accept');finish_dialog('plugin')
assert(cancel_requests()==0,'A confirmation must not cancel a different file')
snapshot.print_stats.filename='test.gcode';deliver(snapshot,true)
handlers.cancel();handlers.confirm_action('accept');finish_dialog('plugin')
assert(cancel_requests()==1 and #commands==3,'Use the cancel endpoint even during preparation')
deliver({display_status={message='Bed mesh: print area'}},false);assert(subjects.stage:get()=='Nivelando mesa')
assert(painted.print_timeline[1]=='Concluída' and painted.print_timeline[2]=='Referenciar eixos')
assert(painted.print_timeline[3]=='A fazer','Never mark unobserved heating steps done')
snapshot.print_stats.info.current_layer=1;deliver({display_status={},print_stats={info={current_layer=1,total_layer=10}}},false)
assert(subjects.stage:get()=='Imprimindo camadas','Null M117 must clear previous phase')
deliver({ifs={busy=true,operation='swap',target_channel=4}},false)
assert(subjects.stage:get()=='Trocando para o slot 4')
assert(subjects.job_action:get()=='Aguarde' and subjects.job_disabled:get()==1)
deliver({ifs={busy=false,operation='',target_channel=0}},false)
assert(subjects.job_action:get()=='Pausar' and subjects.job_disabled:get()==0)

deliver({print_stats={print_duration=225,info={current_layer=3,total_layer=10}},virtual_sdcard={progress=.12}},false)
assert(subjects.job_time:get()=='Decorridos 3 min · Camada 3/10' and subjects.job_remaining:get()=='Restam ~6 min',
       'A measured ETA must preserve elapsed time and layer information')
deliver({print_stats={state='printing',filename='conectores.gcode',print_duration=480,total_duration=1082,
         info={current_layer=0,total_layer=15}},display_status={message='Heating bed and nozzle'},
         virtual_sdcard={progress=.01}},false)
assert(subjects.job_remaining:get()=='Estimando tempo restante…','A new file must not inherit the previous ETA')
run_latest_timer(50)
assert(subjects.job_remaining:get()=='Fatiador: ~2 h 37 min',
       'Show the slicer estimate during preparation')
deliver({display_status={},print_stats={info={current_layer=1,total_layer=15}},virtual_sdcard={progress=.04}},false)
assert(subjects.job_remaining:get()=='Restam ~2 h 31 min' and subjects.job_time:get()=='Decorridos 18 min · Camada 1/15',
       'The slicer estimate and live progress must be available from the first layer')
deliver({print_stats={state='paused',total_duration=1200}},false)
assert(subjects.job_remaining:get()=='Restam ~2 h 31 min','Paused time must not consume the estimate')
deliver({print_stats={state='complete'}},false)
assert(subjects.job_remaining:get()=='','Completed jobs have no remaining time')
local network_timer;for _,timer in ipairs(timers)do if timer[1]==10000 then network_timer=timer[2]end end
network_timer();assert(subjects.network:get()=='Test Wi-Fi')
network_timer();network_timer();network_timer();assert(subjects.network:get()=='SSID indisponível','Stale bridge heartbeat must not masquerade as current SSID')
heartbeat=101;network_timer();assert(subjects.network:get()=='Test Wi-Fi')
handlers.network()
assert(last_overlay[1]=='brasa__network' and subjects.network_ip:get()=='192.0.2.2')
connected=false;watches.connected();assert(subjects.nozzle:get()=='--°C' and subjects.ifs_locked:get()==1 and subjects.has_thumbnail:get()==0)
assert(subjects.network_ip:get()=='--')
handlers.fan_press();subjects.fan_draft:set(5);handlers.fan_release();assert(#commands==3,'Disconnected commands refused')
connected=true;klippy='shutdown';watches.klippy_state();assert(subjects.job_disabled:get()==1)
klippy='ready';deliver({},true);assert(subjects.material2:get()=='--','Snapshot replacement must clear missing material')
local model=require('model')
local previews=require('previews')
assert(not previews.path('../brasa-thumb-abcd.png','thumb'))
assert(not previews.path('/private/brasa-thumb-abcd.png','thumb'))
assert(not previews.path('brasa-layer-abcd.png','thumb'))
assert(not previews.path('brasa-thumb-'..string.rep('a',1100)..'.png','thumb'))
local en,pt=require('locales.en'),require('locales.pt')
for k,v in pairs(en)do
 assert(pt[k], 'Missing Portuguese key '..k)
 local function formats(s)local f={};for x in s:gmatch('%%[ds]')do f[#f+1]=x end;return table.concat(f)end
 assert(formats(v)==formats(pt[k]),'Format placeholders differ: '..k)
end
for k in pairs(pt)do assert(en[k],'Missing English key '..k)end
snapshot.ad5x_sound={speaker=true,enabled=true,volume=70}
local original_gcode=helix.gcode
helix.gcode=function(line)
 local enabled=line:match('^SOUND_SETUP ENABLE=([01])$')
 local volume=line:match('^SOUND_SETUP VOLUME=(%d+)$')
 if enabled then snapshot.ad5x_sound.enabled=enabled=='1' end
 if volume then snapshot.ad5x_sound.volume=tonumber(volume) end
 return original_gcode(line)
end
handlers.preferences()
assert(last_overlay[1]=='brasa__preferences' and last_overlay[2].sounds=='Sons')
handlers.sounds()
local function refresh_sounds()assert(timers[#timers][1]==150);timers[#timers][2]()end
assert(last_overlay[1]=='brasa__sounds' and subjects.setting_toggle:get()==1)
assert(subjects.preference_choice:get()==70)
handlers.sound_volume_press();subjects.preference_choice:set(999);handlers.sound_volume_release()
assert(#commands==3 and subjects.preference_choice:get()==70,'Reject invalid volume values')
handlers.sound_volume_press();subjects.preference_choice:set(73)
assert(#commands==3,'Dragging the slider must not write settings')
handlers.sound_volume_abort();handlers.sound_volume_release()
assert(#commands==3 and subjects.preference_choice:get()==70,'A cancelled drag must restore the saved value')
handlers.sound_volume_press();subjects.preference_choice:set(73);handlers.sound_volume_release()
assert(commands[4]=='SOUND_SETUP VOLUME=73' and subjects.preference_choice:get()==73)
handlers.sound_volume_press();handlers.sound_volume_release()
assert(#commands==4,'A volume that is already saved must not write again')
handlers.sound_toggle();handlers.sound_test()
assert(#commands==5 and commands[5]=='SOUND_SETUP ENABLE=0' and subjects.setting_toggle:get()==0)
handlers.sound_toggle();handlers.sound_test()
assert(commands[6]=='SOUND_SETUP ENABLE=1' and commands[7]=='M300 S880 P180')
snapshot.ad5x_sound.volume=73;last_overlay[2].on_close()
settings.language='en';change_handlers.language('en');handlers.sounds()
assert(last_overlay[2].title=='Sounds' and subjects.setting_toggle:get()==1)
assert(subjects.preference_choice:get()==73)
handlers.sound_volume_press();connected=false;handlers.sound_volume_release();handlers.sound_toggle();handlers.sound_test()
assert(#commands==7 and subjects.setting_toggle:get()==-1,'Disconnected controls must not send commands')
-- An interrupted job reports a saved layer before the SD worker restarts.
connected=true
settings.language='pt';change_handlers.language('pt')
snapshot.print_stats={state='standby',filename='',info={}}
snapshot.virtual_sdcard={progress=0,is_active=false}
local saved={checkpoint='a123-3c',filename='interrompida.gcode',progress=.54,
             print_stats={info={current_layer=3,total_layer=5},total_duration=498}}
snapshot.ad5x_resume={interrupted=saved}
handlers.page('0')
deliver(snapshot,true)
assert(subjects.filename:get()=='interrompida.gcode' and subjects.job_action:get()=='Retomar impressão')
assert(subjects.progress:get()==54 and subjects.job_remaining:get()=='')
assert(subjects.job_time:get()=='Decorridos 8 min 18 s · Camada 3/5' and #commands==7)
local notice=timers[#timers]
assert(notice[1]==250 and not dialog,'The recovery notice must wait for Home to open')
notice[2]()
assert(dialog.title=='Impressão interrompida' and dialog.primary=='Retomar impressão'
       and dialog.cancel=='Mais tarde' and #commands==7)
handlers.confirm_action('cancel');finish_dialog('plugin')
local count=#timers
deliver(snapshot,true)
assert(not dialog and #timers==count and #commands==7,'A deferred notice must not reopen for the same point')
handlers.job();handlers.confirm_action('accept');finish_dialog('app')
handlers.page('1')
assert(not dialog and #commands==7 and subjects.page:get()==1,
       'Host dismissal must drop an unprocessed confirmation and restore navigation')
handlers.page('0')
handlers.job()
assert(dialog.title=='Retomar impressão' and dialog.message:find('interrompida.gcode',1,true)
       and dialog.message:find('o caminho do bico está livre',1,true))
handlers.confirm_action('cancel');finish_dialog('plugin');assert(#commands==7)
handlers.job()
snapshot.ad5x_resume.interrupted={checkpoint='a124-40',filename=saved.filename,print_stats=saved.print_stats}
handlers.confirm_action('accept');finish_dialog('plugin');assert(#commands==7)
snapshot.ad5x_resume.interrupted=saved
snapshot.ad5x_setup={state='waiting_user'}
deliver(snapshot,true)
assert(subjects.job_disabled:get()==1)
handlers.job();assert(not dialog and #commands==7)
snapshot.ad5x_setup=nil
local query=helix.moonraker.query
helix.moonraker.query=function(...)
 helix.moonraker.query=query
 handlers.select_open('3')
 return query(...)
end
handlers.job()
assert(not dialog and subjects.page:get()==1 and #commands==7,
       'A status check must not open confirmation after the operator leaves Home')
handlers.page('0')
settings.language='en';change_handlers.language('en')
handlers.progress()
assert(dialog.title=='Resume print' and dialog.message:find('Layer 3/5',1,true)
       and dialog.message:find('the nozzle path is clear',1,true))
local send_resume=helix.gcode
helix.gcode=function(script)
 assert(subjects.stage:get()=='Starting recovery' and subjects.job_disabled:get()==1)
 return send_resume(script)
end
handlers.confirm_action('accept')
handlers.select_open('3') -- A panel event arrives while the dialog close is queued.
local opened_ifs=subjects.page:get()==1
handlers.confirm_action('accept')
finish_dialog('plugin')
helix.gcode=send_resume
assert(#commands==8 and commands[8]=='RESUME_INTERRUPTED CONFIRM=1 BACKGROUND=1 CHECKPOINT=a123-3c')
-- The accepted RPC and the first refresh can arrive before recovery telemetry.
handlers.page('1')
opened_ifs=opened_ifs or subjects.page:get()==1
handlers.page('0');handlers.job();handlers.progress()
assert(not opened_ifs and not dialog,('Recovery handoff leaked navigation: IFS=%s, repeated prompt=%s')
 :format(tostring(opened_ifs),tostring(dialog~=nil)))
assert(subjects.stage:get()=='Starting recovery' and subjects.job_disabled:get()==1
       and subjects.job_time:get():match('Layer 3/5$') and #commands==8)
local recovery_poll
for _,timer in ipairs(timers)do if timer[1]==1000 then recovery_poll=timer[2];break end end
assert(recovery_poll,'Recovery requires a bounded status refresh')
snapshot.ad5x_resume={}
recovery_poll()
assert(subjects.stage:get()=='Starting recovery' and subjects.job_time:get():match('Layer 3/5$')
       and subjects.progress:get()==54,'Pending firmware response must preserve the saved progress')
handlers.job();assert(not dialog and #commands==8)
settings.language='pt';change_handlers.language('pt')
local recovery={filename=saved.filename,stage='nozzle',steps={'bed','home','nozzle','purge','return','printing'},
                progress=.54,print_stats={info={current_layer=3,total_layer=5},total_duration=480}}
snapshot.ad5x_resume={recovery=recovery}
local recovery_timers=#timers
recovery_poll()
assert(subjects.progress_text:get()=='Retomando' and subjects.progress:get()==54)
assert(subjects.stage:get()=='Reaquecer bico' and subjects.job_phases:get()=='Etapas da retomada')
assert(subjects.job_time:get()=='Decorridos 8 min · Camada 3/5')
assert(subjects.job_disabled:get()==1,'Recovery preparation must keep pause disabled')
for i=recovery_timers+1,#timers do if timers[i][1]==850 then timers[i][2]() end end
assert(last_overlay[1]=='brasa__progress' and subjects.page:get()==0,
       'The first firmware stage must open Brasa progress with Home underneath')
local recovery_view=last_handle
recovery.stage='printing'
snapshot.print_stats={state='printing',filename=saved.filename,info={},total_duration=5}
snapshot.virtual_sdcard={progress=.58,is_active=true}
deliver(snapshot,true);recovery_poll()
assert(subjects.progress_text:get()=='58%' and subjects.stage:get()=='Imprimindo camadas')
assert(subjects.job_time:get():match('Camada 3/5$') and subjects.job_action:get()=='Pausar')
-- Legacy checkpoints have no layer counters. Running recovered jobs still print.
recovery.print_stats={}
deliver(snapshot,true)
assert(subjects.progress_text:get()=='58%' and subjects.job_action:get()=='Pausar')
snapshot.ad5x_resume=nil
snapshot.print_stats.filename='test.gcode';snapshot.print_stats.info={current_layer=0}
deliver(snapshot,true);recovery_poll()
assert(subjects.job_phases:get()=='Etapas da impressão' and subjects.progress_text:get()=='Preparando')
recovery_view:close()
local prior_call=helix.moonraker.call
local request
helix.moonraker.call=function(method,args)
 if method=='server.database.post_item' and args.key=='current_layer_request' then
  request=args.value
  return {}
 elseif method=='server.database.get_item' and args.key=='current_layer' then
  return {result={value={id=request.id,filename='test.gcode',layer=snapshot.print_stats.info.current_layer,
                        total=4,image='brasa-layer-aabb.png'}}}
 end
 return prior_call(method,args)
end
snapshot.print_stats.info.current_layer=2
deliver(snapshot,true)
local before_layer=#timers
handlers.show_current_layer()
assert(last_overlay[1]=='brasa__current_layer' and last_overlay[2].title=='Camada atual')
assert(request.filename=='test.gcode' and subjects.layer_visible:get()==0)
local layer_period,layer_poll=timers[before_layer+1][2],timers[before_layer+2][2]
layer_poll()
assert(subjects.layer_label:get()=='Camada 2/4' and subjects.layer_visible:get()==1)
snapshot.print_stats.info.current_layer=3
deliver(snapshot,true);layer_period()
timers[#timers][2]()
assert(subjects.layer_label:get()=='Camada 3/4' and subjects.layer_image:get():find('brasa-layer-aabb.png',1,true))
last_handle:close()
snapshot.print_stats={state='standby',filename='',info={}}
snapshot.virtual_sdcard={progress=0,is_active=false}
local retry={checkpoint='a124-40',filename='cupom.gcode',progress=.4,print_stats=saved.print_stats}
snapshot.ad5x_resume={interrupted=retry,failed=false}
deliver(snapshot,true)
notice=timers[#timers]
assert(notice[1]==250)
notice[2]()
assert(dialog.title=='Impressão interrompida')
handlers.confirm_action('accept');finish_dialog('plugin')
assert(subjects.stage:get()=='Iniciando retomada' and #commands==9)
local timeout=timers[#timers]
assert(timeout[1]==10000)
snapshot.ad5x_resume={interrupted=retry,failed=true}
recovery_poll()
assert(toasts[#toasts]=='A retomada foi interrompida. Confira a impressora e os avisos antes de tentar novamente.'
       and subjects.job_disabled:get()==0 and not dialog)
timeout[2]()
handlers.job();assert(dialog.title=='Retomar impressão')
handlers.confirm_action('accept');finish_dialog('plugin')
assert(#commands==10)
local next_timeout=timers[#timers]
assert(next_timeout[1]==10000)
timeout[2]()
assert(subjects.job_disabled:get()==1,'A previous attempt timer must not unlock a new request')
next_timeout[2]()
assert(toasts[#toasts]=='A confirmação demorou. Confira o andamento da impressão antes de tentar novamente.'
       and subjects.job_disabled:get()==0 and not dialog and #commands==10)
handlers.page('1')
assert(subjects.page:get()==1,'Navigation must be available again once the request ends')
handlers.page('0');handlers.job()
helix.gcode=function()return nil,'Rejected by firmware' end
handlers.confirm_action('accept');finish_dialog('plugin')
helix.gcode=send_resume
assert(toasts[#toasts]=='O comando falhou. Confira os Avisos do Brasa.' and not dialog and subjects.job_disabled:get()==0
       and #commands==10,'An RPC rejection must restore the manual action without repeating the request')
local endpoint=helix.moonraker.call
helix.moonraker.call=function(method,args)
 if method=='printer.print.cancel' then
  assert(subjects.can_stop:get()==0,'Stop is disabled while the request is in flight')
  handlers.cancel();assert(not dialog)
  snapshot.ad5x_resume={}
 end
 return endpoint(method,args)
end
for i,scenario in ipairs({
 {language='pt',stage='bed',title='Parar impressão?',toast='Retomada da impressão cancelada.'},
 {language='en',stage='nozzle',title='Stop print?',toast='Print recovery cancelled.'},
}) do
 settings.language=scenario.language;change_handlers.language(scenario.language)
 local reheating={filename='cupom.gcode',stage=scenario.stage,steps={'bed','nozzle','printing'},
                 checkpoint='ab12-'..i,progress=.4,print_stats=retry.print_stats}
 snapshot.ad5x_resume={recovery=reheating}
 recovery_poll()
 handlers.print_status()
 local view=last_handle
 assert(last_overlay[1]=='brasa__progress' and subjects.printing:get()==0 and subjects.can_stop:get()==1,
        'Stop must be available during recovery with the SD worker still idle')
 handlers.cancel()
 assert(dialog.title==scenario.title)
 handlers.confirm_action('cancel');finish_dialog('plugin')
 assert(cancel_requests()==i)

 handlers.cancel()
 local other={};for key,value in pairs(reheating)do other[key]=value end
 other.checkpoint='cd34-'..i
 snapshot.ad5x_resume={recovery=other}
 handlers.confirm_action('accept');finish_dialog('plugin')
 assert(cancel_requests()==i,'A stale confirmation cannot stop a different recovery of the same file')

 handlers.cancel()
 helix.moonraker.query=function(objects)
  if objects.ad5x_resume then return nil end
  return query(objects)
 end
 handlers.confirm_action('accept');finish_dialog('plugin')
 helix.moonraker.query=query
 assert(cancel_requests()==i,'Stop requires a fresh view of the confirmed recovery')

 handlers.cancel();handlers.confirm_action('accept');finish_dialog('plugin')
 assert(cancel_requests()==i+1 and #commands==10 and subjects.can_stop:get()==0)
 assert(toasts[#toasts]==scenario.toast and not view:is_open() and not dialog)
end
-- Sidebar shortcuts can leave a nested screen while the new Brasa Home
-- covers the native stack. A second tap during that handoff is ignored.
handlers.page('0')
handlers.more()
local more=last_handle
assert(last_overlay[1]=='brasa__more')
handlers.motion()
local motion=last_handle
assert(last_overlay[1]=='brasa__motion')
handlers.sidebar('ifs')
local arrive_from_motion=timers[#timers]
assert(arrive_from_motion[1]==50 and more:is_open() and motion:is_open())
handlers.sidebar('fans')
delay_home=true
arrive_from_motion[2]()
assert(more:is_open() and motion:is_open(),'Keep the previous sidebar until the replacement is shown')
show_home()
delay_home=false
assert(last_overlay[1]=='brasa__screen' and subjects.page:get()==1)
assert(not more:is_open() and not motion:is_open(),'The old submenu stack must be retired')

handlers.sidebar('files')
assert(last_overlay[1]=='brasa__files')
local library=last_handle
handlers.sidebar('more')
timers[#timers][2]()
assert(not library:is_open() and last_overlay[1]=='brasa__more')
handlers.sidebar('home')
timers[#timers][2]()
assert(last_overlay[1]=='brasa__screen' and subjects.page:get()==0)

handlers.print_status()
local progress=last_handle
assert(last_overlay[1]=='brasa__progress')
handlers.sidebar('fans')
timers[#timers][2]()
assert(not progress:is_open() and last_overlay[1]=='brasa__screen' and subjects.page:get()==2)

-- Manual controls re-check live state even if the editor or confirmation
-- was opened while the printer was idle.
local before_manual=#commands
snapshot.ifs={connected=true,busy=false,loaded_channels={1,2,3,4}}
for _,change in ipairs({
 {print_stats={state='printing'}},
 {print_stats={state='paused'}},
 {virtual_sdcard={is_active=true}},
 {ad5x_resume={recovery={filename='cupom.gcode',stage='bed'}}},
 {ad5x_setup={state='running'}},
 {ad5x_setup={state='waiting_user'}},
 {ifs={connected=true,operation='prefeed'}},
}) do
 snapshot.print_stats={state='standby'}
 snapshot.virtual_sdcard={is_active=false}
 snapshot.ad5x_resume={}
 snapshot.ad5x_setup={state='idle'}
 snapshot.ifs={connected=true,busy=false,loaded_channels={1,2,3,4}}
 deliver(snapshot,true)
 recovery_poll()
 assert(subjects.manual_locked:get()==0 and subjects.ifs_locked:get()==0)
 edit=nil
 handlers.temperature('bed')
 local accept_heat=assert(edit)
 handlers.load()
 assert(dialog)
 for object,value in pairs(change) do snapshot[object]=value end
 deliver(snapshot,true)
 assert(subjects.manual_locked:get()==1 and subjects.ifs_locked:get()==2)
 accept_heat(60)
 handlers.confirm_action('accept');finish_dialog('plugin')
 edit=nil
 handlers.temperature('nozzle');handlers.eject()
 assert(not edit and not dialog and #commands==before_manual)
end
snapshot.ifs={connected=false}
deliver(snapshot,true)
assert(subjects.manual_locked:get()==0 and subjects.ifs_locked:get()==1)
handlers.temperature('bed')
edit(111)
assert(#commands==before_manual)
edit(60)
assert(commands[before_manual+1]=='SET_HEATER_TEMPERATURE HEATER=heater_bed TARGET=60')
local before_heat=#commands
helix.settings.set('language','pt')
snapshot['led chamber_led']={color_data={{0,0,0,0}}}
snapshot.extruder.target=0;snapshot.heater_bed.target=0
deliver(snapshot,true)
handlers.heat_and_light()
assert(last_overlay[1]=='brasa__heat_and_light' and last_overlay[2].title=='Aquecimento e luz')
assert(last_overlay[2].options:find('PETG · 240 / 70 °C',1,true))
assert(subjects.chamber_light:get()==0 and #commands==before_heat)
handlers.chamber_light_toggle()
assert(commands[before_heat+1]=='SET_LED LED=chamber_led WHITE=1')
snapshot['led chamber_led'].color_data={{0,0,0,1}}
deliver(snapshot,true)
assert(subjects.chamber_light:get()==1)
handlers.chamber_light_toggle()
assert(commands[before_heat+2]=='SET_LED LED=chamber_led WHITE=0')
snapshot['led chamber_led']=nil
deliver(snapshot,true)
handlers.chamber_light_toggle()
assert(subjects.chamber_light:get()==-1 and #commands==before_heat+2)
subjects.preference_choice:set(999)
handlers.preheat_start()
assert(not dialog and #commands==before_heat+2)
subjects.preference_choice:set(1)
handlers.preheat_stop()
handlers.preheat_start()
assert(dialog.message=='Aquecer o bico a 240 °C e a mesa a 70 °C para PETG?')
handlers.confirm_action('cancel');finish_dialog('plugin')
assert(#commands==before_heat+2)
handlers.preheat_start()
handlers.confirm_action('accept');finish_dialog('plugin')
assert(commands[before_heat+3]=='SET_HEATER_TEMPERATURE HEATER=heater_bed TARGET=70\nSET_HEATER_TEMPERATURE HEATER=extruder TARGET=240')
snapshot.extruder.target=240;snapshot.heater_bed.target=70
handlers.preheat_stop()
assert(commands[before_heat+4]=='TURN_OFF_HEATERS')
snapshot['led chamber_led']={color_data={{0,0,0,1}}}
for _,busy_state in ipairs({
 {print_stats={state='printing'}},
 {print_stats={state='paused'}},
 {ad5x_resume={recovery={filename='test.gcode',stage='bed'}}},
 {ad5x_setup={state='running'}},
 {ifs={connected=true,busy=true}},
}) do
 snapshot.print_stats={state='standby'}
 snapshot.ad5x_resume={};snapshot.ad5x_setup={state='idle'};snapshot.ifs={connected=true}
 deliver(snapshot,true)
 handlers.preheat_start();assert(dialog)
 for object,value in pairs(busy_state) do snapshot[object]=value end
 -- No subscription refresh here. Confirming must re-read current state.
 handlers.confirm_action('accept');finish_dialog('plugin')
 handlers.preheat_stop();handlers.chamber_light_toggle()
 assert(#commands==before_heat+4 and subjects.chamber_light:get()==1)
end
last_handle:close()
helix.settings.set('language','en')
handlers.heat_and_light()
assert(last_overlay[2].title=='Heat and light' and last_overlay[2].chamber_light=='Chamber light')
connected=false;watches.connected()
handlers.preheat_start();handlers.preheat_stop();handlers.chamber_light_toggle()
assert(not dialog and #commands==before_heat+4 and subjects.chamber_light:get()==-1)
last_handle:close()
local before_refill=#commands
helix.settings.set('language','pt')
connected=true
snapshot.print_stats={state='standby'}
snapshot.ifs={connected=true,loaded_channels={1,2,4},auto_refill=false,refill_match='similar',
              refill_backups={['1']={4},['2']={},['3']={},['4']={1}}}
watches.connected();deliver(snapshot,true)
handlers.refill()
assert(last_overlay[1]=='brasa__refill' and last_overlay[2].title=='Reposição automática')
assert(last_overlay[2].options=='Cor idêntica\nCor semelhante\nQualquer cor')
assert(subjects.setting_toggle:get()==0 and subjects.preference_choice:get()==1)
local spools=table.concat(painted.refill_backups,'|')
assert(spools:find('A1|A4|A2|Sem reserva|A3|Sem filamento|A4|A1',1,true),spools)
handlers.refill_toggle();subjects.preference_choice:set(0)
assert(#commands==before_refill and subjects.setting_toggle:get()==1)
last_handle:close()
handlers.refill()
assert(subjects.setting_toggle:get()==0 and subjects.preference_choice:get()==1,'Closing discards the draft')
handlers.refill_toggle();subjects.preference_choice:set(999);handlers.refill_save()
assert(#commands==before_refill)
subjects.preference_choice:set(0)
for _,busy_status in ipairs({
 {print_stats={state='printing'}},
 {print_stats={state='paused'}},
 {ad5x_resume={recovery={filename='test.gcode',stage='bed'}}},
 {ad5x_setup={state='running'}},
}) do
 for object,value in pairs(busy_status) do snapshot[object]=value end
 handlers.refill_save()
 assert(#commands==before_refill and subjects.ifs_locked:get()==2)
 snapshot.print_stats={state='standby'};snapshot.ad5x_resume={};snapshot.ad5x_setup={state='idle'}
end
snapshot.ifs.busy=true;handlers.refill_save()
assert(#commands==before_refill and subjects.ifs_locked:get()==2)
snapshot.ifs.busy=false
handlers.refill_save()
assert(commands[before_refill+1]=='IFS_AUTO_REFILL ENABLE=1 MATCH=exact' and not last_handle:is_open())

snapshot.ifs.auto_refill=true;snapshot.ifs.refill_match='exact'
deliver(snapshot,true)
helix.settings.set('language','en')
handlers.refill()
assert(last_overlay[2].title=='Automatic refill' and subjects.setting_toggle:get()==1)
assert(last_overlay[2].options=='Exact color\nSimilar color\nAny color')
assert(table.concat(painted.refill_backups,'|'):find('Saved rule: Exact color',1,true))
-- A different client changes the rule while this view only changes enable.
snapshot.ifs.refill_match='any'
handlers.refill_toggle();handlers.refill_save()
assert(commands[before_refill+2]=='IFS_AUTO_REFILL ENABLE=0')
snapshot.ifs.connected=false;deliver(snapshot,true)
handlers.refill();handlers.refill_save()
assert(subjects.setting_toggle:get()==-1 and #commands==before_refill+2)
snapshot.ifs={connected=true,loaded_channels={1,2,4}}
deliver(snapshot,true)
handlers.refill_toggle();handlers.refill_save()
assert(subjects.setting_toggle:get()==-1 and #commands==before_refill+2,'Older IFS firmware exposes no refill control')
last_handle:close()
local before_reserve=#commands
snapshot.print_stats={state='printing',filename='test.gcode',info={current_layer=2}}
snapshot.ifs.refill_preferred={}
snapshot.ifs.refill_choices={['1']={4}}
deliver(snapshot,true)
handlers.select_open('1')
handlers.reserve()
assert(last_overlay[1]=='brasa__reserve' and last_overlay[2].title=='Backup spool for A1')
assert(last_overlay[2].options:find('A4 · ',1,true))
subjects.preference_choice:set(1)
handlers.reserve_save()
assert(table.remove(commands)=='IFS_SET_REFILL_BACKUP SLOT=1 BACKUP=4' and #commands==before_reserve)
helix.settings.set('language','pt')
snapshot.ifs.refill_preferred={['1']=4}
deliver(snapshot,true)
handlers.reserve()
assert(last_overlay[2].title=='Bobina reserva do A1' and subjects.preference_choice:get()==1)
snapshot.ifs.refill_choices={['1']={}}
subjects.preference_choice:set(0)
handlers.reserve_save()
assert(table.remove(commands)=='IFS_SET_REFILL_BACKUP SLOT=1 BACKUP=0' and #commands==before_reserve)
snapshot.print_stats={state='standby'}
local before_soak=#commands
helix.settings.set('language','pt')
snapshot.ad5x_soak={enabled=true,running=false,calibration={
 ['90']={settle=307,settle_corners=405,points=5,stable=true},
 ['60']={settle=65,points=1,stable=true},
 ['80']={settle=186,settle_corners=240,points=5,stable=false},
 ['70']={settle=113},
 ['200']={settle=60}, ['bad']={settle=50}, ['50']={settle=-1},
}}
handlers.more()
assert(last_overlay[2].soak=='Estabilização da mesa')
local soak_menu=last_handle
handlers.bed_soak()
assert(last_overlay[1]=='brasa__bed_soak' and last_overlay[2].title=='Estabilização da mesa')
assert(subjects.setting_toggle:get()==1 and #commands==before_soak)
local function soak_text()return table.concat(painted.bed_soak_profiles,'|') end
assert(soak_text():find('60 °C|1 min 05 s|—|Estável|70 °C|1 min 53 s|—|—|80 °C|3 min 06 s|4 min 00 s|Limite atingido',1,true))
handlers.bed_soak_page('next')
assert(soak_text():find('90 °C|5 min 07 s|6 min 45 s|Estável',1,true))
handlers.bed_soak_page('next')
assert(soak_text():find('2 / 2',1,true) and not soak_text():find('200 °C',1,true))
handlers.bed_soak_page('prev')
assert(soak_text():find('1 / 2',1,true))
local poll_soak=timers[#timers][2]
local original_gcode=helix.gcode
helix.gcode=function(line)
 local enable=line:match('^BED_SOAK_ENABLE ENABLE=([01])$')
 assert(enable,'The stabilization switch must only write the preference')
 snapshot.ad5x_soak.enabled=enable=='1'
 return original_gcode(line)
end
for _,busy_status in ipairs({
 {print_stats={state='printing'}},
 {print_stats={state='paused'}},
 {ad5x_resume={recovery={filename='test.gcode',stage='bed'}}},
 {ad5x_setup={state='running'}},
 {ifs={connected=true,operation='prefeed'}},
}) do
 for object,value in pairs(busy_status) do snapshot[object]=value end
 handlers.bed_soak_toggle()
 assert(subjects.setting_toggle:get()==1 and #commands==before_soak)
 snapshot.print_stats={state='standby'};snapshot.ad5x_resume={};snapshot.ad5x_setup={state='idle'}
 snapshot.ifs={connected=true}
end
snapshot.ad5x_soak={enabled=true,running=true,calibration=snapshot.ad5x_soak.calibration}
handlers.bed_soak_toggle()
assert(subjects.setting_toggle:get()==-2 and #commands==before_soak)
snapshot.ad5x_soak.running=false
poll_soak()
handlers.bed_soak_toggle()
assert(commands[before_soak+1]=='BED_SOAK_ENABLE ENABLE=0' and subjects.setting_toggle:get()==0)
handlers.bed_soak_toggle()
assert(commands[before_soak+2]=='BED_SOAK_ENABLE ENABLE=1' and subjects.setting_toggle:get()==1)
connected=false;watches.connected();poll_soak()
handlers.bed_soak_toggle()
assert(subjects.setting_toggle:get()==-1 and #commands==before_soak+2)
last_handle:close();soak_menu:close()
connected=true
helix.settings.set('language','en')
snapshot.ad5x_soak=nil
handlers.bed_soak();handlers.bed_soak_toggle()
assert(last_overlay[2].title=='Bed stabilization' and subjects.setting_toggle:get()==-1)
assert(soak_text():find('Saved measurements|No data',1,true) and #commands==before_soak+2)
handlers.bed_soak_measure()
assert(last_overlay[1]=='brasa__bed_soak' and toasts[#toasts]:find('does not support',1,true))
helix.settings.set('language','pt')
snapshot.ad5x_setup={state='idle',soak_temperatures={60,70,80,90,100,110}}
snapshot.ad5x_soak={enabled=true,running=false,calibration={}}
snapshot.extruder={temperature=35,target=0};snapshot.heater_bed={temperature=29,target=0}
local before_measurement=#rpcs
handlers.bed_soak_measure()
assert(last_overlay[1]=='brasa__bed_soak_target' and last_overlay[2].options=='60 °C\n70 °C\n80 °C\n90 °C\n100 °C\n110 °C')
subjects.preference_choice:set(999);handlers.bed_soak_start()
assert(not dialog and #rpcs==before_measurement)
subjects.preference_choice:set(2)
snapshot.heater_bed.temperature=40
handlers.bed_soak_start()
assert(not dialog and toasts[#toasts]:find('40 °C',1,true))
snapshot.heater_bed.temperature=29
handlers.bed_soak_start()
assert(dialog.message:find('80 °C',1,true))
snapshot.print_stats={state='printing'}
handlers.confirm_action('accept');finish_dialog('plugin')
assert(#rpcs==before_measurement and last_overlay[1]=='brasa__bed_soak_target')
snapshot.print_stats={state='standby'}
handlers.bed_soak_start();handlers.confirm_action('accept');finish_dialog('plugin')
local request=rpcs[before_measurement+1]
assert(request[1]=='printer.ad5x_setup.control' and request[2].action=='start'
       and request[2].step=='soak' and request[2].bed==80 and last_overlay[1]=='brasa__cal_run')
local soak_run=last_handle
snapshot.ad5x_setup={step='soak',state='running',progress=.48,action='soak_bed_heating',
                    action_arg=80,step_started=24.5,soak_temperatures={60,70,80,90,100,110}}
snapshot.heater_bed={temperature=56,target=80};snapshot.extruder={temperature=140,target=140}
deliver(snapshot,true)
local steps=table.concat(painted.cal_timeline,'|')
assert(steps:find('Concluída|Estabilizar o bico|Em curso|Aquecer a mesa|A fazer|Medir a altura da mesa',1,true),steps)
assert(table.concat(painted.cal_run,'|'):find('Parar medição',1,true))
soak_run:close()
handlers.bed_soak_measure()
assert(last_overlay[1]=='brasa__cal_run','Reopen a running measurement without starting it again')
snapshot.ad5x_setup.action='saving';handlers.cal_abort()
assert(#rpcs==before_measurement+1,'A completed measurement must be allowed to save')
snapshot.ad5x_setup.action='probing';handlers.cal_abort()
local stop=rpcs[before_measurement+2]
assert(stop[1]=='printer.ad5x_setup.control' and stop[2].action=='abort'
       and stop[2].step=='soak' and stop[2].expected_start==24.5)
last_handle:close()
helix.settings.set('language','pt')
snapshot.ad5x_setup={state='idle',purge_box={saved={52.5,229},preview=false}}
snapshot.extruder={temperature=32,target=0};snapshot.heater_bed={temperature=29,target=0}
deliver(snapshot,true)
handlers.motion()
assert(last_overlay[1]=='brasa__motion' and last_overlay[2].purge=='Caixa de purga')
handlers.purge_box()
assert(last_overlay[1]=='brasa__purge_box' and last_overlay[2].options=='0,1 mm\n1 mm')
local function purge_text()return table.concat(painted.purge_box,'|') end
assert(purge_text():find('Posição salva|Posição em teste|X 52,5  ·  Y 229,0 mm|—',1,true))
local before_purge=#rpcs
handlers.purge_adjust('save')
assert(#rpcs==before_purge,'Opening the view cannot save a position')
handlers.purge_position();assert(dialog and dialog.message:find('sem aquecer',1,true))
snapshot.extruder.target=160
handlers.confirm_action('accept');finish_dialog('plugin')
assert(#rpcs==before_purge and toasts[#toasts]:find('Desligue os aquecedores',1,true))
snapshot.extruder.target=0
handlers.purge_position();handlers.confirm_action('accept');finish_dialog('plugin')
local start_purge=rpcs[before_purge+1]
assert(start_purge[1]=='printer.ad5x_setup.control' and start_purge[2].action=='start'
       and start_purge[2].step=='trash' and start_purge[2].preview==1)
snapshot.ad5x_setup={state='waiting_user',step='trash',step_started=60.5,action='waiting',
                    purge_box={saved={52.5,229},preview={52.6,229.3},pending=false}}
deliver(snapshot,true)
assert(purge_text():find('X 52,6  ·  Y 229,3 mm',1,true))
handlers.purge_adjust('xm')
assert(rpcs[#rpcs][2].action=='purge_preview' and rpcs[#rpcs][2].direction=='X'
       and rpcs[#rpcs][2].delta==-.1 and rpcs[#rpcs][2].expected_start==60.5)
subjects.preference_choice:set(1);handlers.purge_adjust('yp')
assert(rpcs[#rpcs][2].direction=='Y' and rpcs[#rpcs][2].delta==1)
for _,case in ipairs({{'xp','X',1},{'ym','Y',-1}}) do
 local before=#rpcs
 handlers.purge_adjust(case[1])
 assert(#rpcs==before+1 and rpcs[#rpcs][2].direction==case[2] and rpcs[#rpcs][2].delta==case[3])
end
local before_save=#rpcs
snapshot.ad5x_setup.purge_box.pending=true
handlers.purge_adjust('save')
assert(#rpcs==before_save,'Do not save while the nozzle is moving')
snapshot.ad5x_setup.purge_box.pending=false
handlers.purge_adjust('factory');assert(rpcs[#rpcs][2].direction=='factory')
handlers.purge_adjust('save');assert(rpcs[#rpcs][2].action=='purge_save')
handlers.purge_adjust('discard');assert(rpcs[#rpcs][2].action=='abort')
assert(rpcs[#rpcs][2].expected_start==60.5 and #rpcs==before_save+3)
helix.settings.set('language','en');last_handle:close()
snapshot.ad5x_setup={state='idle',purge_box=false}
handlers.purge_box();handlers.purge_position()
assert(last_overlay[2].title=='Purge box' and not dialog and #rpcs==before_save+3)
assert(purge_text():find('Purge box preview is unavailable.',1,true))
last_handle:close()
helix.gcode=original_gcode
snapshot.print_stats={state='paused',filename='sample.gcode',info={current_layer=8,total_layer=34}}
snapshot.ifs={connected=true,busy=true,operation='refill',channel=1,loaded_channels={2,4},
              refill_status={from_slot=1,to_slot=4,step='clear',blocked='active'}}
local before_resume=#commands
for _,case in ipairs({
 {'pt','Reposição IFS · A1 para A4','Retirar a sobra','Aguarde','A impressão volta sozinha'},
 {'en','IFS refill · A1 to A4','Clear old filament','Please wait','The print resumes automatically'},
}) do
 helix.settings.set('language',case[1]);deliver(snapshot,true)
 assert(subjects.job_phases:get()==case[2] and subjects.stage:get()==case[3])
 assert(subjects.job_action:get()==case[4] and subjects.job_disabled:get()==1)
 assert(table.concat(painted.print_timeline,'|'):find(case[5],1,true))
 handlers.job();assert(#commands==before_resume)
end
snapshot.ifs={connected=true,channel=1,loaded_channels={2,4},
              refill_status={from_slot=1,to_slot=4,step='clear',blocked='tail'}}
deliver(snapshot,true)
assert(subjects.progress_text:get()=='Filament stuck' and subjects.job_disabled:get()==1)
local failure_guide=table.concat(painted.print_timeline,'|'):gsub('\n',' ')
assert(failure_guide:find('use the Filaments screen',1,true),failure_guide)
handlers.job();assert(#commands==before_resume)
helix.settings.set('language','pt')
snapshot.ifs={connected=true,channel=0,target_channel=4,phase='purging',operation='refill',
              refill='slot 1 ran out: refilling from slot 4'}
deliver(snapshot,true)
assert(subjects.job_disabled:get()==1 and subjects.stage:get()=='Purgar na caixa')
snapshot.ifs={connected=true,channel=4,refill_status={from_slot=0,to_slot=0,blocked=''}}
deliver(snapshot,true)
assert(subjects.job_disabled:get()==0 and subjects.job_action:get()=='Continuar')
snapshot.ifs.refill_status={blocked='failed',from_slot=1,to_slot=4,step='verify'}
handlers.job()
assert(subjects.job_disabled:get()==1 and #commands==before_resume,'Refresh must catch a late IFS failure')
snapshot.ifs.refill_status={blocked=''}
handlers.job()
assert(#commands==before_resume+1 and commands[#commands]=='RESUME','Ordinary pauses still resume')
snapshot.print_stats.state='complete';deliver(snapshot,true)
local before_controls=#commands
for i=1,4 do
 handlers.page('0');handlers.select_open(tostring(i))
 assert(subjects.page:get()==1 and subjects.selected_slot:get()==i)
 local next_slot=i%4+1
 handlers.select(tostring(next_slot))
 assert(subjects.page:get()==1 and subjects.selected_slot:get()==next_slot)
end
handlers.theme('light');assert(settings.appearance_request=='light')
handlers.theme('dark');assert(settings.appearance_request=='dark')
handlers.theme('unknown');assert(settings.appearance_request=='dark')
settings.appearance_request='none'
handlers.page('2')
handlers.fan_press();subjects.fan_draft:set(22);handlers.fan_change()
handlers.fan_abort();handlers.fan_release()
assert(#commands==before_controls and subjects.fan_draft:get()==90,
       'Canceling a drag must restore the current fan setting')
handlers.fan_set();edit(5)
assert(#commands==before_controls+1 and commands[#commands]=='SET_FAN_SPEED FAN=fanM106 SPEED=0.050')
handlers.adaptive();handlers.confirm_action('cancel');finish_dialog('plugin')
assert(#commands==before_controls+1)
for _,enabled in ipairs({true,false}) do
 snapshot.thermal_fan.enabled=enabled
 handlers.adaptive();handlers.confirm_action('accept');finish_dialog('plugin')
 assert(commands[#commands]=='THERMAL_FAN ENABLE='..(enabled and '0' or '1'))
end
assert(#commands==before_controls+3)
handlers.fan_set()
connected=false
edit(80)
assert(#commands==before_controls+3,'A fan editor opened before a disconnect must not send a command')
connected=true
local unnumbered={
 print_stats={state='printing',filename='unnumbered.gcode',info={},print_duration=15},
 virtual_sdcard={is_active=true,file_position=85,progress=.01},
 display_status={message='Loading first colour'},
 motion_report={live_velocity=20,live_extruder_velocity=2},
 ifs={connected=true,busy=true,operation='swap',target_channel=4},heater_bed={},extruder={},
}
deliver(unnumbered,true)
assert(subjects.progress_text:get()=='Preparando' and subjects.job_disabled:get()==1)
deliver({display_status={},ifs={busy=false,operation='',target_channel=0},motion_report=unnumbered.motion_report},false)
assert(subjects.progress_text:get()=='Preparando','Motion at the startup command may still be the prime line')
deliver({virtual_sdcard={file_position=175,progress=.17}},false)
assert(subjects.progress_text:get()=='Preparando','An offset change alone must not reuse motion from the prime line')
deliver({motion_report={live_velocity=0,live_extruder_velocity=2}},false)
assert(subjects.progress_text:get()=='Preparando','Extrusion without a toolhead move is not layer printing')
deliver({motion_report={live_velocity=25,live_extruder_velocity=-2}},false)
assert(subjects.progress_text:get()=='Preparando','A retract while moving is not layer printing')
deliver({motion_report={live_velocity=25,live_extruder_velocity=2}},false)
assert(subjects.stage:get()=='Imprimindo camadas' and subjects.progress_text:get()=='17%')
assert(subjects.job_action:get()=='Pausar' and subjects.job_disabled:get()==0 and not subjects.job_time:get():find('Camada',1,true))
deliver({motion_report={live_velocity=25,live_extruder_velocity=0}},false)
assert(subjects.stage:get()=='Imprimindo camadas','Travel after deposition must keep the printing state')
deliver({ifs={busy=true,operation='swap',target_channel=4}},false)
assert(subjects.job_disabled:get()==1 and subjects.job_action:get()=='Aguarde')
deliver({ifs={busy=false,operation='',target_channel=0},print_stats={state='paused'}},false)
deliver({print_stats={state='printing'}},false)
assert(subjects.job_action:get()=='Pausar','Ordinary pause and resume keep layer controls available')
deliver({print_stats={state='complete'},virtual_sdcard={is_active=false}},false)
deliver({print_stats={state='printing'},virtual_sdcard={is_active=true,file_position=85,progress=.01}},false)
assert(subjects.progress_text:get()=='Preparando','Reprinting the same file must reset extrusion detection')

local before_retry=#commands
snapshot.print_stats={state='error',filename='test.gcode',message='IFS: load channel 3: filament did not reach the toolhead'}
snapshot.virtual_sdcard={is_active=false}
snapshot.pause_resume={is_paused=false}
snapshot.ad5x_setup={state='idle'}
snapshot.ad5x_resume={}
snapshot.ifs={connected=true,busy=false,operation='',error='load channel 3: filament did not reach the toolhead'}
deliver(snapshot,true)
handlers.job('progress')
assert(last_overlay[1]=='brasa__file_detail')
handlers.file_prepare()
assert(last_overlay[1]=='brasa__file_detail' and toasts[#toasts]==require('locales.pt').file_retry_ifs)
snapshot.ifs.error=nil
snapshot.pause_resume.is_paused=true
handlers.file_prepare()
assert(last_overlay[1]=='brasa__file_detail' and toasts[#toasts]==require('locales.pt').busy_warning)
snapshot.pause_resume.is_paused=false
snapshot.ifs.operation='prefeed'
handlers.file_prepare()
assert(last_overlay[1]=='brasa__file_detail' and toasts[#toasts]==require('locales.pt').busy_warning)
snapshot.ifs.operation=''
handlers.file_prepare()
assert(last_overlay[1]=='brasa__file_mapping','An ended job must reopen mapping after IFS recovery')
assert(#commands==before_retry and subjects.manual_locked:get()==1,
       'Opening the retry controls must neither move hardware nor unlock maintenance')
print('PASS: '..count..' subjects; live data, print/IFS guards, selector bounds, PT/EN persistence, thumbnail paths, phase history/null clearing, SSID freshness, disconnects, catalog parity')
