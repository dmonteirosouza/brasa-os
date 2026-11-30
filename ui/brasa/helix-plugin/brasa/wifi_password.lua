-- SPDX-License-Identifier: GPL-3.0-or-later
-- The draft lives in this editor and is sent only when Connect is pressed.
local model=require('model')
local letters={'1234567890','qwertyuiop','asdfghjkl-','zxcvbnm.,_'}
local symbols={'!@#$%^&*()','`~+=[]{}\\|',':;"\'<>,./?','-_'}

return function(T,connect)
 local canvas=helix.canvas('wifi_password')
 local keys=helix.canvas('wifi_keys')
 local view,network,hide_timer
 local value,caps,symbols_on,revealed='',false,false,false

 local function button(x,y,w,h,label,selected)
  keys:rect(x,y,w,h,{fill=selected and 'elevated_bg' or 'card_bg',
   border=selected and 'secondary' or 'border',border_width=1,radius=9})
  keys:text(x+(w-helix.ui.text_width(label,'small'))/2,y+(h-20)/2,label,
              {font='small',color='text'})
 end
 local function character(row,col)
  local char=(symbols_on and symbols or letters)[row]:sub(col,col)
  return caps and char:upper() or char
 end
 local function display_value()
  local content=revealed and value or ('•'):rep(utf8.len(value))
  local start=1
  while helix.ui.text_width((start>1 and '…' or '')..content:sub(start),'body')>530 do
   start=utf8.offset(content,2,start)
  end
  return (start>1 and '…' or '')..content:sub(start)
 end
 local function draw()
  if not view then return end
  canvas:clear()
  canvas:text(0,8,model.title_lines(network.ssid,448,1,'body'),{font='body',color='text'})
  canvas:rect(0,47,551,48,{fill='card_bg',border='secondary',border_width=1,radius=10})
  canvas:text(12,60,value=='' and T('wifi_password') or display_value(),
              {font='body',color=value=='' and 'text_muted' or 'text'})
  canvas:rect(563,47,113,48,{fill='card_bg',border='border',border_width=1,radius=10})
  canvas:text(598,61,T(revealed and 'wifi_hide' or 'wifi_show'),{font='small',color='text'})
  canvas:commit()
 end
 local function draw_keys()
  keys:clear()
  button(466,0,210,39,T('wifi_system_keyboard'),false)
  for row=1,4 do
   for col=1,10 do
    local char=character(row,col)
    if char~='' then button((col-1)*68,108+(row-1)*52,64,46,char,false) end
   end
  end
  button(0,322,103,49,'Aa',caps and not symbols_on)
  button(111,322,87,49,symbols_on and 'ABC' or '#+=',symbols_on)
  button(206,322,180,49,T('wifi_space'),false)
  button(394,322,128,49,T('wifi_backspace'),false)
  button(530,322,146,49,T('wifi_connect'),true)
  keys:commit()
 end
 local function mask()
  if hide_timer then hide_timer:cancel();hide_timer=nil end
  revealed=false
 end
 local function close()
  mask()
  view,network,value=nil,nil,''
  canvas:clear()
  canvas:commit()
  keys:clear()
  keys:commit()
 end
 local function append(char)
  if #value+#char<=64 then value=value..char end
 end
 local function valid()
  if network.security=='sae' then return #value>=1 and #value<=63 end
  return #value>=8 and (#value<=63 or #value==64 and value:match('^%x+$'))
 end

 helix.ui.on('wifi_key',function(arg)
  if not view then return end
  local key=tonumber(arg)
  if not key or key<1 or key>40 or key%1~=0 then return end
  append(character(math.floor((key-1)/10)+1,(key-1)%10+1))
  draw()
 end)
 helix.ui.on('wifi_keyboard_action',function(action)
  if not view then return end
  if action=='caps' then caps=not caps;symbols_on=false;draw_keys();return
  elseif action=='symbols' then symbols_on=not symbols_on;draw_keys();return
  elseif action=='space' then append(' ')
  elseif action=='backspace' then
   local last=utf8.offset(value,-1)
   if last then value=value:sub(1,last-1) end
  elseif action=='eye' then
   if revealed then mask()
   else
    revealed=true
    hide_timer=helix.timer.after(12000,function()hide_timer=nil;revealed=false;draw()end)
   end
  elseif action=='system' then
   mask()
   helix.ui.edit_text({
    title=T('wifi_password_for',network.ssid),placeholder=T('wifi_password'),password=true,
    value=value,max_length=64,
    validate=function(input)return #input<=64,T('wifi_invalid_password') end,
    on_accept=function(input)if view then value=input;draw() end end,
   })
  elseif action=='connect' then
   if not valid() then helix.ui.toast(T('wifi_invalid_password'),'warning');return end
   local entry,password=network,value
   view:close()
   connect(entry,password)
   return
  end
  draw()
 end)

 return function(entry)
  if view then return end
  network,caps,symbols_on=entry,false,false
  view=helix.ui.overlay('brasa__wifi_password',{title=T('wifi_password'),on_close=close})
  if view then draw_keys();draw() else close() end
 end
end
