-- SPDX-License-Identifier: GPL-3.0-or-later
local messages=require('messages')
local model=require('model')
local store={namespace='brasa-ui',key='last_reprint_recipe'}

local function rpc(method,params)
 local reply,err=helix.moonraker.call(method,params)
 return reply and (reply.result or reply),err
end

local function slot_number(value)
 return type(value)=='number' and value%1==0 and value>=1 and value<=4
end

local function configuration(status)
 local ifs=status.ifs or {}
 if ifs.connected~=true or ifs.map_mode~='fixed'
    or type(ifs.tool_map)~='table' or type(ifs.loaded_channels)~='table' then return end
 local map,slots={},{false,false,false,false}
 for tool=0,3 do
  local slot=ifs.tool_map[tostring(tool)]
  if not slot_number(slot) then return end
  map[tool+1]=slot
 end
 local materials=(status.ifs_materials or {}).slots or {}
 for _,slot in ipairs(ifs.loaded_channels) do
  if not slot_number(slot) then return end
  local material=materials[tostring(slot)] or {}
  if type(material.type)~='string' or material.type=='' then return end
  slots[slot]={type=material.type,color=material.color or '',temp=material.temp or 0}
 end
 if #ifs.loaded_channels==0 then return end
 return map,slots
end

local function same_slots(saved,current)
 if type(saved)~='table' then return false end
 for slot=1,4 do
  local before,now=saved[slot],current[slot]
  if before~=false then
   if type(before)~='table' or not now or before.type~=now.type
      or before.color~=now.color or before.temp~=now.temp then return false end
  end
 end
 return true
end

local function same_file(record,meta)
 return type(record)=='table' and type(meta)=='table' and type(record.job_id)=='string'
    and record.job_id~='' and record.job_id==meta.job_id and type(record.size)=='number'
    and record.size==meta.size and type(record.modified)=='number' and record.modified==meta.modified
end

local function map_changes(before,after)
 local lines={}
 for tool=0,3 do
  local slot=after[tool+1]
  if not slot_number(slot) then return end
  if before[tool+1]~=slot then
   lines[#lines+1]=('IFS_MAP_TOOL TOOL=%d SLOT=%d'):format(tool,slot)
  end
 end
 return lines
end

return function(T,ready,guard,read_status,command,confirm)
 local watched,capture,recipe,sending
 local function observe()
  local status=read_status()
  local p,recovery=model.job(status)
  local file=ready() and (p.state=='printing' or p.state=='paused') and p.filename or nil
  if watched~=file then watched=file;capture=nil end
  if type(file)~='string' or not file:lower():match('%.gcode$')
      or capture or not model.layers_started(status,p,recovery) then return end
  local map,slots=configuration(status)
  if not map then return end
  local reading={}
  capture=reading
  local attempts=0
  local function record()
   if not ready() or capture~=reading then return end
   attempts=attempts+1
   local meta=rpc('server.files.metadata',{filename=file})
   if capture~=reading or not ready() then return end
   local current=read_status().print_stats or {}
   if current.filename~=file or (current.state~='printing' and current.state~='paused') then return end
   if not meta or type(meta.job_id)~='string' or meta.job_id==''
      or type(meta.modified)~='number' or type(meta.size)~='number' then
    if attempts<3 then helix.timer.after(1000,record) end
    return
   end
   recipe={filename=file,job_id=meta.job_id,size=meta.size,modified=meta.modified,map=map,slots=slots}
   rpc('server.database.post_item',{namespace=store.namespace,key=store.key,value=recipe})
  end
  helix.timer.after(50,record)
 end

 local function check(file,visible)
  if not visible() or not guard(true,true) then return end
  local s=read_status()
  local p=s.print_stats or {}
  if p.state~='complete' or p.filename~=file or (s.virtual_sdcard or {}).is_active then return end
  local current,slots=configuration(s)
  if not current or (s.ifs or {}).tube_blocked then
   helix.ui.toast(T('report_reprint_slots'),'warning');return
  end
  return current,slots
 end

 local function request(file,visible,started)
  if sending or type(file)~='string' or not file:lower():match('%.gcode$') then return end
  local before,slots=check(file,visible)
  if not before then return end
  local meta=rpc('server.files.metadata',{filename=file})
  local saved=recipe
  if not same_file(saved,meta) then
   local result=rpc('server.database.get_item',store)
   saved=result and result.value
  end
  if not visible() then return end
  if not same_file(saved,meta) or saved.filename~=file or type(saved.map)~='table' then
   helix.ui.toast(T('report_reprint_missing'),'info');return
  end
  if not same_slots(saved.slots,slots) or not map_changes(before,saved.map) then
   helix.ui.toast(T('report_reprint_slots'),'warning');return
  end

  local name=model.title_lines(file:match('[^/]+$') or file,456,2,'body')
  confirm(T('report_reprint_title'),name..'\n\n'..T('report_reprint_same')..'\n'..T('file_bed_clear'),{
   confirm_text=T('reprint'),on_confirm=function()
    if sending then return end
    sending=true
    local ok,err=pcall(function()
     if not visible() then return end
     local latest=rpc('server.files.metadata',{filename=file})
     if not same_file(saved,latest) then helix.ui.toast(T('file_changed'),'warning');return end
     local current,current_slots=check(file,visible)
     if not current then return end
     if not same_slots(saved.slots,current_slots) then helix.ui.toast(T('report_reprint_slots'),'warning');return end
     local edits=map_changes(current,saved.map)
     local function restore_map()
      local actual=check(file,function()return true end)
      local rollback=actual and map_changes(actual,current)
      if rollback and #rollback>0 then command(table.concat(rollback,'\n')) end
     end
     if #edits>0 and not command(table.concat(edits,'\n')) then restore_map();return end
     local accepted,problem=rpc('printer.print.start',{filename=file})
     if not accepted then
      if #edits>0 then restore_map() end
      helix.ui.toast(messages.describe(T,problem,'no_data'),'error')
      return
     end
     started(file)
    end)
    sending=false
    if not ok then helix.ui.toast(messages.describe(T,err),'error') end
   end,
  })
 end
 return {observe=observe,request=request}
end
