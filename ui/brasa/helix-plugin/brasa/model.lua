-- SPDX-License-Identifier: GPL-3.0-or-later
local M = {}
local calibration_active=require('calibration_plan').active
M.materials = {'PLA','PETG','TPU','ABS','ASA','SILK','PLA-CF','PETG-CF','PA','PC'}
M.colors = {{'white','FFFFFF'},{'black','000000'},{'red','FF0000'},{'brown','804000'},{'beige','D9BA8C'},{'blue','0066FF'},{'green','00A651'},{'yellow','FFFF00'},{'orange','FF8000'},{'purple','8000C0'},{'pink','FF80B5'},{'gray','808080'},{'silver','C0C0C0'},{'gold','D4AF37'},{'navy','153A66'},{'transparent','F3EEE3'}}
M.steps = {'phase_home','phase_bed','phase_nozzle','phase_soak','phase_clean','phase_zcheck','phase_mesh','phase_purge','phase_print'}
M.recovery_steps={bed='recover_bed',home='recover_home',park='recover_park',nozzle='recover_nozzle',
                  purge='recover_purge', ['return']='recover_return',printing='stage_print_layers'}

function M.job(s)
 local live=s.print_stats or {}
 local recovery=(s.ad5x_resume or {}).recovery
 if type(recovery)~='table' or not M.recovery_steps[recovery.stage] or
    type(recovery.filename)~='string' or recovery.filename=='' then return live end
 local warming=recovery.stage~='printing' or live.state=='standby'
 if not warming and live.filename~=recovery.filename then return live end
 local saved=recovery.print_stats or {}
 if warming then live={} end
 local info,previous=live.info or {},saved.info or {}
 return {filename=recovery.filename,state=warming and 'recovering' or live.state,
         total_duration=(saved.total_duration or 0)+(live.total_duration or 0),
         print_duration=(saved.print_duration or 0)+(live.print_duration or 0),
         filament_used=(saved.filament_used or 0)+(live.filament_used or 0),
         info={total_layer=info.total_layer or previous.total_layer,
               current_layer=info.current_layer or previous.current_layer}},recovery
end

M.refill_steps={'pause','clear','load','purge','verify','resume'}

function M.refill(s)
 local state=(s.print_stats or {}).state
 if state~='paused' and state~='printing' then return end
 local ifs=s.ifs or {}
 if type(ifs.refill_status)=='table' then
  local detail=ifs.refill_status
  if detail.blocked=='active' or state=='paused' and
     (detail.blocked=='tail' or detail.blocked=='tube' or detail.blocked=='failed') then
   return detail
  end
  return
 end
 -- Older firmware exposes the same operation and a diagnostic string.
 local note=type(ifs.refill)=='string' and ifs.refill or ''
 local old,new=note:match('^slot ([1-4]) ran out: refilling from slot ([1-4])$')
 if ifs.operation=='refill' or old then
  local step='pause'
  if ifs.phase=='purging' then step=ifs.channel==tonumber(old) and 'clear' or 'purge'
  elseif ifs.phase=='selecting' or ifs.phase=='feeding' then step='load'
  elseif ifs.phase=='unloading' or ifs.phase=='cutting' then step='clear' end
  return {blocked='active',step=step,from_slot=tonumber(old),to_slot=tonumber(new) or ifs.target_channel}
 end
 if state=='paused' then
  if ifs.tube_blocked then return {blocked='tube'} end
  old,new=note:match('^slot ([1-4]) ran out: refill from slot ([1-4]) failed:')
  if old and ifs.error then
   local tail=note:find('filament still in the toolhead',1,true)~=nil
   return {blocked=tail and 'tail' or 'failed',step=tail and 'clear' or 'load',
           from_slot=tonumber(old),to_slot=tonumber(new)}
  end
 end
end

local idle_print_state={standby=true,complete=true,cancelled=true}
local function idle_hardware(s)
 return not (s.virtual_sdcard or {}).is_active
     and not (s.pause_resume or {}).is_paused
     and not calibration_active(s.ad5x_setup or {})
     and not M.ifs_operating(s)
end
function M.ifs_operating(s)
 local ifs=s.ifs or {}
 local refill=ifs.refill_status
 return ifs.busy or (type(ifs.operation)=='string' and ifs.operation~='')
     or type(refill)=='table' and refill.blocked=='active'
end
function M.manual_controls_allowed(s)
 return idle_print_state[M.job(s).state]==true and idle_hardware(s)
end

function M.print_start_block(s)
 local ifs=s.ifs or {}
 if ifs.connected~=true then return 'ifs_offline' end
 if M.manual_controls_allowed(s) then return end
 local recovery=s.ad5x_resume or {}
 if M.job(s).state~='error' or not idle_hardware(s)
     or (s.virtual_sdcard or {}).is_active~=false
     or (s.pause_resume or {}).is_paused~=false or ifs.busy~=false
     or recovery.preparing or recovery.recovery or recovery.interrupted then
  return 'busy_warning'
 end
 if ifs.tube_blocked or ifs.activity=='driver_error' or ifs.error and ifs.error~='' then
  return 'file_retry_ifs'
 end
end

function M.can_edit_material(s)
 return (s.ifs or {}).connected==true
end

function M.can_skip_piece(s)
 local job,recovery=M.job(s)
 local exclusion=s.exclude_object or {}
 return (job.state=='printing' or job.state=='paused') and M.layers_started(s,job,recovery)
    and type(exclusion.objects)=='table' and #exclusion.objects>=2
end
function M.can_save_material(s)
 return M.can_edit_material(s) and not M.ifs_operating(s)
     and not calibration_active(s.ad5x_setup or {}) and M.job(s).state~='recovering'
end

local function preparation_phase(s,msg)
 if msg:find('homing',1,true) then return 'phase_home' end
 if msg:find('heat soak',1,true) then return 'phase_soak' end
 if msg:find('clean',1,true) or msg:find('brush',1,true) then return 'phase_clean' end
 if msg:find('bed mesh',1,true) then return 'phase_mesh' end
 if msg:find('checking z',1,true) then return 'phase_zcheck' end
 if msg:find('purg',1,true) or msg:find('prime line',1,true) or msg:find('loading first',1,true) then return 'phase_purge' end
 local bed=s.heater_bed or {};local nozzle=s.extruder or {}
 local cold_bed=(bed.target or 0)>0 and (bed.temperature or 0)<bed.target-2
 local cold_nozzle=(nozzle.target or 0)>0 and (nozzle.temperature or 0)<nozzle.target-2
 -- Explicit preparation messages own these steps; do not call normal layer
 -- printing "preparing" when a heater briefly falls behind during the print.
 if msg:find('heat',1,true) then
  if cold_bed and cold_nozzle then return 'phase_both' end
  if cold_bed then return 'phase_bed' end
  if cold_nozzle then return 'phase_nozzle' end
  return 'phase_prepare'
 end
end

local function display_message(s)
 return ((s.display_status or {}).message or ''):lower()
end

function M.track_extrusion()
 local filename,previous_position,preparation_position
 local started=false
 return function(s,fresh_motion)
  local p=s.print_stats or {}
  local sd=s.virtual_sdcard or {}
  local position=sd.file_position
  local active=p.state=='printing' or p.state=='paused'
  if not active or p.filename~=filename or
     position and previous_position and position<previous_position then
   filename,previous_position,preparation_position,started=p.filename,nil,nil,false
  end
  if position then previous_position=position end
  if started or p.state~='printing' or not p.filename or p.filename=='' then return started end

  local ifs=s.ifs or {}
  if preparation_phase(s,display_message(s)) or ifs.busy or (ifs.operation or '')~='' then
   preparation_position=position or preparation_position
   return false
  end
  -- The startup macro can extrude at the purge box or on the prime line
  -- while the virtual SD reader is still on the same command.
  local motion=s.motion_report or {}
  if fresh_motion and sd.is_active and position and position>(preparation_position or 0)
     and (motion.live_velocity or 0)>0 and (motion.live_extruder_velocity or 0)>0 then
   started=true
  end
  return started
 end
end

function M.layers_started(s,p,recovery)
 return ((p.info or {}).current_layer or 0)>0 or s.brasa_extruding==true
     or recovery~=nil and (s.virtual_sdcard or {}).is_active==true
end

function M.phase(s)
 local p,recovery=M.job(s)
 local state=p.state
 if state=='complete' then return 'phase_complete' end
 if state=='cancelled' then return 'phase_cancelled' end
 if state=='error' then return 'phase_error' end
 if state=='paused' then return 'paused' end
 if state=='recovering' then return recovery.stage=='printing' and 'resuming_print'
                                or M.recovery_steps[recovery.stage] end
 if state~='printing' then return 'phase_idle' end
 if recovery then return 'phase_print' end
 local msg=display_message(s)
 local preparing=preparation_phase(s,msg)
 if preparing then return preparing end
 if M.layers_started(s,p,recovery) then return 'phase_print' end
 if msg=='' then return 'phase_prepare' end
 if msg:find('print',1,true) then return 'phase_print' end
 return 'phase_unknown'
end
function M.mass(metadata, actual_mm)
 local grams=tonumber(metadata.filament_weight_total)
 if not grams or grams<=0 then
  grams=0
  for _,weight in ipairs(type(metadata.filament_weights)=='table' and metadata.filament_weights or {}) do
   grams=grams+math.max(0,tonumber(weight) or 0)
  end
 end
 if grams<=0 or grams>=math.huge then return nil end
 if actual_mm==nil then return grams end
 local planned=tonumber(metadata.filament_total)
 if planned and planned>0 and actual_mm>=0 then return actual_mm*grams/planned end
end
function M.decimal(number,digits,separator)
 return (('%.'..digits..'f'):format(number):gsub('%.',separator))
end
function M.weight_text(grams, language)
 if not grams then return '—' end
 local text=grams>=1000 and ('%.2f kg'):format(grams/1000) or ('%.2f g'):format(grams)
 return language=='pt' and (text:gsub('%.',',')) or text
end
function M.title_lines(text,width,rows,font)
 local lines={}
 for row=1,rows do
  if helix.ui.text_width(text,font)<=width then
   lines[row]=text
   break
  end
  local suffix=row==rows and '…' or ''
  local ending,boundary=0,nil
  for offset in utf8.codes(text) do
   local prefix=text:sub(1,offset-1)
   if helix.ui.text_width(prefix..suffix,font)>width then break end
   ending=offset-1
   local char=text:sub(offset,offset)
   if char==' ' then
    boundary=ending
   elseif char=='-' and helix.ui.text_width(prefix..char,font)<=width then
    boundary=offset
   end
  end
  if row<rows and boundary and boundary>0 then ending=boundary end
  lines[row]=text:sub(1,ending)..suffix
  text=text:sub(ending+1):gsub('^ +','')
 end
 return table.concat(lines,'\n')
end
function M.button_caption(canvas,x,y,width,height,caption,color,icon_space)
 local inset=icon_space or 0
 local available=width-math.abs(inset)-16
 local font=helix.ui.text_width(caption,'small')<=available and 'small' or 'xs'
 local line_height=font=='small' and 20 or 16
 caption=M.title_lines(caption,available,1,font)
 canvas:text(x+(width+inset-helix.ui.text_width(caption,font))//2,
             y+(height-line_height)//2,caption,{font=font,color=color or 'text'})
end
function M.status_card(canvas,x,y,width,title,detail,kind)
 local warning=kind=='warning'
 local tone=warning and 'warning' or 'secondary'
 local symbol=warning and '!' or kind=='loading' and '…' or 'i'
 canvas:rect(x,y,width,97,{fill='card_bg',border='border',border_width=1,radius=13})
 canvas:rect(x+16,y+16,43,43,{fill=tone,opa=45,radius=11})
 canvas:text(x+16+(43-helix.ui.text_width(symbol,'body'))//2,y+25,symbol,{font='body',color=tone})
 canvas:text(x+71,y+15,M.title_lines(title,width-88,1,'body'),{font='body'})
 canvas:text(x+71,y+42,M.title_lines(detail,width-88,2,'small'),{font='small',color='text_muted'})
end
function M.minutes(minutes)
 if minutes>=60 then return ('%d h %02d min'):format(math.floor(minutes/60),minutes%60) end
 return ('%d min'):format(minutes)
end
function M.duration(seconds,T)
 seconds=tonumber(seconds)
 if not seconds or seconds<0 or seconds>=math.huge then return '—' end
 local minutes=math.floor(seconds/60)
 if minutes>=60 then return M.minutes(minutes) end
 return T('report_duration',minutes,math.floor(seconds%60))
end
function M.utc_date(value,T)
 local stamp=tonumber(value)
 if not stamp or stamp~=stamp or stamp<0 or stamp>=4102444800 then return '—' end
 -- The plugin runtime has no os.date; display the timestamp explicitly in UTC.
 local days=math.floor(stamp/86400)
 local year=1970
 while true do
  local year_days=year%4==0 and (year%100~=0 or year%400==0) and 366 or 365
  if days<year_days then break end
  days=days-year_days
  year=year+1
 end
 local month_days={31,year%4==0 and (year%100~=0 or year%400==0) and 29 or 28,31,30,31,30,31,31,30,31,30,31}
 local month=1
 while days>=month_days[month] do
  days=days-month_days[month]
  month=month+1
 end
 return T('history_date',days+1,month,year,math.floor(stamp/3600)%24,math.floor(stamp/60)%60)
end
return M
