-- Check fixed labels, progress states and spacing in the two layouts.
local root=os.getenv('BRASA_ROOT') or 'ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
helix={ui={text_width=function(text,font)
 return assert(utf8.len(text))*(font=='xs' and 6 or 8)
end}}
local timeline=require('timeline')
local plan=require('calibration_plan')
local seen={}
local rows=timeline.print_rows(seen,'phase_both','phase_both','printing')
assert(rows[1].state=='todo' and rows[2].state=='running' and rows[3].state=='running')
timeline.record_print_phase(seen,'phase_both')
rows=timeline.print_rows(seen,'paused','phase_print','paused')
assert(rows[2].state=='done' and rows[3].state=='done' and rows[4].state=='todo')
assert(rows[9].state=='paused' and rows[9].label=='stage_print_layers')
assert(timeline.print_rows(seen,nil,'phase_print','error')[9].state=='failed')
assert(timeline.print_rows(seen,nil,'phase_purge','cancelled')[8].state=='aborted')
timeline.record_print_phase(seen,'phase_print')
assert(timeline.print_rows(seen,nil,'phase_print','complete')[9].state=='done')
local after_restart=timeline.print_rows({},nil,nil,'complete')
assert(after_restart[1].state=='unknown' and after_restart[9].state=='done')
assert(timeline.print_rows({},'phase_print',nil,'printing','skipped')[4].state=='skipped')
assert(timeline.print_rows({},'phase_print',nil,'printing','done')[4].state=='done')
assert(timeline.print_rows({},'phase_print',nil,'printing')[4].state=='unknown')
assert(timeline.print_rows({},'phase_soak',nil,'printing','waiting')[4].state=='running')

local texts,lines,circles,highlights
local canvas={
 text=function(_,x,y,value,style)
  assert(type(style.color)=='string')
  texts[#texts+1]={x=x,value=value,font=style.font}
 end,
 line=function()lines=lines+1 end,
 circle=function(_,x,y,radius,style)
  assert(x==8 and y==11 and radius==4)
  circles[#circles+1]=style
 end,
 rect=function()highlights=highlights+1 end,
}

for _,locale in ipairs({'pt','en'}) do
 local strings=require('locales.'..locale)
 local function T(key)return assert(strings[key],key)end
 local function check(label,state,width,compact)
  texts,lines,circles,highlights={},0,{},0
  timeline.row(canvas,T,label,state,0,0,width,compact)
  local active=state=='running' or state=='paused' or state=='waiting'
  if state=='done' then
   assert(lines==2 and #circles==0,'Completed steps use only a checkmark')
  else
   assert(lines==0 and #circles==1,'Each unfinished step uses a single circle')
   assert((circles[1].border==nil)==active,'Only the current step uses a filled circle')
   assert((circles[1].fill~='card_bg')==active)
  end
  assert(highlights==(active and 1 or 0))
  assert(#texts==2 and texts[2].x==22)
  assert(texts[2].value==T(label),'Truncated title: '..texts[2].value)
  local right=texts[1].x+helix.ui.text_width(texts[1].value,texts[1].font)
  assert(right==width-7 and texts[2].x+helix.ui.text_width(texts[2].value,texts[2].font)<texts[1].x)
 end
 for _,row in ipairs(rows) do
  for _,state in ipairs({'todo','unknown','running','done','paused','failed','aborted'}) do
   check(row.label,state,255,false)
  end
 end
 check('stage_soak','skipped',255,false)
 local recovery={stage='park',steps={'bed','home','park','nozzle','return','printing'}}
 local restore=timeline.recovery_rows(recovery,'recovering')
 assert(#restore==6 and restore[1].state=='done' and restore[3].state=='running'
        and restore[3].label=='recover_park'
        and restore[4].state=='todo','The nozzle moves to the bin before heating')
 for _,row in ipairs(restore) do check(row.label,row.state,255,false) end
 recovery.stage='printing'
 local restarted=timeline.recovery_rows(recovery,'printing')
 assert(restarted[5].state=='done' and restarted[6].state=='running')
 for _,row in ipairs(restarted) do check(row.label,row.state,255,false) end
 local refill=timeline.refill_rows({step='purge',blocked='active',from_slot=1,to_slot=4})
 assert(#refill==6 and refill[3].state=='done' and refill[4].state=='running' and refill[5].state=='todo')
 for _,row in ipairs(refill) do check(row.label,row.state,255,false) end
 local failed=timeline.refill_rows({step='clear',blocked='tail',from_slot=1,to_slot=4})
 assert(failed[2].state=='failed' and failed[3].state=='todo')
 assert(#timeline.refill_rows({step='pause',blocked='tube',from_slot=0})==0)
 for _,step in ipairs(plan.sequence) do
  local label=step=='shaper' and 'stage_vibration' or plan.names[step]
  for _,state in ipairs({'todo','optional','running','waiting','done'}) do check(label,state,234,true) end
  for _,stage in ipairs(plan.stages[step]) do
   check('cal_phase_'..stage[1],'running',392,false)
  end
 end
end
print('PASS: shared timeline, fixed PT/EN labels, markers and aligned statuses')
