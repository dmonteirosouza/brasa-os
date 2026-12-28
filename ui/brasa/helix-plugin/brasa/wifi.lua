-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
-- Credentials pass directly to the local touchscreen RPC from the masked editor.
local model=require('model')
local page_size=5
local first_row,row_height,row_pitch,footer=55,46,58,345

return function(T,confirm)
 local view,timer
 local canvas=helix.canvas('wifi')
 local networks,page,operation,message={},1,'idle',''
 local target,phase,misses=nil,nil,0
 local syncing,submitting=false,false
 local phases={link='wifi_joining',auth='wifi_auth',address='wifi_address',finishing='wifi_finishing'}
 local outcomes={
  scanned='wifi_scanned',connected='wifi_joined',busy='wifi_busy',
  scan_failed='wifi_scan_failed',join_failed='wifi_join_failed',
  invalid='wifi_invalid',unavailable='wifi_unavailable',
 }
 local function targeted(entry)
  return target and entry.ssid==target.ssid and entry.security==target.security
 end
 local function text(x,y,value,font,color)
  canvas:text(x,y,value,{font=font or 'small',color=color or 'text'})
 end
 local function card(x,y,w,h,active)
  canvas:rect(x,y,w,h,{fill=active and 'elevated_bg' or 'card_bg',
                       border=active and 'secondary' or 'border',border_width=1,radius=10})
 end
 local function button(x,y,w,h,label,enabled,inset,primary)
  card(x,y,w,h,primary and enabled)
  model.button_caption(canvas,x,y,w,h,label,enabled and 'text' or 'text_muted',inset)
 end
 local function pages()
  return math.max(1,math.ceil(#networks/page_size))
 end
 local function draw()
  if not view then return end
  canvas:clear()
  local joining=operation=='join' or submitting
  local hint=(operation=='scan' or operation=='cached') and 'wifi_scanning'
      or joining and (phases[phase] or 'wifi_joining')
      or message=='join_failed' and target and target.saved and 'wifi_saved_failed'
      or outcomes[message] or 'wifi_select_hint'
  if #networks>0 then
   card(0,0,362,43,false)
   canvas:rect(11,9,25,25,{fill='secondary',opa=40,radius=7})
   model.button_caption(canvas,11,9,25,25,'i','secondary')
   text(45,11,model.title_lines(T(hint),306,1,'small'),'small',hint=='wifi_joined' and 'success' or 'text')
  end
  button(374,0,125,43,T('wifi_details'),true,18)
  button(511,0,165,43,T('wifi_scan'),operation=='idle' and not submitting,24,true)
  for i=1,page_size do
   local entry=networks[(page-1)*page_size+i]
   if entry then
    local y=first_row+(i-1)*row_pitch
    local pending=joining and targeted(entry)
    card(0,y,676,row_height,entry.active or pending)
    local strength=math.max(0,math.min(100,tonumber(entry.signal) or 0))
    local bars=math.ceil(strength/25)
    local signal_color=entry.active and 'success' or pending and 'warning' or 'secondary'
    canvas:rect(11,y+7,38,32,{fill=signal_color,opa=38,radius=8})
    for bar=1,4 do
     local height=4+bar*3
     canvas:rect(17+(bar-1)*7,y+32-height,4,height,
                 {fill=bar<=bars and signal_color or 'text_muted',opa=bar<=bars and 100 or 35,radius=2})
    end
    text(61,y+11,model.title_lines(entry.ssid,343,1,'body'),'body')
    local security=entry.security=='open' and 'wifi_open' or entry.security=='unsupported' and 'wifi_unsupported' or 'wifi_secure'
    local tag=T(pending and 'wifi_joining' or entry.active and 'connected' or entry.saved and 'wifi_saved' or security)
    local tag_width=helix.ui.text_width(tag,'xs')
    local tag_color=entry.active and 'success' or (pending or security=='wifi_unsupported') and 'warning'
                     or entry.saved and 'secondary' or 'text_muted'
    canvas:rect(578-tag_width-20,y+10,tag_width+20,26,{fill=tag_color,opa=36,radius=8})
    text(568-tag_width,y+14,tag,'xs',tag_color)
    local signal_text=entry.seen==false and '—' or ('%d%%'):format(strength)
    text(629-helix.ui.text_width(signal_text,'small'),y+11,signal_text,'small','text_muted')
    canvas:line(647,y+18,652,y+23,{color='secondary',width=2})
    canvas:line(652,y+23,647,y+28,{color='secondary',width=2})
   end
  end
  if #networks==0 then
   local scanning=operation=='scan' or operation=='cached'
   local unavailable=message=='unavailable' or message=='scan_failed'
   local title=scanning and 'wifi_scanning' or joining and hint
       or unavailable and (outcomes[message] or 'wifi_unavailable') or 'wifi_no_networks'
   local detail=(scanning or joining) and 'state_wait_detail'
       or unavailable and 'wifi_unavailable_detail' or 'wifi_no_networks_detail'
   model.status_card(canvas,0,first_row,676,T(title),T(detail),unavailable and 'warning'
                     or (scanning or joining) and 'loading' or nil)
  end
  if pages()>1 then
   button(0,footer,153,42,T('file_previous'),page>1,14)
   button(523,footer,153,42,T('file_next'),page<pages(),-14)
   local left=page>1 and 'secondary' or 'text_muted'
   local right=page<pages() and 'secondary' or 'text_muted'
   canvas:line(23,footer+15,18,footer+21,{width=2,color=left})
   canvas:line(18,footer+21,23,footer+27,{width=2,color=left})
   canvas:line(651,footer+15,656,footer+21,{width=2,color=right})
   canvas:line(656,footer+21,651,footer+27,{width=2,color=right})
   model.button_caption(canvas,154,footer,368,42,T('wifi_page',page,pages()),'text_muted')
  end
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
   misses=0
   networks=data.networks
   page=math.min(page,pages())
   operation=data.operation or 'idle'
   message=data.result or ''
   target=type(data.target)=='table' and data.target or nil
   phase=data.phase
  else
   misses=misses+1
   if operation~='join' or misses>=6 then operation='idle';message='unavailable' end
  end
  draw()
 end
 local function list(rescan)
  if not view or submitting or operation~='idle' then return end
  operation,message=rescan and 'scan' or 'cached',''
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
  if not view or submitting or operation~='idle' or message=='unavailable' then return end
  target={ssid=entry.ssid,security=entry.security,saved=password==nil}
  phase,misses='link',0
  submitting=true
  draw()
  local data=rpc('join',{ssid=entry.ssid,security=entry.security,password=password})
  submitting=false
  if not view then return end
  if data and data.result=='started' then operation='join'
  else message=data and data.result or 'unavailable' end
  draw()
 end
 local enter_password=require('wifi_password')(T,connect)
 local function open(on_close)
  if view or syncing or submitting then return end
  networks,page,operation,message,target,phase,misses={},1,'idle','',nil,nil,0
  view=submenus.show('brasa__wifi',{title=T('wifi_title'),on_close=function()
   if timer then timer:cancel();timer=nil end
   view=nil
   if on_close then on_close() end
  end})
  if not view then return end
  timer=helix.timer.every(850,update)
  list(false)
  return true
 end
 helix.ui.on('wifi',function()open()end)
 helix.ui.on('wifi_scan',function()list(true)end)
 helix.ui.on('wifi_page',function(direction)
  if not view then return end
  local candidate=page+(direction=='next' and 1 or -1)
  if candidate>=1 and candidate<=pages() then page=candidate;draw() end
 end)
 helix.ui.on('wifi_select',function(arg)
  if not view or operation~='idle' or submitting or message=='unavailable' then return end
  local n=tonumber(arg)
  if not n or n<1 or n>page_size then return end
  local entry=networks[(page-1)*page_size+n]
  if not entry then return end
  if entry.active then helix.ui.toast(T('wifi_already_connected'),'info');return end
  if entry.security=='unsupported' then helix.ui.toast(T('wifi_unsupported'),'warning');return end
  if entry.saved and not (message=='join_failed' and targeted(entry)) then connect(entry);return end
  if entry.security=='open' then
   confirm(T('wifi_connect'),T('wifi_switch',entry.ssid),{
    confirm_text=T('wifi_connect'),on_confirm=function()connect(entry,'')end,
   })
   return
  end
  enter_password(entry)
 end)
 return open
end
