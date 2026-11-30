-- SPDX-License-Identifier: GPL-3.0-or-later
-- Read-only print history. Usage is estimated from each job's recorded metadata.
local model=require('model')

local jobs_per_page=4
local placeholder='A:/data/ad5x/helixscreen/cache/plugins/default/brasa/icons/file-placeholder.png'
local states={
 completed={'history_completed','success'},
 cancelled={'history_cancelled','warning'},
 error={'history_failed','danger'},
 interrupted={'history_interrupted','warning'},
 klippy_shutdown={'history_interrupted','warning'},
 klippy_disconnect={'history_interrupted','warning'},
 in_progress={'printing','primary'},
}
local function filename(job)
 return (job.filename or ''):gsub('[%c]',''):match('[^/]+$') or '—'
end
local function utc_date(value,T)
 local stamp=tonumber(value)
 if not stamp or stamp<0 or stamp>=4102444800 then return '—' end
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
local function metadata(job)
 return type(job.metadata)=='table' and job.metadata or {}
end
local function job_weight(job)
 local used=tonumber(job.filament_used)
 local mass=used and model.mass(metadata(job),used)
 return model.weight_text(mass,helix.settings.get('language') or 'pt')
end

return function(T,preview_thumb)
 local view
 local list=helix.canvas('history_list')
 local jobs,page={},1
 local loading,next_page=false,false
 local function draw(message)
  list:clear()
  for i=1,math.min(#jobs,jobs_per_page) do
   local job=jobs[i]
   local y=(i-1)*72
   local status=states[job.status] or {'no_data','text_muted'}
   list:rect(0,y,676,64,{fill='card_bg',border='border',border_width=1,radius=12})
   list:circle(21,y+23,4,{fill=status[2]})
   list:text(35,y+9,model.title_lines(filename(job),419,1,'small'),{font='small'})
   local subtitle=utc_date(job.start_time,T)..'  ·  '..model.duration(job.total_duration or job.print_duration,T)
   list:text(35,y+37,subtitle,{font='xs',color='text_muted'})
   list:text(470,y+9,T(status[1]),{font='small',color=status[2]})
   list:text(470,y+37,job_weight(job),{font='xs',color='text_muted'})
   list:line(648,y+26,654,y+32,{width=2,color='secondary'})
   list:line(654,y+32,648,y+38,{width=2,color='secondary'})
  end
  if message then
   list:rect(0,0,676,98,{fill='card_bg',border='border',border_width=1,radius=12})
   list:text(20,36,message,{font='body',color='text_muted'})
  end
  list:rect(0,303,154,48,{fill='card_bg',border='border',border_width=1,radius=12})
  list:text(15,316,T('file_previous'),{font='small',color=page>1 and 'text' or 'text_muted'})
  list:rect(522,303,154,48,{fill='card_bg',border='border',border_width=1,radius=12})
  list:text(538,316,T('file_next'),{font='small',color=next_page and 'text' or 'text_muted'})
  local label=T('history_page',page)
  list:text((676-helix.ui.text_width(label,'small'))/2//1,316,label,{font='small',color='text_muted'})
  list:commit()
 end
 local function load(page_number)
  if loading then return end
  local current_view=view
  loading=true
  local reply=helix.moonraker.call('server.history.list',{
   limit=jobs_per_page+1,start=(page_number-1)*jobs_per_page,order='desc',
  })
  loading=false
  if view~=current_view then return end
  local result=reply and (reply.result or reply)
  if not result or type(result.jobs)~='table' then
   if #jobs==0 then draw(T('history_unavailable')) else helix.ui.toast(T('history_unavailable'),'warning') end
   return
  end
  if page_number>1 and #result.jobs==0 then next_page=false;draw();return end
  jobs=result.jobs
  page=page_number
  next_page=#jobs>jobs_per_page
  draw(#jobs==0 and T('history_empty') or nil)
 end
 helix.ui.on('history',function()
  if view or loading then return end
  jobs,page,next_page={},1,false
  view=helix.ui.overlay('brasa__history',{title=T('history_title'),on_close=function() view=nil end})
  if not view then return end
  draw(T('history_loading'))
  load(1)
 end)
 helix.ui.on('history_page',function(arg)
  if not view then return end
  if arg=='previous' and page>1 then load(page-1)
  elseif arg=='next' and next_page then load(page+1) end
 end)
 helix.ui.on('history_job',function(arg)
  local index=tonumber(arg)
  if not view or loading or not index or index<1 or index>jobs_per_page then return end
  local job=jobs[index]
  if not job then return end
  local meta=metadata(job)
  local status=states[job.status] or {'no_data'}
  preview_thumb:set(job.exists and model.thumbnail(job.filename,meta) or placeholder)
  local estimate=tonumber(meta.estimated_time)
  helix.ui.overlay('brasa__history_detail',{
   title=T('history_details'),filename=model.title_lines(filename(job),409,2,'heading'),
   start=utc_date(job.start_time,T),status=T(status[1]),
   time_label=T('report_elapsed'),elapsed=model.duration(job.total_duration or job.print_duration,T),
   material_label=T('report_material'),material=job_weight(job),
   estimate_label=T('file_estimate'),estimate=model.duration(estimate and estimate>0 and estimate or nil,T),
   file_state=T(job.exists and 'history_file_present' or 'history_file_missing'),
  })
 end)
end
