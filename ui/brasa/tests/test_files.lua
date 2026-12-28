local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local S=setmetatable({}, {__index=function(t,k)
 local s={value=0}
 function s:get() return self.value end
 function s:set(v) self.value=v end
 t[k]=s
 return s
end})
local status={
 ifs={connected=true,loaded_channels={1,2,3},map_mode='fixed',tool_map={['0']=1,['1']=2,['2']=3,['3']=4}},
 ifs_materials={slots={['1']={type='PLA',color='#000000'},['2']={type='PETG',color='#FFFFFF'},
                        ['3']={type='PLA',color='#FF0000'}}},
 virtual_sdcard={is_active=false},
}
local handlers,commands={},{}
local thumbnail_requests={}
local timer,request,started,overlay,overlay_props,warning
local organized,offline,confirmation,deleted,last_directory,saw_loading
local history_jobs,history_offsets
local wide,four_tools,single_tool=false,false,false
helix={ui={},timer={},moonraker={}}
helix.ui.on=function(event,fn) handlers[event]=fn end
helix.ui.text_width=function(text) return utf8.len(text)*10 end
helix.ui.overlay=function(name,attributes)
 if name=='brasa__file_start' then
  for key,value in pairs(attributes) do
   if key~='on_close' then assert(type(value)=='string','Native overlay attribute '..key..' must be text') end
  end
 end
 overlay=name;overlay_props=attributes
 return {close=function()
  overlay=nil
  attributes.on_close()
 end}
end
helix.ui.toast=function(message) warning=message end
helix.canvas=function() return {clear=function()end,rect=function()end,text=function()end,commit=function()end} end
helix.settings={get=function()return 'pt' end}
helix.timer.every=function(_,fn)
 timer=fn
 return {cancel=function() end}
end
helix.timer.after=function(_,fn) fn() end
helix.moonraker.call=function(method,params)
 if method=='server.history.list' and history_jobs then
  assert(params.order=='desc' and params.limit==40)
  history_offsets[#history_offsets+1]=params.start
  local jobs={}
  for i=params.start+1,math.min(#history_jobs,params.start+params.limit) do
   jobs[#jobs+1]=history_jobs[i]
  end
  return {result={jobs=jobs}}
 end
 if method=='server.files.get_directory' then
  saw_loading=S.file_count:get()==-2
  last_directory=params.path
  if offline then return nil end
  if organized and params.path=='gcodes' then
   return {dirs={{dirname='Pasta'},{dirname='Vazia'},{dirname='.thumbs'}},files={{filename='projeto.3mf',modified=4}}}
  end
  if organized and params.path=='gcodes/Pasta' then
   return {dirs={},files=deleted and {} or {{filename='cupom.gcode',modified=1,size=9,permissions='rw'}}}
  end
  if organized and params.path=='gcodes/Vazia' then return {dirs={},files={}} end
  if wide then
   local entries={}
   for i=1,11 do entries[i]={filename=('modelo-%02d.gcode'):format(i),modified=12-i} end
   return {dirs={},files=entries}
  end
  return {result={dirs={},files={{filename='part.gcode',modified=2},{filename='Nome comprido da peça com muito mais texto.gcode',modified=1}}}}
 end
 if method=='server.database.post_item' then
  if params.key=='file_request' then request=params.value
  else thumbnail_requests[params.key]=params.value end
  return {}
 end
 if method=='server.database.get_item' and params.key=='file_plan' then
  local tools={
   {tool=0,material='PLA',color='#FF0000'},
   {tool=1,material='PETG',color='#FFFFFF'},
  }
  if four_tools then
   tools[3]={tool=2,material='PLA',color='#11EE22'}
   tools[4]={tool=3,material='PLA',color='#0022FF'}
  end
  if single_tool then tools={tools[1]} end
  return {value={filename=request.filename,nonce=request.nonce,size=9,modified=1,tools=tools}}
 end
 if method=='server.database.get_item' and thumbnail_requests[params.key..'_request'] then
  local pending=thumbnail_requests[params.key..'_request']
  local images={}
  for _,file in ipairs(pending.files) do images[file]='brasa-thumb-abcd.png' end
  return {value={images=images,id=pending.id}}
 end
 if method=='server.files.metadata' then
  return {size=9,modified=1,layer_count=8,estimated_time=284,filament_weight_total=1.56,
          thumbnails={{relative_path='.thumbs/part.png',width=140,height=110}}}
 end
 if method=='printer.print.start' then started=params.filename;return {result='ok'} end
 if method=='server.files.delete_file' then deleted=params.path;return {} end
end
local gallery=loadfile(root..'/files.lua')()(S,function(k,...)
 if k=='file_step' then return ('%d/%d %s'):format(...) end
 return k
end,function() return true end,
 function() return status end,function(script)commands[#commands+1]=script;return true end,
 function(hex)return hex end,nil,function(title,message,opts)confirmation={title=title,message=message,opts=opts} end)
handlers.files()
assert(overlay=='brasa__files' and S.file_name1:get()=='part' and S.file_count:get()==2)
assert(saw_loading,'A directory request must show loading before it answers')
assert(S.file_name2:get():find('\n',1,true) and S.file_name2:get():sub(-3)=='…')
assert(thumbnail_requests.thumbnails_request.files[1]=='part.gcode' and not request)
timer()
assert(S.file_thumb1:get():find('.thumbs/brasa-thumb-abcd.png',1,true))
wide=true
handlers.file_refresh()
assert(S.file_count:get()==8)
assert(thumbnail_requests.thumbnails_request.files[8]=='modelo-08.gcode')
assert(table.concat(thumbnail_requests.thumbnails_request.prefetch,',')=='modelo-09.gcode,modelo-10.gcode,modelo-11.gcode')
timer()
assert(S.file_thumb8:get():find('.thumbs/brasa-thumb-abcd.png',1,true))
for i=4,7 do
 handlers.file_choose(tostring(i))
 assert(overlay=='brasa__file_detail' and overlay_props.name_text==('modelo-%02d'):format(i))
 overlay_props.on_close()
end
handlers.file_choose('8')
assert(overlay=='brasa__file_detail' and overlay_props.name_text=='modelo-08')
overlay_props.on_close()
handlers.file_page('1')
assert(S.file_count:get()==3 and S.file_name1:get()=='modelo-09')
handlers.file_page('-1')
assert(S.file_count:get()==8 and S.file_name1:get()=='modelo-01')
history_offsets={}
history_jobs={
 {filename='modelo-01.gcode',status='error',end_time=80},
 {filename='Pasta/modelo-05.gcode',status='completed',end_time=70},
 {filename='modelo-09.gcode',status='in_progress',start_time=60},
 {filename='modelo-04.gcode',status='completed',end_time=20},
}
for i=5,40 do history_jobs[i]={filename='removido.gcode',status='completed',end_time=21} end
history_jobs[41]={filename='modelo-10.gcode',status='completed',end_time=19}
history_jobs[42]={filename='modelo-04.gcode',status='completed',end_time=12}
history_jobs[43]={filename='modelo-02.gcode',status='completed',start_time=9}
handlers.file_refresh()
assert(table.concat(history_offsets,',')=='0,40','Files read every available page of the history')
assert(S.file_name1:get()=='modelo-04' and S.file_name2:get()=='modelo-10'
       and S.file_name3:get()=='modelo-02' and S.file_name4:get()=='modelo-01',
       'Use the latest completed job for the exact path, then file modification order')
assert(thumbnail_requests.thumbnails_request.files[1]=='modelo-04.gcode')
handlers.file_choose('1')
local close_ordered_preview=overlay_props.on_close
table.insert(history_jobs,1,{filename='modelo-11.gcode',status='completed',end_time=90})
gallery.print_completed()
assert(S.file_name1:get()=='modelo-04','Keep the gallery stable while its file preview is open')
close_ordered_preview()
assert(S.file_name1:get()=='modelo-11','Refresh the order on return from the preview')
history_jobs=nil
wide=false
handlers.file_refresh()
timer()
handlers.file_choose('1')
assert(overlay=='brasa__file_detail' and not request and overlay_props.duration=='file_minutes' and overlay_props.mass=='1,56 g')
handlers.file_prepare()
assert(overlay=='brasa__file_mapping' and not started and request.filename=='part.gcode')
timer()
assert(S.job_stage:get()==1 and S.job_slot3:get()==2 and S.job_slot2:get()==-1 and S.job_slot4:get()==-1)
handlers.file_slot('4')
assert(S.job_stage:get()==1 and S.job_slot4:get()==-1)
handlers.file_slot('2')
assert(S.job_stage:get()==1 and S.job_step:get():find('PLA',1,true))
handlers.file_slot('1')
assert(S.job_stage:get()==1 and S.job_slot1:get()==1 and S.job_step:get():find('PLA',1,true))
handlers.file_slot('1')
assert(S.job_slot1:get()==0,'Tap a marked slot again to unassign it')
handlers.file_tool('2')
handlers.file_slot('2')
assert(S.job_slot2:get()==1 and S.job_step:get():find('PETG',1,true))
handlers.file_tool('1')
handlers.file_slot('3')
assert(S.job_stage:get()==2 and S.job_summary:get():find('Slot 3',1,true) and S.job_summary:get():find('Slot 2',1,true))
handlers.file_start()
assert(overlay=='brasa__file_start' and not started)
assert(overlay_props.title=='file_review_title' and overlay_props.duration=='file_minutes'
       and overlay_props.layers=='8' and overlay_props.mass=='1,56 g')
assert(overlay_props.source1=='PLA · FF0000' and overlay_props.source_color1=='0xFF0000'
       and overlay_props.slot1=='Slot 3' and overlay_props.destination1=='FF0000'
       and overlay_props.destination_color1=='0xFF0000')
assert(overlay_props.hide1=='false' and overlay_props.hide2=='false' and overlay_props.hide3=='true'
       and overlay_props.hide4=='true' and overlay_props.first_width=='332' and overlay_props.first_height=='72')
handlers.file_edit_mapping()
assert(not overlay and not started and #commands==0)
handlers.file_start()
assert(overlay=='brasa__file_start' and not started)
status.ifs.loaded_channels={1,2}
handlers.file_send()
assert(not started and #commands==0 and warning=='file_slot_changed','Recheck slot availability before mapping')
status.ifs.loaded_channels={1,2,3}
handlers.file_send()
assert(commands[1]=='IFS_MAP_TOOL TOOL=0 SLOT=3' and started=='part.gcode',
       'Map the actual tool number before starting the original file')
organized=true
handlers.files()
assert(S.file_count:get()==3 and S.file_thumb1:get():find('folder.png',1,true),'Folders sort first and hidden entries stay hidden')
timer()
handlers.file_choose('3')
assert(overlay_props.print=='file_compatibility' and S.file_preview_thumb:get():find('brasa-thumb-abcd.png',1,true))
handlers.file_prepare()
assert(confirmation.message=='file_format')
overlay_props.on_close()
handlers.file_choose('2')
assert(last_directory=='gcodes/Vazia' and S.file_count:get()==0)
offline=true
handlers.file_refresh()
assert(S.file_count:get()==-1)
offline=false
handlers.file_refresh()
assert(last_directory=='gcodes/Vazia' and S.file_count:get()==0)
handlers.file_parent()
offline=true
handlers.file_choose('1')
assert(last_directory=='gcodes/Pasta' and S.file_count:get()==-1)
offline=false
handlers.file_refresh()
assert(last_directory=='gcodes/Pasta' and S.file_count:get()==1)
handlers.file_choose('1')
handlers.file_remove()
assert(confirmation.title=='file_remove_title' and not deleted,'Deletion requires a confirmation')
status.print_stats={state='printing'}
confirmation.opts.on_confirm()
assert(not deleted and warning=='file_remove_busy')
status.print_stats.state='standby'
confirmation.opts.on_confirm()
assert(deleted=='gcodes/Pasta/cupom.gcode' and S.file_count:get()==0)
four_tools,organized=true,false
handlers.file_parent()
handlers.file_choose('1')
handlers.file_prepare()
local close_mapping=overlay_props.on_close
timer()
handlers.file_tool('3')
assert(S.job_color:get()==0x11EE22 and S.job_step:get()=='PLA · 11EE22')
handlers.file_tool('4')
assert(S.job_color:get()==0x0022FF and S.job_step:get()=='PLA · 0022FF')
status.ifs.loaded_channels={1,2,3,4}
status.ifs_materials.slots['1'].color='#FF8800'
status.ifs_materials.slots['4']={type='PLA',color='#000000'}
for tool,slot in ipairs({1,2,3,4}) do
 handlers.file_tool(tostring(tool))
 handlers.file_slot(tostring(slot))
end
handlers.file_start()
assert(overlay=='brasa__file_start' and overlay_props.first_height=='48' and overlay_props.hide4=='false')
assert(overlay_props.slot1=='Slot 1' and overlay_props.destination1=='FF8800'
       and overlay_props.destination_color1=='0xFF8800',
       'Review shows the actual assigned filament color separately from the project color')
assert(overlay_props.slot4=='Slot 4' and overlay_props.destination4=='000000' and overlay_props.source_color4=='0x0022FF')
handlers.file_edit_mapping()
close_mapping()
four_tools,single_tool=false,true
handlers.file_prepare()
timer()
handlers.file_slot('1')
handlers.file_start()
assert(overlay=='brasa__file_start' and overlay_props.first_width=='676' and overlay_props.first_height=='72'
       and overlay_props.hide2=='true' and overlay_props.hide3=='true' and overlay_props.hide4=='true')
print('PASS: visual gallery, folders, offline recovery, file compatibility, slot mapping and confirmed deletion')
