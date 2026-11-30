local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,commands,requests={}, {}, {}
local confirmation
local s={
 print_stats={state='complete'},ifs={busy=false},virtual_sdcard={is_active=false},
 toolhead={homed_axes='xyz',position={100,100,10},axis_minimum={-20,-20,-10},axis_maximum={225,232,230}},
 gcode_move={gcode_position={100,100,10},absolute_coordinates=true},
 ad5x_setup={state='idle'},
}
local open
local ready=true
local drawn,progress_width={}
local canvas={
 rect=function(_,_,y,w)if y==94 then progress_width=w end end,
 text=function(_,_,_,value)drawn[value]=true end,
 clear=function()drawn={};progress_width=nil end,
 commit=function()end,
}
helix={
 canvas=function()return canvas end,
 ui={on=function(name,fn) events[name]=fn end,text_width=function(text)return #text*8 end,
     overlay=function(name)open=name;return {}end,toast=function()end,
     confirm=function(_,_,opts)confirmation=opts.on_confirm end},
 moonraker={call=function(method,parameters)
  assert(method=='printer.ad5x_setup.control')
  requests[#requests+1]=parameters
  return {}
 end},
}
local locale=require('locales.pt')
local function T(k,...)return select('#',...)>0 and locale[k]:format(...) or locale[k]end
local refresh=require('maintenance')(T,function()return ready end,function()return ready end,
 function()return s end,function(gcode)commands[#commands+1]=gcode;return true end)
events.motion()
assert(open=='brasa__motion' and #commands==0)
events.motion_jog('Y+')
assert(confirmation and #commands==0)
confirmation()
assert(commands[1]:find('G1 Y100.100 F1800',1,true) and commands[1]:find('RESTORE_GCODE_STATE',1,true))
events.motion_step('3')
events.motion_jog('Z-')
assert(commands[2]:find('G1 Z0.000 F300',1,true))
s.gcode_move.gcode_position[3]=1
events.motion_jog('Z-')
assert(#commands==2,'Negative Z must be blocked')
events.motion_home()
s.print_stats.state='printing'
confirmation()
assert(#commands==2,'Guard must be repeated when the user confirms')
s.print_stats.state='complete'
events.calibration()
events.cal_start('mesh')
assert(#requests==0)
confirmation()
assert(requests[1].step=='mesh' and requests[1].action=='start')
s.ad5x_setup={state='running',step='mesh',action='heating',progress=.25,
              message='Heating: bed 52/60 C, nozzle 140/140 C'}
refresh()
assert(drawn['Em andamento · 25%'] and drawn['Mesa 52/60 °C    ·    Bico 140/140 °C'] and progress_width==162)
events.cal_abort()
assert(requests[2].action=='abort')
s.ad5x_setup={state='done',step='mesh',pending_save=true}
events.cal_accept()
confirmation()
assert(requests[3].step=='finish')
s.ad5x_setup={state='waiting_user',step='zoffset'}
events.cal_adjust('down')
assert(requests[4].delta==-.01)
s.ad5x_setup.prompt='clear_bed'
events.cal_adjust('up')
assert(#requests==4)
events.cal_accept()
assert(requests[5].action=='accept')
print('PASS: motion bounds, blocked print races, calibration, save, abort and Z-offset guards')
