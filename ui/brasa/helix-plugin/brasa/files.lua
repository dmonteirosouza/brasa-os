-- SPDX-License-Identifier: GPL-3.0-or-later
-- Saved G-code browser and confirmed IFS mapping.
return function(S,T,guard,read_status,command,color_name)
 local files, page, page_size = {}, 1, 5
 local filename, plan, mapping, choices, nonce, library, detail
 local set_slot_options = false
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
 local function label(tool)
  local hex=tool.color and tool.color:match('^#(%x%x%x%x%x%x)$')
  return 'T'..tool.tool..' · '..tool.material..(hex and ' · '..color_name(hex) or '')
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
  local hex=color and color:match('^#(%x%x%x%x%x%x)$')
  return 'Slot '..slot..(hex and ' · '..color_name(hex) or '')
 end
 local function summary()
  local lines={}
  for _,tool in ipairs(plan.tools) do
   local selected=mapping[tool.tool]
   local m=(((read_status().ifs_materials or {}).slots or {})[tostring(selected)]) or {}
   lines[#lines+1]=label(tool)..'  /  '..(selected and slot_label(selected,m.color) or T('file_choose_slot'))
  end
  S.job_summary:set(table.concat(lines,'\n'))
  local complete=true
  for _,tool in ipairs(plan.tools) do if not mapping[tool.tool] then complete=false end end
  S.job_locked:set(complete and 0 or 1)
 end
 local function update_slot_choices()
  local tool=plan and plan.tools[S.job_tool:get()+1]
  if not tool then return end
  local names={T('file_choose_slot')}
  choices=slots(tool)
  local index=0
  for n,item in ipairs(choices) do
   names[#names+1]=slot_label(item.slot,item.color)
   if mapping[tool.tool]==item.slot then index=n end
  end
  local hex=tool.color and tool.color:match('^#(%x%x%x%x%x%x)$')
  S.job_color:set(hex and tonumber(hex,16) or 0x85959D)
  set_slot_options=true
  S.job_slots:set(table.concat(names,'\n'));S.job_slot:set(index)
  set_slot_options=false
 end
 local function show_plan(data)
  plan=data;mapping={}
  local names={}
  for _,tool in ipairs(data.tools) do
   names[#names+1]=label(tool)
   local compatible=slots(tool)
   for _,item in ipairs(compatible) do
    if item.color and item.color:upper()==tool.color then mapping[tool.tool]=item.slot;break end
   end
   if not mapping[tool.tool] and #data.tools==1 and #compatible==1 then
    mapping[tool.tool]=compatible[1].slot
   end
  end
  S.job_tools:set(table.concat(names,'\n'));S.job_tool:set(0)
  update_slot_choices();summary()
 end
 local function check_plan()
  attempts=attempts+1
  local data=get('file_plan')
  if data and data.filename==filename and data.nonce==nonce then
   stop_wait()
   if type(data.tools)=='table' and #data.tools>0 then show_plan(data)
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
  plan=nil;mapping={};choices={};attempts=0
  S.job_file:set(path)
  S.job_summary:set(T('file_reading'))
  S.job_locked:set(1)
  S.job_tools:set('—');S.job_slots:set('—')
  S.job_tool:set(0);S.job_slot:set(0);S.job_color:set(0x85959D)
  detail=helix.ui.overlay('brasa__file_mapping',{
   title=T('file_mapping'),project=T('file_project_color'),slot=T('file_slot'),
   print=T('file_start'),on_close=function() stop_wait();detail=nil end
  })
  local ok,err=rpc('server.database.post_item',{namespace='brasa-ui',key='file_request',value={filename=path,nonce=nonce}})
  if ok then wait_timer=helix.timer.every(800,check_plan)
  else S.job_summary:set(T('unavailable',tostring(err))) end
 end
 local function show_page()
  local names={}
  local last_page=math.max(1,math.ceil(#files/page_size))
  page=math.max(1,math.min(page,last_page))
  for n=(page-1)*page_size+1,math.min(#files,page*page_size) do
   local name=files[n].path:gsub('[\r\n]',' ')
   if #name>180 then name=name:sub(1,175):gsub('[\128-\255]+$','')..'...' end
   names[#names+1]=name
  end
  S.file_options:set(#names>0 and table.concat(names,'\n') or T('file_none'))
  S.file_choice:set(0)
  S.file_page:set(T('file_page',page,last_page,#files))
 end
 local function browse()
  local all,err=rpc('server.files.list',{root='gcodes'})
  if not all then helix.ui.toast(T('unavailable',tostring(err)),'warning');return end
  files={}
  for _,file in ipairs(all) do
   if type(file.path)=='string' and #file.path<512 and file.path:lower():match('%.gcode$') then
    files[#files+1]=file
   end
  end
  table.sort(files,function(a,b)
   if a.modified==b.modified then return a.path<b.path end
   return (a.modified or 0)>(b.modified or 0)
  end)
  page=1;show_page()
  library=helix.ui.overlay('brasa__files',{
   title=T('file_title'),previous=T('file_previous'),next=T('file_next'),select=T('file_review'),
   on_close=function() library=nil end
  })
 end
 helix.ui.on('files',browse)
 helix.ui.on('file_page',function(arg)
  local offset=tonumber(arg)
  if offset then page=page+offset;show_page() end
 end)
 helix.ui.on('file_choose',function()
  local file=files[(page-1)*page_size+S.file_choice:get()+1]
  if file and S.file_choice:get()<page_size then choose(file.path) end
 end)
 helix.ui.on('file_tool',update_slot_choices)
 helix.ui.on('file_slot',function()
  if not plan or set_slot_options then return end
  local tool=plan.tools[S.job_tool:get()+1]
  local choice=choices[S.job_slot:get()]
  if not tool then return end
  mapping[tool.tool]=choice and choice.slot
  summary()
 end)
 local function start()
  if not plan or S.job_locked:get()==1 or not guard(true) then return end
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
    if library then library:close() end
   end
  })
 end
 helix.ui.on('file_start',start)
 return {choose=choose}
end
