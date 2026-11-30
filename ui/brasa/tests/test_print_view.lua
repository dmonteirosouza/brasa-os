-- Job transitions and live tuning against mocked printer state.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local model=require('model')
local handlers,commands,timers,opened={},{},{},{}
local state={
 print_stats={state='complete',filename='test.gcode',filament_used=610.745,total_duration=706.16,info={total_layer=8}},
 gcode_move={speed_factor=1,extrude_factor=1,homing_origin={0,0,.10}},
 extruder={pressure_advance=.04},toolhead={homed_axes='xyz'},ifs={busy=false},
}
local metadata={filament_total=209.54,filament_weight_total=.62}
local accessible,warning=true,nil
helix={
 canvas=function()return {clear=function()end,text=function()end,commit=function()end}end,
 settings={get=function()return 'pt' end},
 moonraker={call=function(_,args)
  assert(args.filename==state.print_stats.filename)
  return {result=metadata}
 end},
 timer={after=function(_,fn)timers[#timers+1]=fn end},
 ui={
  on=function(name,handler)handlers[name]=handler end,
  toast=function(message)warning=message end,
  overlay=function(component,attrs)
   opened[#opened+1]={component=component,attrs=attrs}
   return {close=function()attrs.on_close()end}
  end,
 },
}
local function drain()
 local queued=timers
 timers={}
 for _,fn in ipairs(queued)do fn()end
end
local function send(script)
 commands[#commands+1]=script
end
local T=require('locales.pt')
local view=require('print_view')(function(k,...)return select('#',...)>0 and T[k]:format(...) or T[k] end,
 function()return accessible end,function()return state end,send,function()return true end)
view.update();drain()
assert(#opened==0,'An old job must not open a modal on launch')
handlers.progress()
assert(opened[1].component=='brasa__print_report')
assert(opened[1].attrs.material=='1,81 g' and opened[1].attrs.elapsed=='11 min 46 s')
assert(model.weight_text(model.mass({filament_weights={823.5,426.5}}),'en')=='1.25 kg')
assert(model.weight_text(model.mass({filament_total=500},370),'pt')=='—')
handlers.print_report_close()
state.print_stats.state='printing'
state.print_stats.info.current_layer=0
view.started('test.gcode');view.update();drain()
assert(#opened==2 and opened[2].component=='brasa__progress','Open Brasa status once')
handlers.tune()
assert(opened[3].component=='brasa__tuning')
handlers.tune_adjust('speed:5')
assert(#commands==0 and warning==T.tune_layer_only,'Preparing forbids tuning')
state.print_stats.info.current_layer=1
accessible=false;handlers.tune_adjust('speed:5');assert(#commands==0)
accessible=true
state.ifs.operation='loading';handlers.tune_adjust('speed:5');assert(#commands==0)
state.ifs.operation=''
handlers.tune_adjust('speed:5')
handlers.tune_adjust('flow:-1')
handlers.tune_adjust('pa:1')
handlers.tune_adjust('reset:1')
assert(commands[1]=='M220 S105' and commands[2]=='M221 S99')
assert(commands[3]=='SET_PRESSURE_ADVANCE ADVANCE=0.0410' and commands[4]=='M220 S100\nM221 S100')
handlers.tune_adjust('step:50')
handlers.tune_adjust('z:1');assert(commands[5]=='SET_GCODE_OFFSET Z_ADJUST=+0.050 MOVE=1')
state.gcode_move.homing_origin[3]=.19
handlers.tune_adjust('z:1');assert(commands[6]=='SET_GCODE_OFFSET Z_ADJUST=+0.010 MOVE=1')
state.gcode_move.homing_origin[3]=.20
handlers.tune_adjust('z:1');assert(#commands==6 and warning==T.tune_z_limit)
state.toolhead.homed_axes='xy'
handlers.tune_adjust('z:-1');assert(#commands==6)
state.print_stats.state='complete'
view.update();drain()
assert(opened[4].component=='brasa__print_report')
print('PASS: printer lifecycle, estimated mass, safe live tuning, Z limits and auto completion')
