-- Native controller behavior tests with a fake Helix/Moonraker boundary.
local subjects,handlers,watches,timers,commands,rpcs={},{},{},{},{},{}
local connected,klippy=true,"ready"
local snapshot={print_stats={state="complete",filename="test.gcode",info={current_layer=10,total_layer=10},print_duration=120},ifs={connected=true,busy=false,channel=2,loaded_channels={1,2,3,4}},ifs_materials={slots={["1"]={type="PLA",color="#000000",temp=220},["2"]={type="PETG",color="#FFFFFF",temp=255},["3"]={type="PLA",color="#AA7733",temp=220},["4"]={type="PLA",color="#FFFFFF",temp=220}}},thermal_fan={enabled=true,active=false,requested_speed=.9,applied_speed=.45,reason="temperature_low"},extruder={temperature=35.2,target=0},heater_bed={temperature=29,target=0},virtual_sdcard={progress=1},["heater_fan heat_fan"]={speed=0},["fan_generic pcb_fan"]={speed=1},["fan_generic fanM106"]={speed=.45}}
local deliver,confirm,edit
helix={subject={},ui={},printer={},moonraker={},timer={}}
local function subject(k,v)local s={v=v};function s:get()return self.v end;function s:set(x)self.v=x end;subjects[k]=s;return s end
helix.subject.int=subject;helix.subject.string=subject
helix.ui.on=function(k,f)handlers[k]=f end
helix.ui.toast=function()end
helix.ui.overlay=function()return {is_open=function()return true end,close=function()end}end
helix.ui.confirm=function(_,_,opts)confirm=opts.on_confirm end
helix.ui.edit_number=function(opts)edit=opts.on_accept end
helix.ui.edit_text=helix.ui.edit_number
helix.printer.get=function(k)if k=="connected"then return connected elseif k=="klippy_state"then return klippy end end
helix.printer.watch=function(k,f)watches[k]=f end
helix.moonraker.query=function()return {result={status=snapshot}}end
helix.moonraker.subscribe=function(_,f)deliver=f end
helix.moonraker.call=function(m,p)rpcs[#rpcs+1]={m,p};return {}end
helix.gcode=function(s)commands[#commands+1]=s;return true end
helix.timer.every=function(_,f)timers[#timers+1]=f end
helix.timer.after=helix.timer.every
assert(loadfile(os.getenv('BRASA_MAIN') or 'work/kiln-os/ui/brasa/helix-plugin/brasa/main.lua'))()
assert(#commands==0 and #rpcs==0,'Startup must not operate printer')
deliver(snapshot,true)
assert(subjects.material2:get()=="PETG")
assert(subjects.color3:get()==0xAA7733)
assert(subjects.loaded:get()=="No bico: slot 2")
assert(subjects.fan_applied:get()=="45%")
assert(subjects.fan_requested:get()=="Solicitado: 90%")
assert(subjects.pcb_fan:get()=="100%")
handlers.select("3");assert(#commands==0,'Selection must not move filament')
snapshot.print_stats.state="printing";deliver({print_stats={state="printing"}},false)
handlers.load();assert(confirm==nil and #commands==0,'Printing must lock loading')
snapshot.print_stats.state="complete";snapshot.ifs.busy=true
handlers.eject();assert(confirm==nil and #commands==0,'Busy IFS must lock eject')
snapshot.ifs.busy=false;handlers.load();assert(confirm,'Load needs confirmation')
-- A print can start while the confirmation dialog is open.
snapshot.print_stats.state="printing";confirm();assert(#commands==0,'Recheck on confirmation')
snapshot.print_stats.state="complete";handlers.load();confirm();assert(commands[1]=="IFS_LOAD SLOT=3 HOME=1")
handlers.fan_delta("5");assert(commands[2]=="SET_FAN_SPEED FAN=fanM106 SPEED=0.950")
handlers.edit_material();edit('PLA FFFFFF 220\nG28');assert(#commands==2,'Reject injected G-code')
connected=false;watches.connected();assert(subjects.nozzle:get()=="--°C" and subjects.ifs_locked:get()==1)
handlers.fan_delta("5");assert(#commands==2,'Disconnected commands refused')
connected=true;klippy="shutdown";watches.klippy_state();assert(subjects.job_disabled:get()==1)
klippy="ready";deliver({},true);assert(subjects.material2:get()=="--" or subjects.material2:get()=="Não definido",'Missing snapshot data must not keep old material')
print('PASS: startup, live data, slot selection, print/IFS locks, confirmation race, part fan only, input validation, disconnect and snapshot clearing')
