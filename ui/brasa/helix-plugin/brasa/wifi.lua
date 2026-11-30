-- SPDX-License-Identifier: GPL-3.0-or-later
-- Credentials pass directly to the local touchscreen RPC from the masked editor.
local model=require('model')
local page_size=5

return function(T)
 local view,timer
 local canvas=helix.canvas('wifi')
 local networks,page,operation,message={},1,'idle',''
 local syncing,submitting=false,false
 local outcomes={
  scanned='wifi_scanned',connected='wifi_joined',busy='wifi_busy',
  scan_failed='wifi_scan_failed',join_failed='wifi_join_failed',
  invalid='wifi_invalid',unavailable='wifi_unavailable',
 }
 local function text(x,y,value,font,color)
  canvas:text(x,y,value,{font=font or 'small',color=color or 'text'})
 end
 local function card(x,y,w,h,active)
  canvas:rect(x,y,w,h,{fill=active and 'elevated_bg' or 'card_bg',
                       border=active and 'secondary' or 'border',border_width=1,radius=10})
 end
 local function button(x,y,w,h,label,enabled)
  card(x,y,w,h,false)
  text(x+(w-helix.ui.text_width(label,'small'))/2,y+(h-20)/2,label,'small',enabled and 'text' or 'text_muted')
 end
 local function pages()
  return math.max(1,math.ceil(#networks/page_size))
 end
 local function draw()
  if not view then return end
  canvas:clear()
  local hint=(operation=='scan' or operation=='cached') and 'wifi_scanning'
      or (operation=='join' or submitting) and 'wifi_joining'
      or outcomes[message] or 'wifi_select_hint'
  text(0,10,model.title_lines(T(hint),397,1,'small'),'small','text_muted')
  button(414,0,120,43,T('wifi_details'),true)
  button(546,0,130,43,T('wifi_scan'),operation=='idle' and not submitting)
  for i=1,page_size do
   local entry=networks[(page-1)*page_size+i]
   if entry then
    local y=54+(i-1)*53
    card(0,y,676,46,entry.active)
    text(15,y+11,model.title_lines(entry.ssid,392,1,'body'),'body')
    local security=entry.security=='open' and 'wifi_open' or entry.security=='unsupported' and 'wifi_unsupported' or 'wifi_secure'
    text(424,y+13,T(entry.active and 'connected' or security),'small',entry.active and 'secondary' or 'text_muted')
    text(596,y+13,tostring(entry.signal)..'%','xs','text_muted')
    canvas:line(647,y+18,652,y+23,{color='secondary',width=2})
    canvas:line(652,y+23,647,y+28,{color='secondary',width=2})
   end
  end
  if #networks==0 then
   card(0,54,676,100,false)
   text(16,91,T(operation~='idle' and 'wifi_scanning' or 'wifi_no_networks'),'body','text_muted')
  end
  button(0,329,153,42,T('file_previous'),page>1)
  button(523,329,153,42,T('file_next'),page<pages())
  local pagination=T('wifi_page',page,pages())
  text((676-helix.ui.text_width(pagination,'small'))/2,340,pagination,'small','text_muted')
  canvas:commit()
 end
 local function rpc(method,params)
  local reply=helix.moonraker.call('server.brasa_wifi.'..method,params)
  return reply and type(reply.result)=='table' and reply.result or reply
 end
 local function update()
  if not view or syncing or submitting then return end
  local original=view
  syncing=true
  local data=rpc('status')
  syncing=false
  if view~=original then return end
  if type(data)=='table' and type(data.networks)=='table' then
   networks=data.networks
   page=math.min(page,pages())
   operation=data.operation or 'idle'
   message=data.result or ''
  else
   operation='idle'
   message='unavailable'
  end
  draw()
 end
 local function list(rescan)
  if not view or submitting or operation~='idle' then return end
  operation=rescan and 'scan' or 'cached'
  draw()
  local data=rpc('list',{rescan=rescan})
  if not view then return end
  if not data or data.result~='started' then
   operation='idle'
   message=data and data.result or 'unavailable'
  end
  draw()
 end
 local function connect(entry,password)
  if not view or submitting or operation~='idle' then return end
  submitting=true
  draw()
  local data=rpc('join',{ssid=entry.ssid,security=entry.security,password=password})
  submitting=false
  if not view then return end
  if data and data.result=='started' then operation='join'
  else message=data and data.result or 'unavailable' end
  draw()
 end
 helix.ui.on('wifi',function()
  if view or syncing or submitting then return end
  networks,page,operation,message={},1,'idle',''
  view=helix.ui.overlay('brasa__wifi',{title=T('wifi_title'),on_close=function()
   if timer then timer:cancel();timer=nil end
   view=nil
  end})
  if not view then return end
  timer=helix.timer.every(1600,update)
  list(false)
 end)
 helix.ui.on('wifi_scan',function()list(true)end)
 helix.ui.on('wifi_page',function(direction)
  if not view then return end
  local candidate=page+(direction=='next' and 1 or -1)
  if candidate>=1 and candidate<=pages() then page=candidate;draw() end
 end)
 helix.ui.on('wifi_select',function(arg)
  if not view or operation~='idle' or submitting then return end
  local n=tonumber(arg)
  if not n or n<1 or n>page_size then return end
  local entry=networks[(page-1)*page_size+n]
  if not entry then return end
  if entry.active then helix.ui.toast(T('wifi_already_connected'),'info');return end
  if entry.security=='unsupported' then helix.ui.toast(T('wifi_unsupported'),'warning');return end
  if entry.security=='open' then
   helix.ui.confirm(T('wifi_connect'),T('wifi_switch',entry.ssid),{
    confirm_text=T('wifi_connect'),on_confirm=function()connect(entry,'')end,
   })
   return
  end
  helix.ui.edit_text({
   title=T('wifi_password_for',entry.ssid),placeholder=T('wifi_password'),password=true,max_length=64,
   validate=function(value)
    if entry.security=='sae' and #value>=1 and #value<=63
      or entry.security=='wpa-psk' and (#value>=8 and #value<=63 or #value==64 and value:match('^%x+$')) then
     return true
    end
    return false,T('wifi_invalid_password')
   end,
   on_accept=function(value)connect(entry,value)end,
  })
 end)
end
