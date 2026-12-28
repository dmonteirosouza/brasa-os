-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')

return function(T,guard,read_ifs,command,selected,choice,color_name)
 local view,source,options,saving

 local function available(ifs)
  return type(ifs)=='table' and ifs.connected==true and type(ifs.refill_choices)=='table'
    and type(ifs.refill_preferred)=='table'
 end

 helix.ui.on('reserve',function()
  if view or saving then return end
  local ifs=read_ifs()
  if not available(ifs) then helix.ui.toast(T('reserve_unavailable'),'warning');return end
  source=selected:get()
  local key=tostring(source)
  local saved=ifs.refill_preferred[key] or 0
  options={0}
  local labels={T('reserve_global')}
  local initial=0
  for _,slot in ipairs(ifs.refill_choices[key] or {}) do
   options[#options+1]=slot
   labels[#labels+1]='A'..slot..' · '..color_name(slot)
   if slot==saved then initial=#options-1 end
  end
  local missing=saved~=0 and initial==0
  if missing then
   options[#options+1]=saved
   labels[#labels+1]=T('reserve_missing',saved)
   initial=#options-1
  end
  choice:set(initial)
  view=submenus.show('brasa__reserve',{
   title=T('reserve_title',source),label=T('reserve_label'),
   options=table.concat(labels,'\n'),save=T('save'),
   hint=T(#options==1 and 'reserve_none' or 'reserve_hint'),
   rule=T(ifs.auto_refill and 'reserve_global_on' or 'reserve_global_off'),
   on_close=function()view=nil;options=nil end,
  })
 end)

 helix.ui.on('reserve_save',function()
  if not view or not view:is_open() or saving then return end
  local owner,slot,backup=view,source,options[choice:get()+1]
  if backup==nil then return end
  saving=true
  local ok=guard(false)
  local ifs=read_ifs()
  if not ok or owner~=view or not available(ifs) then saving=false;return end
  local key=tostring(slot)
  if (ifs.refill_preferred[key] or 0)==backup then
   saving=false
   owner:close()
   return
  end
  if backup~=0 then
   local eligible=false
   for _,candidate in ipairs(ifs.refill_choices[key] or {}) do
    if candidate==backup then eligible=true;break end
   end
   if not eligible then
    saving=false
    helix.ui.toast(T('reserve_unavailable'),'warning')
    return
   end
  end
  local saved=command(('IFS_SET_REFILL_BACKUP SLOT=%d BACKUP=%d'):format(slot,backup))
  saving=false
  if saved and view==owner then owner:close() end
 end)
end
