local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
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
local timer,confirm,request,started,overlay,warning
local last_params
helix={ui={},timer={},moonraker={}}
helix.ui.on=function(event,fn) handlers[event]=fn end
helix.ui.overlay=function(name)
 overlay=name
 return {close=function()end}
end
helix.ui.toast=function(message) warning=message end
helix.ui.confirm=function(_,_,options) confirm=options.on_confirm end
helix.timer.every=function(_,fn)
 timer=fn
 return {cancel=function() end}
end
helix.moonraker.call=function(method,params)
 last_params=params
 if method=='server.files.list' then
  return {result={{path='part.gcode',modified=1}}}
 end
 if method=='server.database.post_item' then request=params.value;return {} end
 if method=='server.database.get_item' and params.key=='file_plan' then
  return {value={filename=request.filename,nonce=request.nonce,size=9,modified=1,tools={
   {tool=0,material='PLA',color='#FF0000'},
   {tool=1,material='PETG',color='#FFFFFF'},
  }}}
 end
 if method=='server.files.metadata' then return {size=9,modified=1} end
 if method=='printer.print.start' then started=params.filename;return {result='ok'} end
end
loadfile(root..'/files.lua')()(S,function(k) return k end,function() return true end,
 function() return status end,function(script)commands[#commands+1]=script;return true end,
 function(hex)return hex end)
handlers.files()
assert(overlay=='brasa__files' and S.file_options:get()=='part.gcode' and last_params.root=='gcodes')
handlers.file_choose()
assert(overlay=='brasa__file_mapping' and not started and request.filename=='part.gcode')
timer()
assert(S.job_summary:get():find('Slot 3',1,true) and S.job_summary:get():find('Slot 2',1,true))
assert(not S.job_slots:get():find('Slot 2',1,true),'PETG must be excluded from the PLA choices')
S.job_slot:set(1);handlers.file_slot()
assert(S.job_summary:get():find('Slot 1',1,true))
S.job_slot:set(2);handlers.file_slot()
handlers.file_start()
assert(confirm and not started)
status.ifs.loaded_channels={1,2}
confirm()
assert(not started and #commands==0 and warning=='file_slot_changed','Recheck slot availability before mapping')
status.ifs.loaded_channels={1,2,3}
handlers.file_start()
confirm()
assert(commands[1]=='IFS_MAP_TOOL TOOL=0 SLOT=3' and started=='part.gcode',
       'Map the actual tool number before starting the original file')
print('PASS: saved job lookup, color and material selection, confirm and IFS recheck')
