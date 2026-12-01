-- SPDX-License-Identifier: GPL-3.0-or-later
local M = {}
M.materials = {'PLA','PETG','TPU','ABS','ASA','SILK','PLA-CF','PETG-CF','PA','PC'}
M.colors = {{'white','FFFFFF'},{'black','000000'},{'red','FF0000'},{'brown','804000'},{'beige','D9BA8C'},{'blue','0066FF'},{'green','00A651'},{'yellow','FFFF00'},{'orange','FF8000'},{'purple','8000C0'},{'pink','FF80B5'},{'gray','808080'},{'silver','C0C0C0'},{'gold','D4AF37'},{'navy','153A66'},{'transparent','F3EEE3'}}
M.steps = {'phase_home','phase_bed','phase_nozzle','phase_soak','phase_clean','phase_zcheck','phase_mesh','phase_purge','phase_print'}
local ifs_phase = {
 homing_printer='phase_home',homing='ifs_phase_homing',selecting='ifs_phase_selecting',
 heating='phase_nozzle',cutting='ifs_phase_cutting',unloading='ifs_phase_unloading',
 feeding='ifs_phase_feeding',purging='phase_purge',priming='ifs_phase_priming',
}
local function slot_number(slot)
 return type(slot)=='number' and slot>=1 and slot<=4 and slot%1==0 and slot or nil
end
function M.ifs_stage(ifs)
 local phase=ifs.phase
 local target=slot_number(ifs.target_channel)
 local active=slot_number(ifs.activity_channel)
 local key=ifs_phase[phase] or 'ifs_busy'
 local slot=active or target
 -- During a swap the cutter and feeder can still be working on the old slot.
 if phase=='cutting' or phase=='unloading' then
  slot=active or slot_number(ifs.channel) or (ifs.operation~='swap' and target or nil)
 end
 if phase=='unloading' and ifs.operation=='eject' and target and type(ifs.channel)=='number' and ifs.channel~=target then
  key='ifs_phase_ejecting'
  slot=target
 end
 return key,slot
end
function M.ifs_presence(ifs,slot)
 if ifs.connected~=true or type(ifs.loaded_channels)~='table' then return nil end
 for _,channel in ipairs(ifs.loaded_channels) do
  if channel==slot then return true end
 end
 return false
end
function M.phase(s)
 local p=s.print_stats or {};local state=p.state
 if state=='complete' then return 'phase_complete' end
 if state=='cancelled' then return 'phase_cancelled' end
 if state=='error' then return 'phase_error' end
 if state=='paused' then return 'paused' end
 if state~='printing' then return 'phase_idle' end
 local msg=((s.display_status or {}).message or ''):lower()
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
 if (p.info or {}).current_layer and p.info.current_layer>0 then return 'phase_print' end
 if msg=='' then return 'phase_prepare' end
 if msg:find('print',1,true) then return 'phase_print' end
 return 'phase_unknown'
end
function M.thumbnail(filename, metadata)
 if type(filename)~='string' or filename:sub(1,1)=='/' or filename:find('\\',1,true) then return nil end
 local dir=filename:match('^(.*)/') or ''
 local best=nil
 for _,t in ipairs(metadata.thumbnails or {}) do
  if type(t.relative_path)=='string' and (t.width or 0)<=512 and (t.height or 0)<=512 and
     (t.size or 0)<=524288 and t.relative_path:lower():match('%.png$') and
     (not best or (t.width or 0)>(best.width or 0)) then best=t end
 end
 if not best or best.relative_path:sub(1,1)=='/' then return nil end
 local path=(dir~='' and dir..'/' or '')..best.relative_path
 local parts={}
 for part in path:gmatch('[^/]+') do
  if part=='..' or part:find('\\',1,true) or part:find('[%z\1-\31]') then return nil end
  if part~='.' then parts[#parts+1]=part end
 end
 local uri='A:/data/ad5x/printer_data/gcodes/'..table.concat(parts,'/')
 if #uri>1000 then return nil end
 return uri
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
  local ending,space=0,nil
  for offset in utf8.codes(text) do
   local prefix=text:sub(1,offset-1)
   if helix.ui.text_width(prefix..suffix,font)>width then break end
   ending=offset-1
   if text:sub(offset,offset)==' ' then space=ending end
  end
  if row<rows and space and space>0 then ending=space end
  lines[row]=text:sub(1,ending)..suffix
  text=text:sub(ending+1):gsub('^ +','')
 end
 return table.concat(lines,'\n')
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
