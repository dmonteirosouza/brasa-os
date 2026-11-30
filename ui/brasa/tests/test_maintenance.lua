local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,commands,requests={}, {}, {}
local confirmation
local s={
 print_stats={state='complete'},ifs={busy=false},virtual_sdcard={is_active=false},
 toolhead={homed_axes='xyz',position={100,100,10},axis_minimum={-20,-20,-10},axis_maximum={225,232,230}},
 gcode_move={gcode_position={100,100,10},absolute_coordinates=true},
 ad5x_setup={state='idle'},
 extruder={temperature=139.4,target=140},
 heater_bed={temperature=52.3,target=60},
}
local open
local ready=true
local surfaces,timers={},{}
local drawn,progress_width={}
local canvas={
 rect=function(_,_,y,w)if y==79 or y==105 then progress_width=w end end,
 circle=function()end,line=function()end,
 text=function(_,_,_,value)drawn[value]=true end,
 clear=function()drawn={};progress_width=nil end,
 commit=function()end,
}
helix={
 canvas=function()return canvas end,
 ui={on=function(name,fn) events[name]=fn end,text_width=function(text)return #text*8 end,
     overlay=function(name,args)open=name;surfaces[name]=args;return {}end,toast=function()end,
     confirm=function(_,_,opts)confirmation=opts.on_confirm end},
 timer={after=function(_,callback)
  local timer={fire=callback}
  function timer:cancel()self.cancelled=true end
  timers[#timers+1]=timer
  return timer
 end},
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
assert(drawn['Passo por toque'] and drawn['100,00 mm'] and drawn['0,1 mm'])
locale=require('locales.en')
refresh()
assert(drawn['Step per tap'] and drawn['100.00 mm'] and drawn['0.1 mm'])
locale=require('locales.pt')
refresh()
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
assert(open=='brasa__cal_run' and requests[1].step=='mesh' and requests[1].action=='start')
s.ad5x_setup={state='running',step='mesh',action='heating',progress=.25,
              message='Heating: bed 52/60 C, nozzle 140/140 C'}
refresh()
assert(drawn['Em andamento · 25%'] and drawn['Mesa 52,3 °C · alvo 60 °C']
       and drawn['Bico 139,4 °C · alvo 140 °C'] and progress_width==162)
s.extruder.temperature=139.8
refresh()
assert(drawn['Bico 139,8 °C · alvo 140 °C'] and not drawn['Bico 139,4 °C · alvo 140 °C'])
locale=require('locales.en')
refresh()
assert(drawn['Nozzle 139.8 °C · target 140 °C'] and drawn['Bed 52.3 °C · target 60 °C'])
locale=require('locales.pt')
events.cal_abort()
assert(requests[2].action=='abort')
s.ad5x_setup={state='done',step='mesh',pending_save=true}
events.cal_primary()
confirmation()
assert(requests[3].step=='finish')
s.ad5x_setup={state='waiting_user',step='zoffset',action='printing_patch',zoffset=.1}
refresh()
assert(drawn['- 0,01 mm'] and drawn['+ 0,01 mm'] and not drawn['Altura Z atual 0,100 mm. Confira a amostra.'])
assert(not drawn['Confirmar altura'])
events.cal_primary()
assert(#requests==3,'The offset cannot be accepted while the sample is printing')
events.cal_left('down')
assert(requests[4].delta==-.01)
s.ad5x_setup.prompt='clear_bed'
events.cal_left('up')
assert(#requests==4)
events.cal_primary()
assert(requests[5].action=='accept')
assert(drawn['Confirmando…'])
events.cal_primary()
assert(#requests==5,'The bed confirmation must only be sent once per request')

local plan=require('calibration_plan')
local measuring={state='running',step='mesh',action='probing',step_started=2,progress=.35}
local rows=plan.timeline(measuring,plan.observe(nil,measuring))
assert(rows[1].state=='optional' and rows[2].state=='done' and rows[4].state=='done')
assert(rows[5].state=='running' and rows[6].state=='todo','An active probe must have a following step')
local after_timeout={state='done',step='zoffset',message='Saved; remove the test print from the bed'}
assert(plan.timeline(after_timeout)[5].state=='waiting','A timeout does not confirm removal')
local cleared={state='done',step='zoffset',prompt='clear_bed',message='Z offset saved',pending_save=true}
assert(plan.timeline(cleared)[5].state=='done','A stale prompt must not mark a completed cleanup as pending')
s.ad5x_setup=cleared
refresh()
assert(drawn['Aplicar e reiniciar'] and not drawn['Mesa limpa'] and not drawn['Confirmando…'])

-- Start a new complete run with an older, already completed PID result.
surfaces.brasa__cal_run.on_close()
s.ad5x_setup={state='done',step='pid',step_started=4,pending_save=true}
events.cal_start('full')
confirmation()
assert(#requests==6 and requests[6].step=='pid')
refresh()
assert(#timers==0,'An older completed PID must not advance the routine')
local function status(step,state,stamp,action,prompt)
 s.ad5x_setup={step=step,state=state,step_started=stamp,progress=state=='done' and 1 or .5,
              pending_save=true,action=action,prompt=prompt}
 refresh()
end
status('pid','running',5,'pid_bed')
assert(drawn['Calibração completa'] and drawn['Calibrar aquecimento da mesa'])
status('pid','done',5)
assert(#timers==1 and #requests==6)
timers[1].fire()
assert(requests[7].step=='mesh')
status('mesh','running',6,'probing')
assert(drawn['Medir a altura da mesa'] and drawn['A fazer'])
status('mesh','done',6)
assert(#timers==2)
surfaces.brasa__cal_run.on_close()
assert(timers[2].cancelled)
timers[2].fire()
assert(#requests==7,'Closing the timeline must prevent the next automatic start')
events.cal_review()
events.cal_left('down')
assert(requests[8].step=='shaper')
status('shaper','running',7,'shaper_x')
status('shaper','done',7)
timers[3].fire()
assert(requests[9].step=='zoffset')
status('zoffset','waiting_user',8,'waiting')
events.cal_primary()
assert(requests[10].action=='accept')
status('zoffset','waiting_user',8,'waiting','clear_bed')
events.cal_primary()
assert(requests[11].action=='accept')
status('zoffset','done',8)
assert(#requests==11 and drawn['Concluída · 100%'],'Finishing the routine must not save or restart on its own')
events.cal_primary()
confirmation()
assert(requests[12].step=='finish')

surfaces.brasa__cal_run.on_close()
status('finish','done',9)
events.cal_start('full')
confirmation()
status('pid','running',10,'pid_nozzle')
status('pid','failed',10)
assert(#timers==3 and #requests==13,'A failed calibration must never start the next step')
print('PASS: motion guards, complete calibration order, live timeline, pause, failure, Z prompts and explicit save')
