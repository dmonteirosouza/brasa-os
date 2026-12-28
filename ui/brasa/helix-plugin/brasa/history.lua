-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
-- Print history. Usage is estimated from each job's recorded metadata.
local model=require('model')
local previews=require('previews')

local jobs_per_page=4
local row_height,row_pitch,footer=64,76,304
local placeholder='A:/data/ad5x/helixscreen/cache/plugins/default/brasa/icons/file-placeholder.png'
local states={
 completed={'history_completed','success'},
 cancelled={'history_cancelled','warning'},
 error={'history_failed','danger'},
 interrupted={'history_interrupted','warning'},
 klippy_shutdown={'history_interrupted','warning'},
 klippy_disconnect={'history_interrupted','warning'},
 in_progress={'printing','secondary'},
}
local function filename(job)
 return (job.filename or ''):gsub('[%c]',''):match('[^/]+$') or '—'
end
local function metadata(job)
 return type(job.metadata)=='table' and job.metadata or {}
end
local function job_weight(job)
 local used=tonumber(job.filament_used)
 local mass=used and model.mass(metadata(job),used)
 return model.weight_text(mass,helix.settings.get('language') or 'pt')
end

return function(T,preview_thumb,open_file)
 local view,entry,selected
 local list=helix.canvas('history_list')
 local jobs,page={},1
 local loading,next_page=false,false
 local function draw(state)
  list:clear()
  for i=1,math.min(#jobs,jobs_per_page) do
   local job=jobs[i]
   local y=(i-1)*row_pitch
   local status=states[job.status] or {'no_data','text_muted'}
   list:rect(0,y,676,row_height,{fill='card_bg',border='border',border_width=1,radius=12})
   list:circle(21,y+23,4,{fill=status[2]})
   list:text(35,y+9,model.title_lines(filename(job),419,1,'small'),{font='small'})
   local subtitle=model.utc_date(job.start_time,T)..'  ·  '..model.duration(job.total_duration or job.print_duration,T)
   list:text(35,y+37,subtitle,{font='xs',color='text_muted'})
   list:text(470,y+9,T(status[1]),{font='small',color=status[2]})
   list:text(470,y+37,job_weight(job),{font='xs',color='text_muted'})
   list:line(648,y+26,654,y+32,{width=2,color='secondary'})
   list:line(654,y+32,648,y+38,{width=2,color='secondary'})
  end
  if state then
   local detail=state=='loading' and 'state_wait_detail' or 'history_'..state..'_detail'
   model.status_card(list,0,0,676,T('history_'..state),T(detail),
                     state=='unavailable' and 'warning' or state)
  end
  if #jobs>0 then
   list:rect(0,footer,154,48,{fill='card_bg',border='border',border_width=1,radius=12})
   model.button_caption(list,0,footer,154,48,T('file_previous'),page>1 and 'text' or 'text_muted')
   list:rect(522,footer,154,48,{fill='card_bg',border='border',border_width=1,radius=12})
   model.button_caption(list,522,footer,154,48,T('file_next'),next_page and 'text' or 'text_muted')
   local label=T('history_page',page)
   list:text((676-helix.ui.text_width(label,'small'))//2,footer+60,label,{font='small',color='text_muted'})
  end
  list:commit()
 end
 local function load(page_number)
  if loading then return end
  local current_view=view
  loading=true
  if #jobs==0 then draw('loading') end
  local reply=helix.moonraker.call('server.history.list',{
   limit=jobs_per_page+1,start=(page_number-1)*jobs_per_page,order='desc',
  })
  loading=false
  if view~=current_view then return end
  local result=reply and (reply.result or reply)
  if not result or type(result.jobs)~='table' then
   if #jobs==0 then draw('unavailable') else helix.ui.toast(T('history_unavailable'),'warning') end
   return
  end
  if page_number>1 and #result.jobs==0 then next_page=false;draw();return end
  jobs=result.jobs
  page=page_number
  next_page=#jobs>jobs_per_page
  draw(#jobs==0 and 'empty' or nil)
 end
 helix.ui.on('history',function()
  if view or loading then return end
  jobs,page,next_page={},1,false
  view=submenus.show('brasa__history',{title=T('history_title'),refresh=T('file_refresh'),
   on_close=function() view=nil end})
  if view then load(1) end
 end)
 helix.ui.on('history_refresh',function()
  if view and not entry then load(page) end
 end)
 helix.ui.on('history_page',function(arg)
  if not view then return end
  if arg=='previous' and page>1 then load(page-1)
  elseif arg=='next' and next_page then load(page+1) end
 end)
 helix.ui.on('history_job',function(arg)
  local index=tonumber(arg)
  if not view or entry or loading or not index or index<1 or index>jobs_per_page then return end
  local job=jobs[index]
  if not job then return end
  local meta=metadata(job)
  local status=states[job.status] or {'no_data'}
  preview_thumb:set(placeholder)
  local estimate=tonumber(meta.estimated_time)
  selected=job
  entry=submenus.show('brasa__history_detail',{
   title=T('history_details'),filename=model.title_lines(filename(job),409,2,'heading'),
   start=model.utc_date(job.start_time,T),status=T(status[1]),
   time_label=T('report_elapsed'),elapsed=model.duration(job.total_duration or job.print_duration,T),
   material_label=T('report_material'),material=job_weight(job),
   estimate_label=T('file_estimate'),estimate=model.duration(estimate and estimate>0 and estimate or nil,T),
   file_state=T(job.exists and 'history_file_present' or 'history_file_missing'),
   reprint=T('reprint'),hide_reprint=job.exists and 'false' or 'true',
   on_close=function()entry=nil;selected=nil end,
  })
  if entry and job.exists and type(job.filename)=='string' then
   local detail=entry
   previews.thumbnail('file_thumbnail',job.filename,function(path)
    if path and entry==detail then preview_thumb:set(path) end
   end)
  end
 end)
 helix.ui.on('history_reprint',function()
  if not entry or not selected or not selected.exists or not open_file then return end
  local path=selected.filename
  local history_view=view
  entry:close()
  open_file(path,function() if view==history_view then history_view:close() end end)
 end)
end
