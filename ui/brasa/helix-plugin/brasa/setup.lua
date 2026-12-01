-- SPDX-License-Identifier: GPL-3.0-or-later
return function(T, get_theme, apply_theme, get_network, open_wifi, leave_more, printer)
 local settings=helix.settings
 local steps={language=1,theme=2,wifi=3,name=4}
 local icons={language='translate',theme='palette',wifi='wifi',name='pencil'}
 local surface, wifi_open

 local function step()
  local value=settings.get('setup_step')
  return steps[value] and value or nil
 end

 local function show()
  local current=step()
  if surface or wifi_open or not current then return end
  local attrs={
   title=T('setup_title'), heading=T('setup_'..current..'_heading'),
   detail=T('setup_'..current..'_detail'), note=T('setup_'..current..'_note'),
   language=T('language'), theme=T('appearance'), wifi='Wi-Fi', name_label=T('setup_name'),
   action=T(current=='name' and 'setup_finish' or 'setup_next'),
   back=T(current=='language' and 'setup_later' or 'setup_back'),
   back_icon=current=='language' and 'clock' or 'chevron_left',
   action_icon=current=='name' and 'check_circle' or 'chevron_right',
   later=T('setup_later'), hide_later=current=='language' and 'true' or 'false',
   on_close=function()surface=nil end,
  }
  for name,number in pairs(steps) do
   local state=steps[current]>number and 'setup_done' or steps[current]==number and 'setup_current' or 'setup_pending'
   attrs[name..'_status']=T(state)
   attrs[name..'_tone']=steps[current]>=number and 'secondary' or 'muted'
   attrs[name..'_icon']=steps[current]>number and 'check_circle' or icons[name]
  end

  local function choice(side,title,detail,icon,mark,highlight)
   attrs[side..'_title']=title
   attrs[side..'_detail']=detail
   attrs[side..'_icon']=icon
   attrs[side..'_mark']=mark
   attrs[side..'_border']=highlight and '#primary' or '#border'
  end
  local function select_option(side,title,icon,selected)
   choice(side,title,T(selected and 'setup_selected' or 'setup_select'),icon,
          selected and 'check_circle' or 'chevron_right',selected)
  end
  if current=='language' then
   local english=settings.get('language')=='en'
   select_option('left','Português','translate',not english)
   select_option('right','English','translate',english)
  elseif current=='theme' then
   local theme=settings.get('setup_theme')
   if theme~='light' and theme~='dark' then theme=get_theme() end
   select_option('left',T('theme_light'),'lightbulb_on',theme=='light')
   select_option('right',T('theme_dark'),'lightbulb_outline',theme=='dark')
  elseif current=='wifi' then
   local network=get_network()
   local connected=network.wifi or network.ethernet
   if not connected then attrs.note=T('setup_wifi_offline_note') end
   local status=network.ssid
   if not status or status=='' then
    status=T(network.wifi and 'ssid_unknown' or network.ethernet and 'ethernet' or 'network_offline')
   end
   choice('left',T('setup_network_current'),status,'wifi',
          connected and 'check_circle' or 'alert_circle',connected)
   choice('right',T('setup_network_choose'),T('setup_network_detail'),'magnify','chevron_right',false)
  else
   choice('left',T('setup_name'),printer.get(),'pencil','chevron_right',true)
   attrs.left_width='676'
   attrs.hide_right='true'
  end
  attrs.left_clickable=current=='wifi' and 'false' or 'true'
  surface=helix.ui.overlay('brasa__setup',attrs)
 end

 local function close()
  if surface then surface:close() end
 end

 local function redraw()
  close()
  helix.timer.after(150,show)
 end

 helix.ui.on('setup_open',function()
  if surface or wifi_open then return end
  if not step() then settings.set('setup_step','language') end
  leave_more()
  helix.timer.after(150,show)
 end)
 helix.ui.on('setup_choice',function(side)
  if not surface or (side~='left' and side~='right') then return end
  local current=step()
  if current=='language' then
   local value=side=='left' and 'pt' or 'en'
   if (settings.get('language') or 'pt')==value then return end
   settings.set('language',value)
   redraw()
  elseif current=='theme' then
   settings.set('setup_theme',side=='left' and 'light' or 'dark')
   redraw()
  elseif current=='wifi' and side=='right' then
   close()
   wifi_open=true
   local function resume()
    wifi_open=false
    helix.timer.after(150,show)
   end
   helix.timer.after(150,function()
    if not open_wifi(resume) then resume() end
   end)
  elseif current=='name' and side=='left' then
   local owner=surface
   printer.edit(function()if surface==owner then redraw() end end)
  end
 end)
 helix.ui.on('setup_next',function()
  if not surface then return end
  local current=step()
  if current=='language' then
   settings.set('setup_step','theme')
   redraw()
  elseif current=='theme' then
   local theme=settings.get('setup_theme')
   -- Persist the destination before requesting a theme that can restart the panel.
   settings.set('setup_step','wifi')
   if theme=='light' or theme=='dark' then
    settings.set('setup_theme','none')
    apply_theme(theme)
   end
   redraw()
  elseif current=='wifi' then
   settings.set('setup_step','name')
   redraw()
  elseif current=='name' then
   settings.set('setup_step','done')
   close()
   helix.ui.toast(T('setup_finished'),'success')
  end
 end)
 helix.ui.on('setup_back',function()
  if not surface then return end
  local current=step()
  if current=='language' then
   close()
  else
   settings.set('setup_step',({theme='language',wifi='theme',name='wifi'})[current])
   redraw()
  end
 end)
 helix.ui.on('setup_later',close)
 return show
end
