-- SPDX-License-Identifier: GPL-3.0-or-later
local messages=require('messages')
local submenus=require('submenus')
-- On-printer G-code gallery and explicit IFS assignment per project color.
local model = require('model')
local previews = require('previews')
local icons = 'A:/data/ad5x/helixscreen/cache/plugins/default/brasa/icons/'
local placeholder = icons..'file-placeholder.png'
local prefetch_limit = 64
local history_page_size = 40
local analysis_errors = {
 changed='file_changed',format='file_format',slots='file_too_many_colors',
 native='file_unsupported',intent='file_material_unknown',
}

local function basename(path)
 return path:match('[^/]+$') or path
end

local function valid_path(path)
 if type(path)~='string' or #path==0 or #path>=512 or not utf8.len(path)
  or path:sub(-1)=='/' or path:find('//',1,true) or path:find('\\',1,true) or path:find('%c') then return false end
 if path:sub(1,1)=='/' then return false end
 for part in path:gmatch('[^/]+') do
  if part:sub(1,1)=='.' then return false end
 end
 return true
end

local function printable(path)
 return path:lower():match('%.gcode$')~=nil
end

return function(S,T,guard,read_status,command,color_name,show_print,confirm)
 local files, directory, page, page_size = {}, '', 1, 8
 local loading, preview_loading, failed, deleting
 local order_pending=false
 local info_cache = {}
 local generated, page_generation = {}, 0
 local thumbnail_timer
 local preview_file,close_origin
 local filename, plan, mapping, selected_tool, nonce, library, preview, detail, preflight
 local attempts, wait_timer, sending = 0, nil, false
 local tools_canvas=helix.canvas("mapping_tools")
 local function rpc(method,params)
  local reply,err=helix.moonraker.call(method,params)
  return reply and (reply.result or reply),err
 end
 local function get(key)
  local r=rpc('server.database.get_item',{namespace='brasa-ui',key=key})
  return r and r.value
 end
 local function stop_wait()
  if wait_timer then wait_timer:cancel();wait_timer=nil end
 end
 local function hex_color(color)
  return type(color)=='string' and color:match('^#(%x%x%x%x%x%x)$')
 end
 local function label(tool)
  local hex=hex_color(tool.color)
  return tool.material..(hex and ' · '..color_name(hex) or ' · T'..tool.tool)
 end
 local function slots(tool)
  local s=read_status()
  local available={}
  local materials=(s.ifs_materials or {}).slots or {}
  for _,slot in ipairs((s.ifs or {}).loaded_channels or {}) do
   local m=materials[tostring(slot)] or {}
   if m.type and m.type:upper()==tool.material then
    available[#available+1]={slot=slot,color=m.color}
   end
  end
  return available
 end
 local function slot_label(slot,color)
  local hex=hex_color(color)
  return 'Slot '..slot..(hex and ' · '..color_name(hex) or '')
 end
 local function update_mapping()
  if not plan then return end
  local materials=(read_status().ifs_materials or {}).slots or {}
  local lines,complete={},true
  tools_canvas:clear()
  for n,tool in ipairs(plan.tools) do
   local slot=mapping[tool.tool]
   local m=materials[tostring(slot)] or {}
   local name=label(tool)
   local assigned=slot and slot_label(slot,m.color) or T('file_choose_slot')
   if not slot then complete=false end
   lines[#lines+1]=name..'  /  '..assigned
   local x=(n-1)*172
   tools_canvas:rect(x,0,160,64,{fill=n==selected_tool and 'elevated_bg' or 'card_bg',
    border=n==selected_tool and 'primary' or 'border',border_width=1,radius=10})
   local caption=name
   if helix.ui.text_width(caption,'small')>140 then caption=tool.material..' · T'..tool.tool end
   tools_canvas:text(x+10,8,caption,{font='small'})
   tools_canvas:text(x+10,35,slot and ('Slot '..slot..'  ·  '..T('file_slot_selected')) or T('file_choose_slot'),
                     {font='xs',color=slot and 'secondary' or 'text_muted'})
  end
  tools_canvas:commit()
  S.job_summary:set(table.concat(lines,'\n'))
  local tool=plan.tools[selected_tool]
  local hex=hex_color(tool.color)
  local selected=mapping[tool.tool]
  local available={}
  for _,item in ipairs(slots(tool)) do available[item.slot]=item end
  for slot=1,4 do
   local item=available[slot]
   local value=not item and -1 or selected==slot and 1
               or hex and hex_color(item.color)==hex and 2 or 0
   S['job_slot'..slot]:set(value)
  end
  S.job_color:set(hex and tonumber(hex,16) or 0x85959D)
  S.job_step:set(label(tool))
  S.job_stage:set(complete and 2 or 1)
 end
 local function check_plan()
  attempts=attempts+1
  local data=get('file_plan')
  if data and data.filename==filename and data.nonce==nonce then
   stop_wait()
   if type(data.tools)=='table' and #data.tools>0 then
    plan=data;mapping={};selected_tool=1;update_mapping()
   else S.job_summary:set(T(analysis_errors[data.error] or 'file_analysis_failed')) end
  elseif attempts>=25 then
   stop_wait();S.job_summary:set(T('file_analysis_failed'))
  end
 end
 local function choose(path)
  if detail or not valid_path(path) or not printable(path) or not guard(true) then return end
  stop_wait()
  local old=get('file_request') or {}
  filename=path;nonce=math.max(tonumber(old.nonce) or 0,nonce or 0)+1
  plan=nil;mapping={};attempts=0
  S.job_summary:set(T('file_reading'));S.job_stage:set(0)
  detail=submenus.show('brasa__file_mapping',{
   title=T('file_mapping'),
   print=T('file_review'),unavailable=T('file_slot_unavailable'),
   suggested=T('file_slot_suggested'),selected=T('file_slot_selected'),
   on_close=function() stop_wait();detail=nil end
  })
  local ok,err=rpc('server.database.post_item',{namespace='brasa-ui',key='file_request',value={filename=path,nonce=nonce}})
  if ok then wait_timer=helix.timer.every(800,check_plan)
  else S.job_summary:set(messages.describe(T,err)) end
 end
 local function metadata(file)
  if not printable(file.path) then return {} end
  local old=info_cache[file.path]
  if old then return old end
  local info=rpc('server.files.metadata',{filename=file.path})
  if info then info_cache[file.path]=info end
  return info or {}
 end
 local function file_facts(info)
  local seconds, layers = tonumber(info.estimated_time), tonumber(info.layer_count)
  local time='—'
  if seconds and seconds>=0 and seconds<math.huge then
   time=T('file_minutes',math.max(1,math.floor(seconds/60+.5)))
  end
  local mass = model.weight_text(model.mass(info),helix.settings.get('language') or 'pt')
  return time,layers and tostring(layers) or '—',mass
 end
 local function caption(path)
  return path:gsub('[%c_]',' '):gsub('%.[gG][cC][oO][dD][eE]$','')
 end
 local function page_number()
  return math.max(1,math.ceil(#files/page_size))
 end
 local function folder_label(folder)
  local name=folder=='' and T('file_on_printer') or folder:gsub('/', ' / ')
  return model.title_lines(name,324,1,'body')
 end
 local function cancel_thumbnails()
  page_generation=page_generation+1
  if thumbnail_timer then thumbnail_timer:cancel();thumbnail_timer=nil end
 end
 local function show_page()
  local first=(page-1)*page_size
  local visible=math.min(page_size,#files-first)
  S.file_count:set(failed and -1 or visible)
  local header=folder_label(directory)
  local page_label=visible>0 and header..'\n'..T('file_page',page,page_number(),#files) or header
  local loading_label=header..'\n'..T('file_page_loading',page,page_number())
  S.file_page:set(page_label)
  cancel_thumbnails()
  local generation=page_generation
  local missing,prefetch={},{}
  for n=1,page_size do
   local file=files[first+n]
   local name=file and basename(file.path) or ''
   if file and not file.folder then name=caption(name) end
   S['file_name'..n]:set(model.title_lines(name,141,2,'xs'))
   local picture=file and (file.folder and icons..'folder.png' or generated[file.path])
   S['file_thumb'..n]:set(picture or placeholder)
   if file and not file.folder and not picture then missing[#missing+1]=file.path end
  end
  for offset=0,#files-visible-1 do
   local index=(first+visible+offset)%#files+1
   local file=files[index]
   if not file.folder and not generated[file.path] then
    prefetch[#prefetch+1]=file.path
    if #prefetch==prefetch_limit then break end
   end
  end
  if #missing==0 and #prefetch==0 then return end
  helix.timer.after(45,function()
   if not library or generation~=page_generation then return end
   local request=previews.request('thumbnails',{files=missing,prefetch=prefetch},function(result)
    if not library or generation~=page_generation then return end
    if not result.pending then thumbnail_timer=nil end
    S.file_page:set(result.pending and loading_label or page_label)
    local images=result.images or {}
    for n=1,page_size do
     local file=files[first+n]
     local path=file and previews.path(images[file.path],'thumb')
     if path then
      generated[file.path]=path
      S['file_thumb'..n]:set(path)
      if preview_file==file then S.file_preview_thumb:set(path) end
     end
    end
   end)
   if library and generation==page_generation then thumbnail_timer=request
   elseif request then request:cancel() end
  end)
 end
 local function read_last_prints(entries,view)
  local by_path={}
  for _,file in ipairs(entries) do
   if not file.folder and printable(file.path) then by_path[file.path]=file end
  end
  if not next(by_path) then return end
  local offset=0
  while library==view do
   local history=rpc('server.history.list',{order='desc',start=offset,limit=history_page_size})
   local jobs=type(history)=='table' and history.jobs
   if library~=view or type(jobs)~='table' then return end
   for _,job in ipairs(jobs) do
    local file=type(job)=='table' and by_path[job.filename]
    if file and job.status=='completed' then
     local finished=tonumber(job.end_time) or tonumber(job.start_time)
     if finished and finished>(file.last_print or 0) and finished<math.huge then
      file.last_print=finished
     end
    end
   end
   if #jobs<history_page_size then return end
   offset=offset+#jobs
  end
 end
 local refresh_order
 local function load(folder,target_page)
  if not library or loading==library then return end
  local view=library
  loading=view
  order_pending=false
  cancel_thumbnails()
  S.file_count:set(-2)
  S.file_page:set(folder_label(folder))
  local list=rpc('server.files.get_directory',{path=folder=='' and 'gcodes' or 'gcodes/'..folder})
  local entries={}
  local unavailable=not (type(list)=='table' and type(list.files)=='table' and type(list.dirs)=='table')
  if library==view and not unavailable then
   local prefix=folder=='' and '' or folder..'/'
   for _,group in ipairs({{list.dirs,'dirname',true},{list.files,'filename',false}}) do
    for _,entry in ipairs(group[1]) do
     local name=entry[group[2]]
     if valid_path(name) and not name:find('/',1,true) and valid_path(prefix..name) then
      entries[#entries+1]={path=prefix..name,folder=group[3],modified=entry.modified or 0,
        size=entry.size,writable=entry.permissions=='rw'}
     end
    end
   end
   read_last_prints(entries,view)
   table.sort(entries,function(a,b)
    if a.folder~=b.folder then return a.folder end
    if a.folder then return a.path<b.path end
    if a.last_print~=b.last_print then return (a.last_print or 0)>(b.last_print or 0) end
    if a.modified==b.modified then return a.path<b.path end
    return a.modified>b.modified
   end)
  end
  if loading==view then loading=nil end
  if library~=view then return end
  directory,failed,files=folder,unavailable,entries
  info_cache,generated={},{}
  page=math.min(target_page or 1,page_number())
  show_page()
  if order_pending then helix.timer.after(1,refresh_order) end
 end
 refresh_order=function()
  if order_pending and not preview and not preview_loading and not sending then load(directory,page) end
 end
 local function print_completed()
  local view=library
  if not view then return end
  -- Give Moonraker time to record the completed job before reading history.
  helix.timer.after(650,function()
   if library~=view then return end
   order_pending=true
   refresh_order()
  end)
 end
 local function browse()
  if library then return end
  directory='';files={};page=1
  S.file_count:set(-2)
  S.file_page:set(T('file_on_printer'))
  library=submenus.show('brasa__files',{
   title=T('file_title'),history=T('history_short'),previous=T('file_previous'),next=T('file_next'),empty=T('file_none'),
   up=T('file_parent'),reload=T('file_refresh'),problem=T('file_unavailable_title'),
   problem_detail=T('file_directory_error'),empty_detail=T('file_empty_detail'),
   loading=T('file_reading_list'),loading_detail=T('state_wait_detail'),
   on_close=function()
    library=nil
    order_pending=false
    cancel_thumbnails()
   end
  })
  load('')
 end
 helix.ui.on('files',browse)
 helix.ui.on('file_refresh',function() load(directory,page) end)
 helix.ui.on('file_parent',function()
  if directory~='' then load(directory:match('^(.*)/') or '') end
 end)
 helix.ui.on('file_page',function(arg)
  local offset=tonumber(arg)
  local next_page=offset and page+offset
  if library and not loading and not failed and next_page and next_page>=1 and next_page<=page_number() then page=next_page;show_page() end
 end)
 local function open_preview(file,on_start)
  if preview or preview_loading or not valid_path(file.path) then return end
  local view=library
  preview_loading=true
  local info=metadata(file)
  preview_loading=false
  if library~=view then return end
  local time, layers, mass = file_facts(info)
  preview_file=file;close_origin=on_start
  local picture=generated[file.path]
  S.file_preview_thumb:set(picture or placeholder)
  preview=submenus.show('brasa__file_detail',{
   title=T('file_preview'),name_text=model.title_lines(caption(basename(file.path)),306,3,'heading'),
   duration_label=T('file_estimate'),duration=time,layers_label=T('file_layers'),layers=layers,
   material_label=T('file_material_estimate'),mass=mass,
   print=T(printable(file.path) and 'file_print' or 'file_compatibility'),
   action_icon=printable(file.path) and 'print' or 'info',
   manage=T('file_remove'),hide_manage=file.writable and 'false' or 'true',
   on_close=function() preview=nil;preview_file=nil;close_origin=nil;refresh_order() end
  })
  if preview and not picture then
   previews.thumbnail('file_thumbnail',file.path,function(path)
    if path and preview_file==file then
     generated[file.path]=path
     S.file_preview_thumb:set(path)
    end
   end)
  end
 end
 helix.ui.on('file_choose',function(arg)
  local n=tonumber(arg)
  local file=library and not loading and not preview and n and n>=1 and n<=page_size and files[(page-1)*page_size+n]
  if not file then return end
  if file.folder then load(file.path) else open_preview(file) end
 end)
 helix.ui.on('file_prepare',function()
  if not preview_file or deleting then return end
  if printable(preview_file.path) then choose(preview_file.path)
  else confirm(T('file_compatibility'),T('file_format'),{}) end
 end)
 helix.ui.on('file_remove',function()
  local file=preview_file
  if not file or not file.writable or deleting then return end
  confirm(T('file_remove_title'),T('file_remove_message',model.title_lines(basename(file.path),488,2,'body')),
   {severity='warning',confirm_text=T('file_remove'),on_confirm=function()
    if preview_file~=file or deleting or not guard(false) then return end
    local state=(read_status().print_stats or {}).state
    if state=='printing' or state=='paused' or (read_status().virtual_sdcard or {}).is_active then
     helix.ui.toast(T('file_remove_busy'),'warning');return
    end
    deleting=true
    local contents=rpc('server.files.get_directory',{path=directory=='' and 'gcodes' or 'gcodes/'..directory})
    local matched=false
    for _,entry in ipairs(contents and contents.files or {}) do
     if entry.filename==basename(file.path) and entry.permissions=='rw' and
        entry.modified==file.modified and entry.size==file.size then matched=true;break end
    end
    if not matched then deleting=false;helix.ui.toast(T('file_changed'),'warning');return end
    local ok=rpc('server.files.delete_file',{path='gcodes/'..file.path})
    deleting=false
    if not ok then helix.ui.toast(T('file_remove_error'),'warning');return end
    if preview and preview_file==file then preview:close() end
    helix.ui.toast(T('file_removed'),'success')
    load(directory,page)
   end})
 end)
 helix.ui.on('file_tool',function(arg)
  local n=tonumber(arg)
  if plan and n and plan.tools[n] then selected_tool=n;update_mapping() end
 end)
 helix.ui.on('file_slot',function(arg)
  if not plan or S.job_stage:get()==0 then return end
  local slot=tonumber(arg)
  local tool=plan.tools[selected_tool]
  for _,candidate in ipairs(slots(tool)) do
   if candidate.slot==slot then
    if mapping[tool.tool]==slot then mapping[tool.tool]=nil
    else
     for _,assigned in pairs(mapping) do
      if assigned==slot then helix.ui.toast(T('file_slot_assigned'),'warning');return end
     end
     mapping[tool.tool]=slot
    end
    update_mapping();return
   end
  end
 end)
 helix.ui.on('file_start',function()
  if preflight or not plan or S.job_stage:get()~=2 or not guard(true) then return end
  local status=read_status()
  if (status.ifs or {}).map_mode~='fixed' then
   helix.ui.toast(T('file_map_mode'),'warning');return
  end
  local name=filename
  local picture=generated[name]
  S.file_preview_thumb:set(picture or placeholder)
  local time,layers,mass=file_facts(info_cache[name] or {})
  local materials=(status.ifs_materials or {}).slots or {}
  local review={
   title=T('file_review_title'),name_text=model.title_lines(caption(basename(name)),456,2,'heading'),
   duration_label=T('file_estimate'),duration=time,layers_label=T('file_layers'),layers=layers,
   material_label=T('file_material_estimate'),mass=mass,filaments=T('file_review_filaments'),
   project_label=T('file_review_project'),
   checks=T('file_bed_clear'),back=T('file_review_edit'),print=T('file_start'),
   first_width=#plan.tools==1 and '676' or '332',first_height=#plan.tools<=2 and '72' or '48',
   on_close=function() preflight=nil end,
  }
  for n=1,4 do
   local tool=plan.tools[n]
   review['hide'..n]=tool and 'false' or 'true'
   if tool then
    local slot=mapping[tool.tool]
    local material=materials[tostring(slot)] or {}
    local source_color,destination_color=hex_color(tool.color),hex_color(material.color)
    review['source'..n]=label(tool)
    review['source_color'..n]=source_color and '0x'..source_color or '#border'
    review['slot'..n]=slot_label(slot)
    review['destination'..n]=destination_color and color_name(destination_color) or T('undefined')
    review['destination_color'..n]=destination_color and '0x'..destination_color or '#border'
   end
  end
  preflight=submenus.show('brasa__file_start',review)
  if preflight and not picture then
   local confirmation=preflight
   previews.thumbnail('file_thumbnail',name,function(path)
    if path and preflight==confirmation and filename==name then
     generated[name]=path
     S.file_preview_thumb:set(path)
    end
   end)
  end
 end)
 helix.ui.on('file_edit_mapping',function() if preflight then preflight:close() end end)
 local function send()
    if not guard(true) then return end
    local status=read_status()
    local ifs=status.ifs or {}
    if ifs.map_mode~='fixed' or (status.virtual_sdcard or {}).is_active then return end
    if ifs.tube_blocked then helix.ui.toast(T('file_slot_changed'),'warning');return end
    local meta=rpc('server.files.metadata',{filename=filename})
    if not meta or meta.size~=plan.size or math.abs((meta.modified or 0)-plan.modified)>.01 then
     helix.ui.toast(T('file_changed'),'warning');return
    end
    local script={}
    for _,tool in ipairs(plan.tools) do
     local wanted=mapping[tool.tool]
     local valid=false
     local original=(ifs.tool_map or {})[tostring(tool.tool)]
     for _,slot in ipairs(slots(tool)) do if slot.slot==wanted then valid=true end end
     if not valid then helix.ui.toast(T('file_slot_changed'),'warning');return end
     if original~=wanted then
      script[#script+1]=('IFS_MAP_TOOL TOOL=%d SLOT=%d'):format(tool.tool,wanted)
     end
    end
    local function rollback()
     if #script>0 and guard(true) then
      local reset={'IFS_MAP_TOOL RESET=1'}
      for tool,slot in pairs(ifs.tool_map or {}) do
       local tool_number=tonumber(tool)
       if tool_number and slot~=tool_number+1 then
        reset[#reset+1]=('IFS_MAP_TOOL TOOL=%d SLOT=%d'):format(tool_number,slot)
       end
      end
      command(table.concat(reset,'\n'))
     end
    end
    if #script>0 and not command(table.concat(script,'\n')) then rollback();return end
    local ok,err=rpc('printer.print.start',{filename=filename})
    if not ok then
     rollback()
     helix.ui.toast(messages.describe(T,err),'error')
     return
    end
    S.page:set(0)
    local close_parent=close_origin
    if preflight then preflight:close() end
    if detail then detail:close() end
    if preview then preview:close() end
    if close_parent then close_parent() end
    if library then library:close() end
    if show_print then show_print(filename) end
 end
 helix.ui.on('file_send',function()
  if sending or not preflight then return end
  sending=true
  local ok,err=pcall(send)
  sending=false
  if not ok then helix.ui.toast(messages.describe(T,err),'error') end
 end)
 return {browse=browse,print_completed=print_completed,preview=function(path,on_start)
  if valid_path(path) then open_preview({path=path},on_start) end
 end}
end
