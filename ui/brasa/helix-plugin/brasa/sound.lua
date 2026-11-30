-- SPDX-License-Identifier: GPL-3.0-or-later
return function(T, ready, choice, enabled)
 local view
 local levels={}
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
  if not sound then return end
  for i,level in ipairs(levels) do
   if level==sound.volume then choice:set(i-1);return end
  end
 end
 local function open()
  if view and view:is_open() then return end
  local sound=read()
  levels={}
  for level=0,100,5 do levels[#levels+1]=level end
  if sound and sound.volume%5~=0 then
   levels[#levels+1]=sound.volume
   table.sort(levels)
  end
  local labels={}
  for i,level in ipairs(levels) do labels[i]=('%d%%'):format(level) end
  sync(sound)
  view=helix.ui.overlay('brasa__sounds',{
   title=T('sounds'),alerts=T('sound_alerts'),volume=T('sound_volume'),
   test=T('sound_test'),hint=T(sound and 'sound_hint' or 'sound_unavailable'),
   options=table.concat(labels,'\n'),on_close=function()view=nil end,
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
 helix.ui.on('sound_volume',function()
  local sound=current()
  local volume=levels[choice:get()+1]
  if sound and volume and volume~=sound.volume then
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
