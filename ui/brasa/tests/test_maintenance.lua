local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local events,commands,requests={}, {}, {}
local confirmation,fail_rpc,refresh_state,refresh_action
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
 circle=function()end,line=function()end,arc=function()end,polyline=function()end,
 text=function(_,_,_,value,opts)drawn[value]=opts.color end,
 clear=function()drawn={};progress_width=nil end,
 commit=function()end,
}
helix={
 canvas=function(name)
  if name=='cal_timeline' then
   return setmetatable({clear=function()end,rect=function()end},{__index=canvas})
  end
  return canvas
 end,
 ui={on=function(name,fn) events[name]=fn end,text_width=function(text)return #text*8 end,
     overlay=function(name,args)open=name;surfaces[name]=args;return {}end,toast=function()end},
 timer={after=function(ms,callback)
  if ms==1 then callback();return end
  local timer={fire=callback}
  function timer:cancel()self.cancelled=true end
  timers[#timers+1]=timer
  return timer
 end},
 moonraker={call=function(method,parameters)
  assert(method=='printer.ad5x_setup.control')
  requests[#requests+1]=parameters
  if not fail_rpc then return {} end
 end},
}
local locale=require('locales.pt')
local function T(k,...)return select('#',...)>0 and locale[k]:format(...) or locale[k]end
local refresh,open_calibration=require('maintenance')(T,function()return ready end,function()
 if refresh_state then s.ad5x_setup=refresh_state;refresh_state=nil end
 local action=refresh_action
 refresh_action=nil
 if action then action() end
 return ready
end,
 function()return s end,function(gcode)commands[#commands+1]=gcode;return true end,
 function(_,_,opts)confirmation=opts.on_confirm end)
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
events.motion_home()
s.ad5x_resume={recovery={filename='cupom.gcode',stage='bed'}}
confirmation()
assert(#commands==2,'Recovery must block homing before the SD job starts')
s.ad5x_resume=nil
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
assert(drawn['- 0,01 mm'] and drawn['+ 0,01 mm'])
assert(not drawn['Confirmar Z'] and not drawn['Nova amostra'])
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
local function status(step,state,stamp,action,prompt,sample,offset)
 s.ad5x_setup={step=step,state=state,step_started=stamp,progress=state=='done' and 1 or .5,
              pending_save=true,action=action,prompt=prompt,action_arg=sample,zoffset=offset}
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
status('zoffset','waiting_user',8,'printing_patch',nil,1,.1)
status('zoffset','waiting_user',8,'waiting',nil,0,.08)
assert(drawn['Amostra 1 · Z atual 0,080 mm. Confira a primeira camada.'] and drawn['Nova amostra']=='text')
refresh_action=function()events.cal_primary('left')end
events.cal_primary('left')
assert(requests[10].step=='zoffset' and requests[10].action=='start')
assert(#requests==10,'A second tap during the asynchronous status check must not submit a repeat')
assert(drawn['Preparando outra amostra…'] and drawn['Confirmar Z']=='text_muted')
events.cal_primary('left')
events.cal_primary('right')
events.cal_left('down')
assert(#requests==10,'Only one repeat can be sent while waiting for the printer')
status('zoffset','waiting_user',8,'printing_patch',nil,2,.08)
assert(drawn['Imprimindo amostra 2 · Z 0,080 mm'] and not drawn['Confirmar Z'])
status('zoffset','waiting_user',8,'waiting',nil,0,.08)
events.cal_primary('right')
assert(requests[11].action=='accept')
events.cal_left('down')
events.cal_primary('left')
assert(#requests==11,'Accepting the offset must lock adjustments and reprints')
status('zoffset','waiting_user',8,'waiting','clear_bed')
assert(drawn['Retire as amostras da mesa.'] and drawn['Retirar as amostras'] and drawn['Mesa limpa'])
events.cal_primary('right')
assert(#requests==11,'A second tap on Accept Z must not confirm cleanup')
events.cal_primary('left')
assert(requests[12].action=='accept')
status('zoffset','done',8)
assert(#requests==12 and drawn['Concluída · 100%'],'Finishing the routine must not save or restart on its own')
events.cal_primary()
confirmation()
assert(requests[13].step=='finish')

surfaces.brasa__cal_run.on_close()
status('finish','done',9)
events.cal_start('full')
confirmation()
status('pid','running',10,'pid_nozzle')
status('pid','failed',10)
assert(#timers==3 and #requests==14,'A failed calibration must never start the next step')

surfaces.brasa__cal_run.on_close()
events.cal_start('zoffset')
confirmation()
assert(requests[15].step=='zoffset')
status('zoffset','waiting_user',11,'waiting',nil,0,.08)
events.cal_primary('left')
assert(#requests==15 and drawn['Nova amostra']=='text_muted',
       'Do not repeat after attaching mid-run with no known patch position')
status('zoffset','waiting_user',11,'printing_patch',nil,4,.08)
status('zoffset','waiting_user',11,'waiting',nil,0,.08)
fail_rpc=true
events.cal_primary('left')
fail_rpc=false
assert(#requests==16 and drawn['Nova amostra']=='text','Failed requests should allow a fresh attempt')
events.cal_primary('left')
assert(requests[17].action=='start')
status('zoffset','waiting_user',11,'printing_patch',nil,5,.08)
status('zoffset','waiting_user',11,'waiting',nil,0,.08)
events.cal_primary('left')
assert(#requests==17 and drawn['Z 0,080 mm · Limite de 5 amostras atingido.'])
assert(drawn['Nova amostra']=='text_muted' and drawn['Confirmar Z']=='text')
locale=require('locales.en')
refresh()
assert(drawn['Z 0.080 mm · Limit of 5 samples reached.'] and drawn['New sample']=='text_muted')
status('zoffset','waiting_user',12,'printing_patch',nil,1,.08)
status('zoffset','waiting_user',12,'waiting',nil,0,.08)
assert(drawn['Sample 1 · Current Z 0.080 mm. Check the first layer.'])
events.cal_primary('left')
assert(requests[18].action=='start')
ready=false
refresh()
ready=true
refresh()
assert(drawn['New sample']=='text_muted' and drawn['Accept Z']=='text',
       'After losing the patch position, allow accepting its offset without risking overlap')
events.cal_primary('left')
assert(#requests==18)
status('zoffset','waiting_user',12,'printing_patch',nil,2,.08)
status('zoffset','waiting_user',12,'waiting',nil,0,.08)
refresh_state={step='zoffset',state='done',step_started=12,pending_save=true}
events.cal_primary('left')
assert(#requests==18,'A changed session must not be started by a stale repeat button')
surfaces.brasa__cal_run.on_close()
for _,step in ipairs({'pid','shaper','finish'}) do
 local before=#requests
 s.ad5x_setup={state='idle',pending_save=step=='finish'}
 events.cal_start(step)
 assert(#requests==before,'An isolated calibration requires confirmation')
 confirmation()
 assert(#requests==before+1 and requests[#requests].step==step and requests[#requests].action=='start')
 if step~='finish' then surfaces.brasa__cal_run.on_close() end
end
s.ad5x_setup={state='idle'}
local before_motion=#commands
events.motion_disable()
assert(#commands==before_motion)
s.print_stats.state='printing';confirmation()
assert(#commands==before_motion,'An old motor confirmation must not disable motors during a print')
s.print_stats.state='complete'
events.motion_disable();confirmation()
assert(#commands==before_motion+1 and commands[#commands]=='M84')
s.gcode_move.gcode_position[3]=10
events.motion_step('1')
events.motion_jog('X+')
assert(#commands==before_motion+1,'Disabling motors must require confirmation again')
confirmation()
assert(commands[#commands]:find('G1 X100.100 F1800',1,true))
events.motion_step('2')
for _,case in ipairs({{'X-','G1 X99.000 F1800'},{'Y-','G1 Y99.000 F1800'},{'Z+','G1 Z11.000 F300'}}) do
 local before=#commands
 events.motion_jog(case[1])
 assert(#commands==before+1 and commands[#commands]:find(case[2],1,true))
end
surfaces.brasa__calibration.on_close()
s.extruder.target,s.heater_bed.target=0,0
local returned=false
local before_check=#requests
assert(open_calibration(function()returned=true end,'selfcheck'))
timers[#timers].fire()
assert(confirmation and #requests==before_check,'Onboarding must wait for an explicit self-check confirmation')
s.heater_bed.target=60;confirmation()
assert(#requests==before_check,'The self-check cannot change heaters running for a different task')
s.heater_bed.target=0;events.cal_start('selfcheck');confirmation()
assert(#requests==before_check+1 and requests[#requests].step=='selfcheck')
status('selfcheck','running',13,'checking')
status('selfcheck','running',13,'fan_test')
status('selfcheck','done',13)
surfaces.brasa__cal_run.on_close()
surfaces.brasa__calibration.on_close('user')
assert(returned,'Closing calibration returns to onboarding')
print('PASS: movement, calibration order, live stages, repeat samples, prompt guards and explicit save')
