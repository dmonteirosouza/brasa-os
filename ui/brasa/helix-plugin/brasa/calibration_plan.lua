-- SPDX-License-Identifier: GPL-3.0-or-later
-- Kiln ad5x_setup actions in execution order. Home and filament loading
-- only run when the firmware needs them.
local M={}
M.sequence={'pid','mesh','shaper','zoffset'}
-- One spot per patch before Kiln's PATCH_SPOTS cycles back to the center.
M.sample_limit=5
M.names={selfcheck='cal_selfcheck',pid='cal_pid',mesh='cal_mesh',shaper='cal_shaper',zoffset='cal_zoffset',soak='bed_soak_title',finish='cal_save'}
M.stages={
 selfcheck={{'checking'},{'fan_test'},{'home'},{'heater_test'},{'results'}},
 pid={{'home',true},{'pid_nozzle'},{'pid_bed'},{'results'}},
 mesh={{'home',true},{'heating'},{'cleaning'},{'home_z'},{'probing'},{'results'}},
 shaper={{'home',true},{'shaper_x'},{'shaper_y'},{'results'}},
 zoffset={{'filament',true},{'prepare_patch'},{'printing_patch'},{'check_patch'},{'remove_patch'},{'results'}},
 soak={{'home'},{'soak_nozzle_heating'},{'soak_nozzle_wait'},{'soak_bed_heating'},{'probing'},{'results'}},
 finish={{'results'}},
}

function M.active(setup)
 return setup.state=='running' or setup.state=='waiting_user'
end

function M.sample_on_bed(setup)
 return M.clear_bed_prompt(setup) or setup.step=='zoffset' and (setup.state=='done'
        and (setup.message or ''):find('remove the test print',1,true))
end

function M.clear_bed_prompt(setup)
 return setup.step=='zoffset' and setup.prompt=='clear_bed'
        and (setup.state=='waiting_user' or setup.state=='failed' or setup.state=='aborted')
end

function M.review_sample(setup)
 return setup.step=='zoffset' and setup.state=='waiting_user'
        and setup.action=='waiting' and not setup.prompt
end

local function action_stage(setup)
 local action=setup.action
 if setup.step=='zoffset' then
  if M.clear_bed_prompt(setup) then return 'remove_patch' end
  if action=='loading' or action=='finding_slot' then return 'filament' end
  if action=='printing_patch' then return 'printing_patch' end
  if action=='waiting' then return 'check_patch' end
  -- The offset is saved before the prompt to remove the test patch.
  if action=='saving' then return 'check_patch' end
  if action and action~='' then return 'prepare_patch' end
 elseif action=='homing' then
  if setup.step=='mesh' and (setup.message=='Homing Z' or (tonumber(setup.progress) or 0)>=.32) then
   return 'home_z'
  end
  return 'home'
 elseif action=='saving' then
  return 'results'
 end
 return action
end

function M.observe(previous,setup)
 if not previous or previous.step~=setup.step or previous.start~=setup.step_started then
  previous={step=setup.step,start=setup.step_started,seen={}}
 end
 if M.active(setup) then
  local action=action_stage(setup)
  if action=='printing_patch' then
   local sample=tonumber(setup.action_arg)
   if sample and sample>=1 then previous.sample=math.max(previous.sample or 0,sample) end
  end
  for i,stage in ipairs(M.stages[setup.step] or {}) do
   if stage[1]==action then previous.current=i;previous.seen[i]=true end
  end
 end
 return previous
end

function M.timeline(setup,observation)
 local items={}
 local current=observation and observation.current
 for i,stage in ipairs(M.stages[setup.step] or {}) do
  local state='todo'
  if stage[1]=='remove_patch' and M.sample_on_bed(setup) then
   state='waiting'
  elseif i==current and M.active(setup) then
   state=setup.state=='waiting_user' and setup.action~='printing_patch' and 'waiting' or 'running'
  elseif i==current and (setup.state=='failed' or setup.state=='aborted') then
   state=setup.state
  elseif stage[2] and not (observation and observation.seen[i]) then
   state='optional'
  elseif setup.state=='done' or (current and i<current) then
   state='done'
  end
  items[i]={key='cal_phase_'..stage[1],state=state}
 end
 return items
end

return M
