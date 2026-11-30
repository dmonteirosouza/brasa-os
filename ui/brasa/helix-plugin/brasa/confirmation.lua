-- SPDX-License-Identifier: GPL-3.0-or-later
return function(T)
 local current
 helix.ui.on('confirm_action',function(answer)
  if not current or current.answer or not current.handle:is_open() then return end
  current.answer=answer
  current.handle:close()
 end)
 return function(title,message,opts)
  if current then return end
  local dialog={}
  dialog.handle=helix.ui.dialog('brasa__confirmation',{
   title=title,message=message,
   icon=opts.severity=='warning' and 'alert' or 'info',
   tone=opts.severity=='warning' and 'warning' or 'secondary',
   primary_variant=opts.severity=='warning' and 'danger' or 'primary',
   primary=opts.confirm_text or T('confirm'),
   cancel=opts.cancel_text or T('cancel'),
   hide_cancel=opts.on_confirm and 'false' or 'true',
   on_close=function(how)
    if current~=dialog then return end
    current=nil
    if how=='plugin' and dialog.answer=='accept' and opts.on_confirm then opts.on_confirm() end
   end,
  })
  current=dialog
 end
end
