-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
return function(T, ready, choice, enabled)
 local view
 local dragging=false
 local function read()
  if not ready() then return nil end
  local response=helix.moonraker.query({ad5x_sound={'speaker','enabled','volume'}})
  local result=response and (response.result or response)
  local sound=result and result.status and result.status.ad5x_sound
  if sound and sound.speaker==true and type(sound.enabled)=='boolean' and
   type(sound.volume)=='number' and sound.volume>=0 and sound.volume<=100 and sound.volume%1==0 then
   return sound
  end
 end
 local function sync(sound)
  enabled:set(not sound and -1 or (sound.enabled and 1 or 0))
  choice:set(sound and sound.volume or 0)
 end
 local function open()
  if view and view:is_open() then return end
  local sound=read()
  sync(sound)
  view=submenus.show('brasa__sounds',{
   title=T('sounds'),alerts=T('sound_alerts'),volume=T('sound_volume'),
   test=T('sound_test'),hint=T(sound and 'sound_hint' or 'sound_unavailable'),
   on_close=function()view=nil;dragging=false end,
  })
 end
 local function send(line)
  local ok=helix.gcode(line)
  if not ok then helix.ui.toast(T('sound_failed'),'warning') end
 end
 local function current()
  if view and view:is_open() then return read() end
 end
 helix.ui.on('sounds',open)
 helix.ui.on('sound_toggle',function()
  local sound=current()
  if sound and enabled:get()>=0 then
   local enable=enabled:get()==0
   if enable~=sound.enabled then send('SOUND_SETUP ENABLE='..(enable and '1' or '0')) end
  end
  if view and view:is_open() then sync(read()) end
 end)
 helix.ui.on('sound_volume_press',function()
  dragging=view~=nil and view:is_open() and enabled:get()>=0
 end)
 helix.ui.on('sound_volume_abort',function()
  dragging=false
  if view and view:is_open() then sync(read()) end
 end)
 helix.ui.on('sound_volume_release',function()
  if not dragging then return end
  dragging=false
  local sound=current()
  local volume=choice:get()
  if sound and volume>=0 and volume<=100 and volume~=sound.volume then
   send(('SOUND_SETUP VOLUME=%d'):format(volume))
  end
  if view and view:is_open() then sync(read()) end
 end)
 helix.ui.on('sound_test',function()
  local sound=current()
  if sound and sound.enabled then
   if sound.volume>0 then send('M300 S880 P180') else helix.ui.toast(T('sound_silent'),'warning') end
  end
 end)
end
