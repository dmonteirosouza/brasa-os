-- SPDX-License-Identifier: GPL-3.0-or-later
local M={}
local session=tostring({}):gsub('%s','')
local sequence=0
local gcode_root='A:/data/ad5x/printer_data/gcodes/'

function M.path(name,kind)
 if type(name)=='string' and name:match('^brasa%-'..kind..'%-%x+%.png$') and #name<70 then
  return gcode_root..'.thumbs/'..name
 end
end

function M.slicer_thumbnail(filename,metadata)
 if type(filename)~='string' or filename=='' or filename:sub(1,1)=='/' or filename:sub(-1)=='/'
    or filename:find('//',1,true) or filename:find('[%c:\\]') then return end
 for part in filename:gmatch('[^/]+') do
  if part:sub(1,1)=='.' then return end
 end
 if type(metadata)~='table' or type(metadata.thumbnails)~='table' then return end
 local best,area=nil,0
 for _,thumbnail in ipairs(metadata.thumbnails) do
  if type(thumbnail)=='table' then
   local path,w,h=thumbnail.relative_path,thumbnail.width,thumbnail.height
   if type(path)=='string' and path:match('^%.thumbs/[^/]+%.png$') and not path:find('[%c:\\]')
      and type(w)=='number' and type(h)=='number' and w>0 and h>0 and w<=512 and h<=512 and w*h>area then
    best,area=path,w*h
   end
  end
 end
 if best then return gcode_root..(filename:match('^.*/') or '')..best end
end

function M.request(key,values,receive)
 sequence=sequence+1
 local id=session..'-'..sequence
 values.id=id
 local timer,attempts=nil,0
 local processed,heartbeat
 local function poll()
  attempts=attempts+1
  local reply=helix.moonraker.call('server.database.get_item',{namespace='brasa-ui',key=key})
  local result=reply and (reply.result or reply).value
  if result and result.id==id and result.pending then
   if result.heartbeat~=heartbeat then
    heartbeat=result.heartbeat
    attempts=0
   end
   if result.processed~=processed then
    processed=result.processed
    attempts=0
    receive(result)
   end
  elseif result and result.id==id then
   timer:cancel()
   receive(result)
   return
  end
  if attempts>=30 then
   timer:cancel()
   receive({})
  end
 end
 local reply=helix.moonraker.call('server.database.post_item',
  {namespace='brasa-ui',key=key..'_request',value=values})
 if not reply then receive({});return end
 timer=helix.timer.every(1000,poll)
 return timer
end

function M.thumbnail(key,filename,receive)
 return M.request(key,{files={filename}},function(result)
  if not result.pending then receive(M.path((result.images or {})[filename],'thumb')) end
 end)
end

return M
