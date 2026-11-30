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
local timer,request,started,overlay,overlay_props,warning
local organized,offline,confirmation,deleted,last_directory
helix={ui={},timer={},moonraker={}}
helix.ui.on=function(event,fn) handlers[event]=fn end
helix.ui.text_width=function(text) return utf8.len(text)*10 end
helix.ui.overlay=function(name,attributes)
 overlay=name;overlay_props=attributes
 return {close=attributes.on_close}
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
 if method=='server.files.get_directory' then
  last_directory=params.path
  if offline then return nil end
  if organized and params.path=='gcodes' then
   return {dirs={{dirname='Pasta'},{dirname='Vazia'},{dirname='.thumbs'}},files={{filename='projeto.3mf',modified=4}}}
  end
  if organized and params.path=='gcodes/Pasta' then
   return {dirs={},files=deleted and {} or {{filename='cupom.gcode',modified=1,size=9,permissions='rw'}}}
  end
  if organized and params.path=='gcodes/Vazia' then return {dirs={},files={}} end
  return {result={dirs={},files={{filename='part.gcode',modified=2},{filename='Nome comprido da peça com muito mais texto.gcode',modified=1}}}}
 end
 if method=='server.database.post_item' then request=params.value;return {} end
 if method=='server.database.get_item' and params.key=='file_plan' then
  return {value={filename=request.filename,nonce=request.nonce,size=9,modified=1,tools={
   {tool=0,material='PLA',color='#FF0000'},
   {tool=1,material='PETG',color='#FFFFFF'},
  }}}
 end
 if method=='server.files.metadata' then
  return {size=9,modified=1,layer_count=8,estimated_time=284,filament_weight_total=1.56,
          thumbnails={{relative_path='.thumbs/part.png',width=140,height=110}}}
 end
 if method=='printer.print.start' then started=params.filename;return {result='ok'} end
 if method=='server.files.delete_file' then deleted=params.path;return {} end
end
loadfile(root..'/files.lua')()(S,function(k,...)
 if k=='file_step' then return ('%d/%d %s'):format(...) end
 return k
end,function() return true end,
 function() return status end,function(script)commands[#commands+1]=script;return true end,
 function(hex)return hex end,nil,function(title,message,opts)confirmation={title=title,message=message,opts=opts} end)
handlers.files()
assert(overlay=='brasa__files' and S.file_name1:get()=='part' and S.file_count:get()==2)
assert(S.file_name2:get():find('\n',1,true) and S.file_name2:get():sub(-3)=='…')
assert(S.file_thumb1:get():find('.thumbs/part.png',1,true) and not request)
handlers.file_choose('1')
assert(overlay=='brasa__file_detail' and not request and overlay_props.duration=='file_minutes' and overlay_props.mass=='1,56 g')
handlers.file_prepare()
assert(overlay=='brasa__file_mapping' and not started and request.filename=='part.gcode')
timer()
assert(S.job_stage:get()==1 and S.job_slot3:get()==2 and S.job_slot2:get()==-1 and S.job_slot4:get()==-1)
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
handlers.file_choose('3')
assert(overlay_props.print=='file_compatibility')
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
print('PASS: visual gallery, folders, offline recovery, file compatibility, slot mapping and confirmed deletion')
