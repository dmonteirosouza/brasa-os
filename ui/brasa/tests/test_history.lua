-- History snapshot metadata and the reprint handoff.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local handlers,rpc_calls={},{}
local overlay,properties,drawn,thumbnail,opened
local timer,preview_request
local canceled={filename='nested/Peça.gcode',status='cancelled',exists=false,
 start_time=1709251140,total_duration=22.7,filament_used=37,
 metadata={filament_total=100,filament_weight_total=2,estimated_time=45,
  thumbnails={{relative_path='.thumbs/Peça.png',width=192,height=144}}}}
local completed={filename='completed.gcode',status='completed',exists=true,
 start_time=1709251200,total_duration=920,
 metadata={filament_weight_total=205,thumbnails={{relative_path='.thumbs/completed.png',width=192,height=144}}}}
local fail,empty=false,false
helix={
 ui={
  on=function(event,fn) handlers[event]=fn end,
  overlay=function(component,props)
   overlay,properties=component,props
   return {close=props.on_close}
  end,
  text_width=function(value) return utf8.len(value)*8 end,
 },
 canvas=function()
  return {clear=function()drawn={} end,rect=function()end,circle=function()end,line=function()end,
   text=function(_,_,_,value) drawn[#drawn+1]=value end,commit=function()end}
 end,
 settings={get=function() return 'pt' end},
 timer={every=function(_,fn) timer=fn;return {cancel=function()end} end},
 moonraker={call=function(method,args)
  if method=='server.database.post_item' and args.key=='file_thumbnail_request' then
   preview_request=args.value
   return {}
  end
  if method=='server.database.get_item' and args.key=='file_thumbnail' then
   return {value={id=preview_request.id,images={['completed.gcode']='brasa-thumb-abcd.png'}}}
  end
  assert(method=='server.history.list' and args.limit==5 and args.order=='desc','History must only read one page')
  rpc_calls[#rpc_calls+1]=args.start
  if fail then return nil,'Disconnected' end
  if empty then return {result={jobs={}}} end
  if args.start==0 then
   return {result={jobs={canceled,
    {filename='second.gcode',status='completed'},
    {filename='third.gcode',status='error'},
    {filename='fourth.gcode',status='cancelled'},completed}}}
  end
  assert(args.start==4)
  return {jobs={completed}}
 end},
}
local pt=require('locales.pt')
require('history')(function(key,...) return select('#',...)>0 and pt[key]:format(...) or pt[key] end,
 {set=function(_,value) thumbnail=value end}, function(path) opened=path end)
handlers.history()
assert(overlay=='brasa__history' and #rpc_calls==1 and rpc_calls[1]==0)
assert(table.concat(drawn,'\n'):find('29/02/2024 · 23:59 UTC',1,true))
local close=properties.on_close
handlers.history_job('1')
assert(overlay=='brasa__history_detail' and properties.filename=='Peça.gcode')
assert(properties.status=='Cancelada' and properties.material=='0,74 g')
assert(properties.estimate=='0 min 45 s' and properties.file_state=='Arquivo removido ou alterado')
assert(properties.hide_reprint=='true')
handlers.history_reprint()
assert(not opened)
assert(thumbnail:find('file-placeholder.png',1,true))
properties.on_close()
for index,name in ipairs({'second.gcode','third.gcode','fourth.gcode'}) do
 handlers.history_job(tostring(index+1))
 assert(overlay=='brasa__history_detail' and properties.filename==name)
 properties.on_close()
end
assert(#rpc_calls==1,'Opening a row must use metadata from the already loaded page')
handlers.history_page('next')
assert(#rpc_calls==2 and rpc_calls[2]==4)
handlers.history_job('1')
assert(preview_request.files[1]=='completed.gcode')
timer()
assert(thumbnail:find('.thumbs/brasa-thumb-abcd.png',1,true))
assert(properties.material=='—','Missing measured usage must not show the slicer estimate as consumed')
assert(properties.hide_reprint=='false')
handlers.history_reprint()
assert(opened=='completed.gcode','Reprint must open the exact saved file')
handlers.history_page('next')
assert(#rpc_calls==2,'Last page has no next request')
handlers.history_page('previous')
assert(#rpc_calls==3 and rpc_calls[3]==0)
close()
fail=true
handlers.history()
local function contains(value) return table.concat(drawn,'\n'):find(value,1,true)~=nil end
assert(contains(pt.history_unavailable) and contains(pt.history_unavailable_detail))
fail,empty=false,true
handlers.history_refresh()
assert(contains(pt.history_empty) and contains(pt.history_empty_detail))
empty=false
handlers.history_refresh()
assert(contains('Peça.gcode') and not contains(pt.history_unavailable))
print('PASS: bounded read-only history, status, timestamp, original metadata, missing data and pagination')
