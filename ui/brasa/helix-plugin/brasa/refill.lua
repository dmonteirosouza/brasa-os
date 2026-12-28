-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
local rules={'exact','similar','any'}
local rule_index={exact=0,similar=1,any=2}

return function(T,ready,guard,read_ifs,command,toggle,choice)
 local canvas=helix.canvas('refill_backups')
 local view,baseline,painting
 local saving=false

 local function current()
  local ifs=read_ifs()
  if ready() and type(ifs)=='table' and ifs.connected==true and
     type(ifs.auto_refill)=='boolean' and rule_index[ifs.refill_match]~=nil then return ifs end
 end

 local function set_draft(ifs)
  baseline=ifs and {enabled=ifs.auto_refill,rule=ifs.refill_match}
  toggle:set(not ifs and -1 or (ifs.auto_refill and 1 or 0))
  choice:set(ifs and rule_index[ifs.refill_match] or 0)
 end

 local function draw(ifs)
  local title=T('refill_backups')
  local rule=ifs and T('refill_saved_rule',T('refill_'..ifs.refill_match)) or T('no_data')
  local rows={}
  local loaded,backups={},ifs and ifs.refill_backups
  local presence=ifs and type(ifs.loaded_channels)=='table'
  if presence then
   for _,slot in ipairs(ifs.loaded_channels) do loaded[slot]=true end
  end
  local key={title,rule}
  for slot=1,4 do
   local candidates=type(backups)=='table' and backups[tostring(slot)]
   local found={}
   if type(candidates)=='table' then
    for _,backup in ipairs(candidates) do
     if type(backup)=='number' and backup%1==0 and backup>=1 and backup<=4
        and backup~=slot and (not presence or loaded[backup]) then found[#found+1]='A'..backup end
    end
   end
   local available=#found>0
   local detail=presence and not loaded[slot] and T('empty')
      or available and table.concat(found,' · ')
      or T(type(candidates)=='table' and 'refill_no_backup' or 'no_data')
   rows[slot]={detail=detail,available=available}
   key[#key+1]=detail
  end
  key=table.concat(key,'|')
  if key==painting then return end
  painting=key
  canvas:clear()
  canvas:text(0,2,title,{font='body',color='text'})
  canvas:text(668-helix.ui.text_width(rule,'xs'),7,rule,{font='xs',color='text_muted'})
  for slot,row in ipairs(rows) do
   local x=(slot-1)*169
   local accent=row.available and 'secondary' or 'text_muted'
   canvas:rect(x,34,161,59,{fill='card_bg',border='border',border_width=1,radius=10})
   canvas:text(x+12,43,'A'..slot,{font='small',color='text'})
   canvas:text(x+12,66,row.detail,{font='xs',color=accent})
  end
  canvas:commit()
 end

 local function refresh()
  if not view or not view:is_open() then return end
  local ifs=current()
  if (ifs==nil)~=(baseline==nil) then set_draft(ifs) end
  draw(ifs)
 end

 helix.ui.on('refill',function()
  if view or saving then return end
  painting=nil
  set_draft(current())
  local options={}
  for i,rule in ipairs(rules) do options[i]=T('refill_'..rule) end
  view=submenus.show('brasa__refill',{
   title=T('refill_title'),enable=T('refill_enable'),match=T('refill_match'),
   options=table.concat(options,'\n'),save=T('save'),
   hint=T('refill_hint'),unavailable=T('refill_unavailable'),
   on_open=function()draw(current())end,
   on_close=function()view=nil;baseline=nil end,
  })
 end)

 helix.ui.on('refill_toggle',function()
  if view and view:is_open() and baseline and not saving then toggle:set(1-toggle:get()) end
 end)

 helix.ui.on('refill_save',function()
  if not view or not view:is_open() or not baseline or saving then return end
  local owner,original=view,baseline
  local draft,rule=toggle:get(),rules[choice:get()+1]
  if (draft~=0 and draft~=1) or not rule then return end
  saving=true
  local checked=guard(true)
  local ifs=checked and current()
  if not ifs or view~=owner or not owner:is_open() then saving=false;return end
  local args={}
  local enabled=draft==1
  -- Preserve any externally changed field the operator did not edit.
  if enabled~=original.enabled and enabled~=ifs.auto_refill then args[#args+1]='ENABLE='..draft end
  if rule~=original.rule and rule~=ifs.refill_match then args[#args+1]='MATCH='..rule end
  local saved=#args==0 or command('IFS_AUTO_REFILL '..table.concat(args,' '))
  saving=false
  if saved and view==owner then owner:close() end
 end)

 return refresh
end
