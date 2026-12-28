-- SPDX-License-Identifier: GPL-3.0-or-later
local M={}
local open={}

function M.show(component,attrs)
 local existing=open[component]
 if existing and existing.handle:is_open() then return existing.handle end
 local record={}
 local on_close=attrs.on_close
 attrs.on_close=function(reason)
  if open[component]==record then open[component]=nil end
  if on_close then on_close(record.dismissed and 'sidebar' or reason) end
  if record.done then record.done() end
 end
 record.handle=helix.ui.overlay(component,attrs)
 if record.handle then open[component]=record end
 return record.handle
end

function M.has_open()
 return next(open)~=nil
end

function M.dismiss(done)
 local closing={}
 for _,record in pairs(open) do closing[#closing+1]=record end
 local remaining=#closing
 if remaining==0 then return done() end
 for _,record in ipairs(closing) do
  record.dismissed=true
  record.done=function()
   remaining=remaining-1
   if remaining==0 then done() end
  end
  record.handle:close()
 end
end

return M
