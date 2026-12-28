-- SPDX-License-Identifier: GPL-3.0-or-later
local model=require('model')
local M={}

local caption={todo='cal_todo',unknown='no_data',optional='cal_optional',skipped='stage_skipped',done='cal_done',running='stage_running',
 waiting='cal_waiting_short',paused='paused',failed='cal_failed',aborted='cal_aborted'}
local tones={done='success',running='secondary',waiting='warning',paused='warning',
 failed='danger',aborted='warning'}
local print_labels={
 phase_home='cal_phase_home',phase_bed='stage_heat_bed',phase_nozzle='stage_heat_nozzle',
 phase_soak='stage_soak',phase_clean='cal_phase_cleaning',phase_zcheck='cal_phase_check_patch',
 phase_mesh='cal_mesh',phase_purge='stage_purge',phase_print='stage_print_layers',
}

function M.row(canvas,T,label,state,x,y,width,compact)
 local accent=tones[state] or 'text_muted'
 local font=compact and 'xs' or 'small'
 local mid=y+11
 local active=state=='running' or state=='waiting' or state=='paused'
 if active then
  canvas:rect(x,y,width,22,{fill='elevated_bg',radius=6})
 end
 if state=='done' then
  canvas:line(x+4,mid,x+7,mid+3,{color=accent,width=2})
  canvas:line(x+7,mid+3,x+12,mid-3,{color=accent,width=2})
 elseif active then
  canvas:circle(x+8,mid,4,{fill=accent})
 else
  canvas:circle(x+8,mid,4,{fill='card_bg',border=accent,border_width=1})
 end
 local status=T(caption[state])
 local right=x+width-7-helix.ui.text_width(status,'xs')
 canvas:text(right,y+3,status,{font='xs',color=accent})
 local left=x+22
 local title,available=T(label),right-left-7
 if not compact and helix.ui.text_width(title,font)>available then font='xs' end
 title=model.title_lines(title,available,1,font)
 canvas:text(left,y+(font=='xs' and 3 or 1),title,{font=font,
              color=(state=='todo' or state=='unknown' or state=='optional') and 'text_muted' or 'text'})
end

-- Keep screen opening and status callbacks within HelixScreen's Lua budget.
-- The canvas retains the previous list until every row of the new one is ready.
function M.renderer(canvas,T,guide_width)
 local current
 return function(rows,guide)
  current=rows
  local index=1
  local function draw()
   if rows~=current then return end
   if index==1 then canvas:clear() end
   for i=index,math.min(index+2,#rows) do
    local r=rows[i]
    M.row(canvas,T,r.label,r.state,r.x,r.y,r.width,r.compact)
   end
   index=index+3
   if index<=#rows then helix.timer.after(1,draw)
   else
    if guide then
     local last=rows[#rows]
     local y=last and last.y+30 or 8
     canvas:rect(0,y,guide_width,62,{fill='elevated_bg',radius=8})
     local text=model.title_lines(T(guide),guide_width-24,3,'xs')
     canvas:text(12,y+8,text,{font='xs',color='text'})
    end
    canvas:commit()
   end
  end
  helix.timer.after(1,draw)
 end
end

function M.refill_rows(detail)
 local rows,current={},nil
 for i,step in ipairs(model.refill_steps) do
  if detail.step==step then current=i;break end
 end
 if not current or detail.blocked=='tube' and (detail.from_slot or 0)==0 then return rows end
 for i,step in ipairs(model.refill_steps) do
  local active=i==current
  rows[#rows+1]={label='refill_step_'..step,state=active and
                (detail.blocked=='active' and 'running' or 'failed') or i<current and 'done' or 'todo'}
 end
 return rows
end

local function matches(phase,key)
 return phase==key or phase=='phase_both' and (key=='phase_bed' or key=='phase_nozzle')
end

function M.record_print_phase(observed,phase)
 for _,key in ipairs(model.steps) do
  if matches(phase,key) then observed[key]=true end
 end
end

function M.print_rows(observed,current,previous,state,soak)
 local focus=state=='printing' and current or previous
 local active=({printing='running',paused='paused',cancelled='aborted',error='failed'})[state]
 local complete=state=='complete'
 local rows={}
 for i,key in ipairs(model.steps) do
  local done=observed[key] or complete and key=='phase_print'
  local row_state=active and matches(focus,key) and active or done and 'done' or complete and 'unknown' or 'todo'
  if key=='phase_soak' and (current=='phase_print' or observed.phase_print or complete) then
   if soak=='skipped' then row_state='skipped'
   elseif soak=='done' or done then row_state='done'
   elseif row_state=='todo' then row_state='unknown' end
  end
  rows[i]={label=print_labels[key],state=row_state}
 end
 return rows
end

function M.recovery_rows(recovery,state)
 local rows={}
 local pending=false
 local current=({recovering='running',printing='running',paused='paused',
                 cancelled='aborted',error='failed'})[state]
 for _,step in ipairs(recovery.steps or {}) do
  local label=model.recovery_steps[step]
  if label then
   local active=step==recovery.stage
   local status='todo'
   if state=='complete' then status='done'
   elseif current and active then status=current
   elseif current and not pending then status='done' end
   pending=pending or active
   rows[#rows+1]={label=label,state=status}
  end
 end
 return rows
end

return M
