-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
local previews=require('previews')

return function(T,read_status)
 local filename=helix.subject.string('layer_file','')
 local layer=helix.subject.string('layer_label','')
 local image=helix.subject.string('layer_image','')
 local visible=helix.subject.int('layer_visible',0)
 local hint=helix.subject.string('layer_hint','')
 local view,period,pending
 local sending=false
 local seen

 local function update()
  if not view then return end
  local p=read_status().print_stats or {}
  if p.state~='printing' and p.state~='paused' then view:close();return end
  if sending or pending or not p.filename or p.filename=='' then return end
  local number=(p.info or {}).current_layer
  if number and number>0 and seen==number then return end
  local opened=view
  sending=true
  local request=previews.request('current_layer',{filename=p.filename},function(result)
   pending=nil
   if view~=opened then return end
   local current=read_status().print_stats or {}
   if result.filename and result.filename~=current.filename then return end
   local path=previews.path(result.image,'layer')
   if path and tonumber(result.layer) then
    local total=tonumber(result.total) or 0
    seen=result.layer
    layer:set(T(total>0 and 'layers' or 'layer_view_index',seen,total))
    image:set(path)
    visible:set(1)
   elseif result.layer then
    seen=result.layer
    visible:set(0)
    hint:set(T('layer_view_unavailable'))
   elseif not number or number==0 then
    hint:set(T('layer_view_wait'))
   else
    hint:set(T('layer_view_loading'))
   end
  end)
  sending=false
  if view==opened then pending=request elseif request then request:cancel() end
 end

 helix.ui.on('show_current_layer',function()
  local p=read_status().print_stats or {}
  if view or (p.state~='printing' and p.state~='paused') then return end
  seen=nil;visible:set(0);image:set('')
  layer:set('');hint:set(T('layer_view_loading'))
  filename:set((p.filename or ''):gsub('.*/',''))
  view=submenus.show('brasa__current_layer',{
   title=T('layer_view'),caption=T('layer_view_toolpath'),on_close=function()
    view=nil
    if period then period:cancel();period=nil end
    if pending then pending:cancel();pending=nil end
   end,
  })
  period=helix.timer.every(1200,update)
  update()
 end)
 return function()
  local state=(read_status().print_stats or {}).state
  if view and state~='printing' and state~='paused' then view:close() end
 end
end
