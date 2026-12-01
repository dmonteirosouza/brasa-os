-- Behavioral tests at the Helix/Moonraker boundary, using actual controller/modules.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local subjects,handlers,watches,timers,commands,rpcs={},{},{},{},{},{}
local connected,klippy=false,'ready'
local settings={language='pt',setup_step='done'};local change_handlers={}
local snapshot={print_stats={state='complete',filename='test.gcode',info={current_layer=10,total_layer=10},print_duration=120},ifs={connected=true,busy=false,channel=2,loaded_channels={1,2,3,4}},ifs_materials={slots={['1']={type='PLA',color='#000000',temp=220},['2']={type='PETG',color='#FFFFFF',temp=255},['3']={type='PLA',color='#AA7733',temp=220},['4']={type='PLA',color='#FFFFFF',temp=220}}},thermal_fan={enabled=true,active=false,requested_speed=.9,applied_speed=.45,reason='temperature_low'},extruder={temperature=35.2,target=0},heater_bed={temperature=29,target=0},virtual_sdcard={progress=1},['heater_fan heat_fan']={speed=0},['fan_generic pcb_fan']={speed=1},['fan_generic fanM106']={speed=.45},display_status={}}
local deliver,dialog,dialog_closing,edit,edit_text,last_overlay,last_handle,last_toast
helix={subject={},ui={},printer={},moonraker={},timer={},settings={}}
local function subject(k,v)
 assert(not subjects[k],'Duplicate subject: '..k)
 local s={v=v};function s:get()return self.v end;function s:set(x)self.v=x end;subjects[k]=s;return s
end
helix.canvas=function()return {circle=function()end,arc=function()end,clear=function()end,text=function()end,rect=function()end,commit=function()end}end
helix.subject.int=subject;helix.subject.string=subject
helix.ui.on=function(k,f)handlers[k]=f end
helix.ui.toast=function(message)last_toast=message end
helix.ui.overlay=function(component,attrs)
 last_overlay={component,attrs}
 local open=true
 last_handle={is_open=function()return open end,close=function()
  if not open then return end
  open=false
  if attrs and attrs.on_close then attrs.on_close() end
 end}
 return last_handle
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
helix.moonraker.query=function()return {result={status=snapshot}}end
helix.moonraker.subscribe=function(objects,f)
 local count=0
 for _ in pairs(objects) do count=count+1 end
 assert(count<=16,'Native printer object subscription quota exceeded')
 deliver=f
end
local heartbeat=100
helix.moonraker.call=function(m,p)
 rpcs[#rpcs+1]={m,p}
 if m=='machine.system_info' then return {result={system_info={network={wlan0={ip_addresses={{family='ipv4',address='192.0.2.2',is_link_local=false}}}}}}} end
 if m=='server.database.get_item' then return {result={value={ssid='Test Wi-Fi',connected=true,updated_at=heartbeat}}} end
 if m=='server.files.metadata' then return {result={thumbnails={{width=140,height=110,size=1024,relative_path='.thumbs/test.png'}}}} end
 return {}
end
helix.gcode=function(s)commands[#commands+1]=s;return true end
helix.timer.every=function(ms,f)timers[#timers+1]={ms,f};return {cancel=function()end}end
helix.timer.after=helix.timer.every
assert(loadfile(root..'/main.lua'))()
assert(#commands==0 and #rpcs==0,'Startup/render must not operate printer')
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
assert(subjects.state_text:get()=='Sem conexão com Moonraker')
assert(subjects.stage:get()=='Abra Avisos para detalhes')
connected=true
watches.connected()
klippy='shutdown'
watches.klippy_state()
assert(subjects.state_text:get()=='Firmware parado')
assert(subjects.stage:get()=='Consulte Avisos antes de reiniciar')
klippy='disconnected'
watches.klippy_state()
assert(subjects.state_text:get()=='Sem conexão com Klipper')
klippy='ready'
watches.klippy_state()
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
assert(subjects.loaded:get()=='No bico: slot 2')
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
handlers.select('3');assert(#commands==0,'Selection must not move filament')
handlers.select('2.5');assert(subjects.selected_slot:get()==3)
local function ifs_stage(fields,expected)
 fields.connected=true;fields.busy=true
 deliver({ifs=fields},false)
 assert(subjects.ifs_state:get()==expected,subjects.ifs_state:get())
 assert(subjects.ifs_locked:get()==1)
end
ifs_stage({operation='swap',phase='heating',channel=1,target_channel=3,activity_channel=1},'Aquecendo bico · slot 1')
ifs_stage({operation='swap',phase='unloading',channel=1,target_channel=3,activity_channel=0},'Recolhendo filamento · slot 1')
ifs_stage({operation='swap',phase='feeding',channel=0,target_channel=3,activity_channel=3},'Puxando filamento · slot 3')
ifs_stage({operation='swap',phase='purging',channel=0,target_channel=3,activity_channel=3},'Purgando filamento · slot 3')
ifs_stage({operation='eject',phase='unloading',channel=0,target_channel=3,activity_channel=3},'Ejetando filamento · slot 3')
ifs_stage({operation='swap',phase='unloading',channel=0,target_channel=3,activity_channel=0},'Recolhendo filamento')
deliver(snapshot,true)
snapshot.ifs.loaded_channels={1,2,4}
handlers.load()
assert(not dialog and #commands==0 and last_toast=='Slot 3 vazio. Insira o filamento para carregar.')
assert(subjects.selection:get()=='Slot 3 · Vazio' and subjects.ifs_hint:get()=='Insira filamento neste slot para carregar.')
snapshot.ifs.loaded_channels=nil;handlers.load()
assert(not dialog and #commands==0 and last_toast=='Sem leitura dos slots. Confira o IFS antes de carregar.')
snapshot.ifs.loaded_channels={1,2,3,4};handlers.load()
assert(dialog,'Reinsertion must allow loading again')
snapshot.ifs.loaded_channels={1,2,4};handlers.confirm_action('accept');finish_dialog('plugin')
assert(#commands==0,'Removing filament during confirmation must refuse the load')
snapshot.ifs.loaded_channels={1,2,3,4}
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
handlers.choose_color('2')
assert(subjects.edit_color_value:get()==0xFF0000 and #commands==2,'Color selection is a draft')
subjects.material_choice:set(1);subjects.temp_choice:set(0);handlers.edit_save()
assert(commands[3]=='IFS_SET_MATERIAL SLOT=3 TYPE=PETG COLOR=FF0000 TEMP=""','Selection must map to bounded values only')
handlers.language();subjects.preference_choice:set(1);handlers.language_save()
assert(settings.language=='en' and subjects.t_home:get()=='Home')
assert(subjects.job_action:get()=='Reprint' and subjects.loaded:get()=='In nozzle: slot 2')
handlers.cancel()
assert(dialog.cancel=='Keep printing' and dialog.primary=='Cancel print' and dialog.primary_variant=='danger')
handlers.confirm_action('cancel');finish_dialog('plugin')
assert(#commands==3)
handlers.about()
assert(dialog.primary=='Close' and dialog.hide_cancel=='true')
handlers.confirm_action('accept');finish_dialog('plugin')
subjects.preference_choice:set(0);handlers.language_save();assert(subjects.t_home:get()=='Inicial')
for _,timer in ipairs(timers)do if timer[1]==50 then timer[2]()end end
assert(subjects.thumbnail:get()=='A:/data/ad5x/printer_data/gcodes/.thumbs/test.png' and subjects.has_thumbnail:get()==1)
-- Preparation messages are actual firmware reports, not a simulated sequence.
snapshot.print_stats.state='printing';snapshot.print_stats.info.current_layer=0
snapshot.print_stats.print_duration=180;snapshot.virtual_sdcard.progress=.01
snapshot.display_status={message='Homing'};deliver(snapshot,true);assert(subjects.stage:get()=='Referenciando eixos')
assert(subjects.job_action:get()=='Em preparo' and subjects.job_disabled:get()==1)
assert(subjects.job_time:get()=='Decorridos 3 min' and subjects.job_layers:get()=='','Preparation has no layer number or ETA')
deliver({display_status={message='Bed mesh: print area'}},false);assert(subjects.stage:get()=='Nivelando mesa')
assert(subjects.step1:get():find('OK') and not subjects.step2:get():find('OK'),'Never mark unobserved heating steps done')
snapshot.print_stats.info.current_layer=1;deliver({display_status={},print_stats={info={current_layer=1,total_layer=10}}},false)
assert(subjects.stage:get()=='Imprimindo camadas','Null M117 must clear previous phase')
deliver({ifs={busy=true,operation='swap',target_channel=4}},false)
assert(subjects.stage:get()=='Trocando para o slot 4')
assert(subjects.job_action:get()=='Aguarde' and subjects.job_disabled:get()==1)
deliver({ifs={busy=false,operation='',target_channel=0}},false)
assert(subjects.job_action:get()=='Pausar' and subjects.job_disabled:get()==0)

deliver({print_stats={print_duration=225,info={current_layer=3,total_layer=10}},virtual_sdcard={progress=.12}},false)
assert(subjects.job_time:get()=='Restam 6 min' and subjects.job_layers:get()=='Camada 3/10','ETA and layers need separate rows')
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
assert(not model.thumbnail('../secret.gcode',{thumbnails={{relative_path='../secret.png'}}}))
assert(not model.thumbnail('test.gcode',{thumbnails={{relative_path='/private/a.png'}}}))
assert(not model.thumbnail('test.gcode',{thumbnails={{relative_path='.thumbs/a.png',width=4096}}}))
assert(not model.thumbnail('test.gcode',{thumbnails={{relative_path=string.rep('a',1100)..'.png'}}}))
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
assert(last_overlay[1]=='brasa__sounds' and subjects.sound_enabled:get()==1)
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
assert(#commands==5 and commands[5]=='SOUND_SETUP ENABLE=0' and subjects.sound_enabled:get()==0)
handlers.sound_toggle();handlers.sound_test()
assert(commands[6]=='SOUND_SETUP ENABLE=1' and commands[7]=='M300 S880 P180')
snapshot.ad5x_sound.volume=73;last_overlay[2].on_close()
settings.language='en';change_handlers.language('en');handlers.sounds()
assert(last_overlay[2].title=='Sounds' and subjects.sound_enabled:get()==1)
assert(subjects.preference_choice:get()==73)
handlers.sound_volume_press();connected=false;handlers.sound_volume_release();handlers.sound_toggle();handlers.sound_test()
assert(#commands==7 and subjects.sound_enabled:get()==-1,'Disconnected controls must not send commands')
print('PASS: '..count..' subjects; live data, print/IFS guards, selector bounds, PT/EN persistence, thumbnail paths, phase history/null clearing, SSID freshness, disconnects, catalog parity')
