-- SPDX-License-Identifier: GPL-3.0-or-later
-- On-printer G-code gallery and explicit IFS assignment per project color.
local model = require('model')
local placeholder = 'A:/data/ad5x/helixscreen/cache/plugins/default/brasa/icons/file-placeholder.png'

return function(S,T,guard,read_status,command,color_name)
 local files, page, page_size = {}, 1, 3
 local info_cache = {}
 local filename, plan, mapping, step, nonce, library, preview, detail
 local attempts, wait_timer = 0, nil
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
 local function review()
  local lines={}
  local materials=(read_status().ifs_materials or {}).slots or {}
  for _,tool in ipairs(plan.tools) do
   local selected=mapping[tool.tool]
   local m=materials[tostring(selected)] or {}
   lines[#lines+1]=label(tool)..'  /  '..(selected and slot_label(selected,m.color) or T('file_choose_slot'))
  end
  S.job_summary:set(table.concat(lines,'\n'))
  S.job_stage:set(2)
 end
 local function show_step()
  if not plan then return end
  local tool=plan.tools[step]
  if not tool then review();return end
  local hex=hex_color(tool.color)
  local selected=mapping[tool.tool]
  local available={}
  for _,item in ipairs(slots(tool)) do available[item.slot]=item end
  for slot=1,4 do
   local item=available[slot]
   local state=not item and -1 or selected==slot and 1 or hex and hex_color(item.color)==hex and 2 or 0
   S['job_slot'..slot]:set(state)
  end
  S.job_color:set(hex and tonumber(hex,16) or 0x85959D)
  S.job_step:set(T('file_step',step,#plan.tools,label(tool)))
  S.job_stage:set(1)
 end
 local function check_plan()
  attempts=attempts+1
  local data=get('file_plan')
  if data and data.filename==filename and data.nonce==nonce then
   stop_wait()
   if type(data.tools)=='table' and #data.tools>0 then
    plan=data;mapping={};step=1;show_step()
   else S.job_summary:set(T('file_unsupported')) end
  elseif attempts>=25 then
   stop_wait();S.job_summary:set(T('file_analysis_failed'))
  end
 end
 local function choose(path)
  if not path or not guard(true) then return end
  stop_wait()
  local old=get('file_request') or {}
  filename=path;nonce=math.max(tonumber(old.nonce) or 0,nonce or 0)+1
  plan=nil;mapping={};attempts=0
  S.job_summary:set(T('file_reading'));S.job_stage:set(0)
  detail=helix.ui.overlay('brasa__file_mapping',{
   title=T('file_mapping'),project=T('file_project_color'),review=T('file_review_slots'),
   print=T('file_start'),back=T('file_back'),unavailable=T('file_slot_unavailable'),
   suggested=T('file_slot_suggested'),selected=T('file_slot_selected'),
   on_close=function() stop_wait();detail=nil end
  })
  local ok,err=rpc('server.database.post_item',{namespace='brasa-ui',key='file_request',value={filename=path,nonce=nonce}})
  if ok then wait_timer=helix.timer.every(800,check_plan)
  else S.job_summary:set(T('unavailable',tostring(err))) end
 end
 local function metadata(file)
  local old=info_cache[file.path]
  if old then return old end
  local info=rpc('server.files.metadata',{filename=file.path})
  if info then info_cache[file.path]=info end
  return info or {}
 end
 local function caption(path)
  return path:gsub('[%c_]',' '):gsub('%.[gG][cC][oO][dD][eE]$','')
 end
 local function title_lines(text,width,rows,font)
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
 local function page_number()
  return math.max(1,math.ceil(#files/page_size))
 end
 local function show_page()
  local visible=math.min(page_size,#files-(page-1)*page_size)
  S.file_count:set(visible)
  S.file_page:set(T('file_page',page,page_number(),#files))
  local showing=page
  for n=1,page_size do
   local file=files[(page-1)*page_size+n]
   S['file_name'..n]:set(file and title_lines(caption(file.path:match('[^/]+$')),188,2,'body') or '')
   S['file_thumb'..n]:set(placeholder)
   if file then
    helix.timer.after(n*45,function()
     if not library or showing~=page or files[(page-1)*page_size+n]~=file then return end
     local path=model.thumbnail(file.path,metadata(file))
     S['file_thumb'..n]:set(path or placeholder)
    end)
   end
  end
 end
 local function browse()
  local all,err=rpc('server.files.list',{root='gcodes'})
  if not all then helix.ui.toast(T('unavailable',tostring(err)),'warning');return end
  files={};info_cache={}
  for _,file in ipairs(all) do
   if type(file.path)=='string' and #file.path<512 and file.path:lower():match('%.gcode$') then
    files[#files+1]=file
   end
  end
  table.sort(files,function(a,b)
   if a.modified==b.modified then return a.path<b.path end
   return (a.modified or 0)>(b.modified or 0)
  end)
  page=1
  library=helix.ui.overlay('brasa__files',{
   title=T('file_title'),previous=T('file_previous'),next=T('file_next'),empty=T('file_none'),
   on_close=function() library=nil end
  })
  show_page()
 end
 local preview_file
 helix.ui.on('files',browse)
 helix.ui.on('file_page',function(arg)
  local offset=tonumber(arg)
  local next_page=offset and page+offset
  if next_page and next_page>=1 and next_page<=page_number() then page=next_page;show_page() end
 end)
 helix.ui.on('file_choose',function(arg)
  local n=tonumber(arg)
  local file=n and n>=1 and n<=page_size and files[(page-1)*page_size+n]
  if not file then return end
  local info=metadata(file)
  local time, layers = '—', '—'
  if tonumber(info.estimated_time) then time=T('file_minutes', math.max(1,math.floor(info.estimated_time/60+.5))) end
  if tonumber(info.layer_count) then layers=tostring(info.layer_count) end
  preview_file=file
  S.file_preview_thumb:set(model.thumbnail(file.path,info) or placeholder)
  preview=helix.ui.overlay('brasa__file_detail',{
   title=T('file_preview'),name_text=title_lines(caption(file.path),306,3,'heading'),
   duration_label=T('file_estimate'),duration=time,layers_label=T('file_layers'),layers=layers,
   print=T('file_print'),on_close=function() preview=nil;preview_file=nil end
  })
 end)
 helix.ui.on('file_prepare',function() if preview_file then choose(preview_file.path) end end)
 helix.ui.on('file_slot',function(arg)
  if not plan or S.job_stage:get()~=1 then return end
  local slot=tonumber(arg)
  local tool=plan.tools[step]
  for _,candidate in ipairs(slots(tool)) do
   if candidate.slot==slot then
    mapping[tool.tool]=slot;step=step+1;show_step();return
   end
  end
 end)
 helix.ui.on('file_back',function()
  if not plan or step<=1 then
   if detail then detail:close() end
   return
  end
  step=step-1;show_step()
 end)
 local function start()
  if not plan or S.job_stage:get()~=2 or not guard(true) then return end
  if (read_status().ifs or {}).map_mode~='fixed' then
   helix.ui.toast(T('file_map_mode'),'warning');return
  end
  helix.ui.confirm(T('file_start'),T('clear_bed',filename)..'\n\n'..S.job_summary:get(),{
   confirm_text=T('file_start'),
   on_confirm=function()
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
     helix.ui.toast(T('unavailable',tostring(err)),'error')
     return
    end
    S.page:set(0)
    if detail then detail:close() end
    if preview then preview:close() end
    if library then library:close() end
   end
  })
 end
 helix.ui.on('file_start',start)
 return {choose=choose}
end
