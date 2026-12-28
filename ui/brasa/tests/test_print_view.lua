-- Job transitions and live tuning against mocked printer state.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local model=require('model')
local handlers,commands,timers,opened={},{},{},{}
local stack={}
local state={
 print_stats={state='complete',filename='test.gcode',filament_used=610.745,total_duration=706.16,info={total_layer=8}},
 gcode_move={speed_factor=1,extrude_factor=1,homing_origin={0,0,.10}},
 extruder={pressure_advance=.04},toolhead={homed_axes='xyz'},ifs={busy=false},
}
local metadata={filament_total=209.54,filament_weight_total=.62,estimated_time=0}
local stored,confirmation
local print_starts=0
local accessible,warning=true,nil
local home_open,reopened,raised=true,0,0
local function close_record(record)
 for i,layer in ipairs(stack) do
  if layer==record then
   table.remove(stack,i)
   record.attrs.on_close()
   return
  end
 end
end
helix={
 canvas=function()return {clear=function()end,text=function()end,commit=function()end}end,
 settings={get=function()return 'pt' end},
 moonraker={call=function(method,args)
  if method=='server.database.post_item' then
   assert(args.key=='last_reprint_recipe');stored=args.value;return {result={}}
  end
  if method=='server.database.get_item' then return {result={value=stored}} end
  if method=='printer.print.start' then
   assert(args.filename==state.print_stats.filename)
   print_starts=print_starts+1;return {result='ok'}
  end
  assert(method=='server.files.metadata')
  assert(args.filename==state.print_stats.filename)
  return {result=metadata}
 end},
 timer={after=function(_,fn)timers[#timers+1]=fn end},
 ui={
  on=function(name,handler)handlers[name]=handler end,
  toast=function(message)warning=message end,
  text_width=function(value)return #value*7 end,
  overlay=function(component,attrs)
   for _,layer in ipairs(stack) do
    if layer.component==component then return layer.handle end
   end
   local record={component=component,attrs=attrs}
   local closing=false
   record.handle={
    is_open=function()return not closing end,
    close=function()
     closing=true
     timers[#timers+1]=function()close_record(record)end
    end,
   }
   opened[#opened+1]=record
   stack[#stack+1]=record
   return record.handle
  end,
 },
}
local function drain()
 while #timers>0 do table.remove(timers,1)() end
end
local function send(script)
 commands[#commands+1]=script
 return true
end
local T=require('locales.pt')
local view=require('print_view')(function(k,...)return select('#',...)>0 and T[k]:format(...) or T[k] end,
 function()return accessible end,function()return state end,send,function()return home_open end,
 function(raise)
  home_open=true;reopened=reopened+1
  if raise then raised=raised+1 end
 end,nil,function(title,message,opts)confirmation={title=title,message=message,opts=opts}end,
 function()return accessible end)
view.update();drain()
assert(#opened==0,'An old job must not open a modal on launch')
handlers.progress()
assert(opened[1].component=='brasa__print_report')
assert(opened[1].attrs.material=='1,81 g' and opened[1].attrs.elapsed=='11 min 46 s')
assert(opened[1].attrs.estimate=='','Zero metadata is not a slicer estimate')
assert(model.weight_text(model.mass({filament_weights={823.5,426.5}}),'en')=='1.25 kg')
assert(model.weight_text(model.mass({filament_total=500},370),'pt')=='—')
handlers.print_report_close()
drain()
assert(raised==0,'Closing a manually opened report must preserve the visible Brasa home')
state.print_stats.state='printing'
state.print_stats.info.current_layer=0
view.started('test.gcode');view.update();drain()
assert(#opened==2 and opened[2].component=='brasa__progress','Open Brasa status once')
assert(not view.can_pause(),'Preparation is not a safe layer pause')
local previous_returns=reopened
close_record(opened[2])
drain()
assert(reopened==previous_returns+1,'Return to Brasa even when its home is buried below a native screen')
assert(raised==1,'The automatic print status still restores Home above native print status')
handlers.print_status()
handlers.tune()
assert(opened[4].component=='brasa__tuning')
handlers.tune_adjust('speed:5')
assert(#commands==0 and warning==T.tune_layer_only,'Preparing forbids tuning')
state.print_stats.info.current_layer=1
assert(view.can_pause())
accessible=false;handlers.tune_adjust('speed:5');assert(#commands==0)
accessible=true
state.ifs.operation='loading';handlers.tune_adjust('speed:5');assert(#commands==0 and not view.can_pause())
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
assert(opened[5].component=='brasa__print_report')
handlers.print_report_close();drain()
for _,terminal in ipairs({'cancelled','error'}) do
 state.print_stats.state='printing'
 view.update();drain()
 assert(opened[#opened].component=='brasa__progress')
 local count=#opened
 state.print_stats.state=terminal
 view.update();drain()
 assert(#opened==count,'A cancelled or failed print must not show the completion report')
 close_record(opened[#opened]);drain()
end
state.print_stats.state='printing'
view.update()
home_open=false
local count=#opened
drain()
assert(#opened==count,'A pending print screen must not cover deliberately opened native menus')
state.print_stats={state='standby',filename=''}
view.update();drain()
home_open=true
state.ad5x_resume={recovery={filename='test.gcode',stage='nozzle',print_stats={info={current_layer=3,total_layer=4}}}}
view.update();drain()
assert(#opened==count+1 and opened[#opened].component=='brasa__progress',
       'The recovery screen must open before the virtual file starts')
local during=opened[#opened]
local previous_returns=reopened
local native={component='native_print_status'}
stack[#stack+1]=native
state.ad5x_resume.recovery.stage='printing'
state.print_stats={state='printing',filename='test.gcode',info={current_layer=3,total_layer=4}}
view.update();drain()
assert(#opened==count+2 and opened[#opened].component=='brasa__progress' and opened[#opened]~=during,
       'The Brasa overlay must return to the top after the host opens its own print panel')
assert(stack[#stack]==opened[#opened], 'The reopened Brasa overlay must cover native print status')
assert(reopened==previous_returns,'Reordering the overlay must not send the user to Home')
view.update();drain()
assert(#opened==count+2,'Live updates must not repeatedly reopen the same view')
close_record(opened[#opened]);drain()
state.print_stats={state='standby',filename=''}
state.ad5x_resume=nil
view.update();drain()
state.ad5x_resume={recovery={filename='next.gcode',stage='nozzle'}}
view.update();drain()
count=#opened
close_record(opened[#opened]);drain()
state.ad5x_resume.recovery.stage='printing'
state.print_stats={state='printing',filename='next.gcode'}
view.update();drain()
assert(#opened==count,'Do not reopen a recovery screen the operator already left')
local previous_raises=raised
handlers.progress()
assert(opened[#opened].component=='brasa__progress')
close_record(opened[#opened]);drain()
assert(raised==previous_raises,'Returning from manually opened progress must keep the existing Home')
state.ad5x_resume=nil
state.print_stats={state='standby',filename=''}
view.update();drain()
handlers.print_status()
local previous_status=opened[#opened]
stack[#stack+1]={component='native_print_status'}
state.print_stats={state='printing',filename='external.gcode',info={}}
view.update();drain()
local preparation=opened[#opened]
assert(not previous_status.handle:is_open() and preparation~=previous_status
       and stack[#stack]==preparation and preparation.component=='brasa__progress',
       'A new external job must raise Brasa even when a prior status view is still open')
count=#opened
stack[#stack+1]={component='native_print_status'}
state.print_stats.info.current_layer=1
view.update();drain()
assert(#opened==count+1 and opened[#opened]~=preparation and stack[#stack]==opened[#opened]
       and opened[#opened].component=='brasa__progress',
       'Brasa must stay above native print status when an external job reaches its first layer')
state.print_stats.info.current_layer=2
view.update();drain()
assert(#opened==count+1,'Later layer changes must keep the current view')
handlers.tune()
for _,case in ipairs({
 {'speed:-10','M220 S90'},{'speed:-5','M220 S95'},{'speed:10','M220 S110'},
 {'flow:-5','M221 S95'},{'flow:1','M221 S101'},{'flow:5','M221 S105'},
 {'pa:-5','SET_PRESSURE_ADVANCE ADVANCE=0.0350'},
 {'pa:-1','SET_PRESSURE_ADVANCE ADVANCE=0.0390'},
 {'pa:5','SET_PRESSURE_ADVANCE ADVANCE=0.0450'},
}) do
 local before=#commands
 handlers.tune_adjust(case[1])
 assert(#commands==before+1 and commands[#commands]==case[2],case[1])
end
state.gcode_move.homing_origin[3]=.10
state.toolhead.homed_axes='xyz'
for _,millimeters in ipairs({5,10,25,50}) do
 local before=#commands
 handlers.tune_adjust('step:'..millimeters)
 handlers.tune_adjust('z:1')
 assert(#commands==before+1 and commands[#commands]==
        ('SET_GCODE_OFFSET Z_ADJUST=+%.3f MOVE=1'):format(millimeters/1000))
end
close_record(opened[#opened]);drain()
state['led chamber_led']={color_data={{0,0,0,0}}}
local before_light=#commands
handlers.print_light()
assert(#commands==before_light+1 and commands[#commands]=='SET_LED LED=chamber_led WHITE=1')
state['led chamber_led'].color_data[1][4]=1
handlers.print_light()
assert(#commands==before_light+2 and commands[#commands]=='SET_LED LED=chamber_led WHITE=0')
accessible=false;handlers.print_light()
assert(#commands==before_light+2)
accessible=true
close_record(opened[#opened]);drain()
state.print_stats.state='complete'
view.update();drain()
handlers.print_report()
local report=opened[#opened]
assert(report.component=='brasa__print_report')
handlers.print_report_status();drain()
assert(stack[#stack].component=='brasa__progress'
       and not report.handle:is_open(),'The completion shortcut must close its report and open status')
close_record(stack[#stack]);drain()
for _,next_file in ipairs({'external.gcode','new-file.gcode'}) do
 handlers.print_report()
 local old_report=opened[#opened]
 assert(old_report.component=='brasa__print_report')
 state.print_stats={state='printing',filename=next_file,info={current_layer=0}}
 view.update();view.update();drain()
 assert(not old_report.handle:is_open() and stack[#stack].component=='brasa__progress',
        'A new job must dismiss the previous completion report and show progress')
 state.print_stats.state='complete'
 view.update();drain()
 assert(stack[#stack].component=='brasa__print_report' and stack[#stack]~=old_report,
        'A new job must still show its own completion report')
 handlers.print_report_close();drain()
end
local opens,available=0,true
state.print_stats.state='printing'
state.print_stats.info.current_layer=2
state.exclude_object={objects={{name='first'}}}
handlers.print_status()
assert(opened[#opened].attrs.skip_piece=='Pular peça')
handlers.skip_piece()
assert(opens==0,'A single object never offers exclusion')
state.exclude_object.objects[2]={name='second'}
handlers.skip_piece()
assert(warning==T.skip_piece_legacy,'Older HelixScreen builds must explain the alternative')
helix.ui.brasa_skip_objects=function()
 opens=opens+1
 return available
end
local before_skip=#commands
handlers.skip_piece()
state.print_stats.state='paused'
handlers.skip_piece()
assert(opens==2 and #commands==before_skip,'Opening the map must not exclude anything')
available=false
handlers.skip_piece()
assert(opens==3 and warning==T.skip_piece_unavailable)
accessible=false
handlers.skip_piece()
accessible=true
state.print_stats.state='complete'
handlers.skip_piece()
assert(opens==3,'Offline and completed jobs cannot open the map')
handlers.print_report_close();drain()
state.ifs={connected=true,map_mode='fixed',tool_map={['0']=3,['1']=2,['2']=3,['3']=4},loaded_channels={3}}
state.ifs_materials={slots={['3']={type='PLA',color='#0066FF',temp=220}}}
state.print_stats={state='printing',filename='reprint.gcode',info={current_layer=1}}
metadata.job_id='17';metadata.size=50000;metadata.modified=1796509877.5
view.update();drain()
assert(stored.job_id=='17' and stored.map[1]==3,'Save the live map before Klipper resets it')
state.ifs.tool_map['0']=1
state.print_stats.state='complete'
view.update();drain()
assert(opened[#opened].attrs.reprint=='Reimprimir')
handlers.print_report_reprint()
assert(confirmation.title==T.report_reprint_title and confirmation.message:find(T.file_bed_clear,1,true))
assert(print_starts==0 and #commands==before_skip,'Opening or dismissing confirmation must not start')
state.ifs_materials.slots['3'].color='#FF0000'
confirmation.opts.on_confirm()
assert(print_starts==0 and warning==T.report_reprint_slots and #commands==before_skip)
state.ifs_materials.slots['3'].color='#0066FF'
handlers.print_report_reprint()
metadata.modified=metadata.modified+1
confirmation.opts.on_confirm()
assert(print_starts==0 and warning==T.file_changed and #commands==before_skip)
metadata.modified=metadata.modified-1
handlers.print_report_close();drain()
view.reprint('reprint.gcode',function()return true end)
assert(confirmation.title==T.report_reprint_title and print_starts==0)
handlers.print_status();drain()
view.reprint('reprint.gcode')
assert(confirmation.title==T.report_reprint_title and print_starts==0)
confirmation.opts.on_confirm()
assert(print_starts==1 and commands[#commands]=='IFS_MAP_TOOL TOOL=0 SLOT=3')
assert(#commands==before_skip+1,'Reprint must restore the previous map directly')
drain()
print('PASS: print lifecycle, live tuning, object map, confirmed reprint, and file/slot changes')
