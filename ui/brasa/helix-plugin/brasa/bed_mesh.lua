-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
-- Read the measured matrix without loading a profile or running a calibration.
local model=require('model')

local colors={'info','primary','success','warning','danger'}

local function finite(value)
 return type(value)=='number' and math.abs(value)<math.huge
end

local function measured_mesh(matrix,x_min,x_max,y_min,y_max)
 if type(matrix)~='table' or #matrix<2 or type(matrix[1])~='table' or #matrix[1]<2 then return end
 if not finite(x_min) or not finite(x_max) or not finite(y_min) or not finite(y_max)
    or x_min>=x_max or y_min>=y_max then return end
 local low,high=math.huge,-math.huge
 local columns=#matrix[1]
 for _,row in ipairs(matrix) do
  if type(row)~='table' or #row~=columns then return end
  for _,value in ipairs(row) do
   if not finite(value) then return end
   low=math.min(low,value)
   high=math.max(high,value)
  end
 end
 return {matrix=matrix,columns=columns,rows=#matrix,low=low,span=high-low,
         x_min=x_min,x_max=x_max,y_min=y_min,y_max=y_max}
end

local function read_mesh(status)
 local min,max=status.mesh_min or {},status.mesh_max or {}
 local active=measured_mesh(status.probed_matrix,min[1],max[1],min[2],max[2])
 local profiles={}
 for name,profile in pairs(type(status.profiles)=='table' and status.profiles or {}) do
  if type(name)=='string' and type(profile)=='table' and type(profile.mesh_params)=='table' then
   local p=profile.mesh_params
   local mesh=measured_mesh(profile.points,p.min_x,p.max_x,p.min_y,p.max_y)
   if mesh then
    mesh.name=name
    profiles[#profiles+1]=mesh
   end
  end
 end
 table.sort(profiles,function(a,b) return a.name<b.name end)
 if active then active.name=type(status.profile_name)=='string' and status.profile_name or '' end
 return active,profiles
end

return function(T)
 local view
 local canvas=helix.canvas('bed_mesh_map')
 local active,profiles=nil,{}
 local tab,saved='active',1
 local loading,failure=false,false

 local function text(x,y,value,font,color)
  canvas:text(x,y,value,{font=font or 'small',color=color or 'text'})
 end

 local function centered(x,y,value,font,color)
  text(x-helix.ui.text_width(value,font)/2,y,value,font,color)
 end

 local function panel(x,y,width,height,fill)
  canvas:rect(x,y,width,height,{fill=fill or 'card_bg',border='border',border_width=1,radius=12})
 end

 local function lighter_button(x,width,label,selected)
  panel(x,0,width,43,selected and 'elevated_bg' or 'card_bg')
  model.button_caption(canvas,x,0,width,43,label,selected and 'secondary' or 'text',20)
 end

 local function decimal(value,digits)
  local s=string.format('%.'..digits..'f',value)
  return (helix.settings.get('language') or 'pt')=='pt' and (s:gsub('%.',',')) or s
 end

 local function coordinate(value)
  local s=decimal(value,1)
  return (s:gsub('[,.]0$',''))
 end

 local function map_points(mesh)
  local columns,rows=math.min(12,mesh.columns),math.min(9,mesh.rows)
  local width,height=350/columns,170/rows
  for row=1,rows do
   local probe_row=1+math.floor((row-1)*(mesh.rows-1)/(rows-1)+.5)
   local y=105+(rows-row)*height
   for col=1,columns do
    local probe_col=1+math.floor((col-1)*(mesh.columns-1)/(columns-1)+.5)
    local rise=mesh.matrix[probe_row][probe_col]-mesh.low
    local color=mesh.span>0 and colors[math.floor(rise/mesh.span*(#colors-1)+.5)+1] or colors[3]
    local x=60+(col-1)*width
    canvas:rect(x,y,width-3,height-3,{fill=color,opa=42,radius=4})
    if width>=60 and height>=30 then centered(x+width/2,y+height/2-10,decimal(rise,3),'small') end
   end
  end
  text(13,91,'Y (mm)','xs','text_muted')
  text(13,105+height/2-8,coordinate(mesh.y_max),'xs','text_muted')
  text(13,275-height/2-8,coordinate(mesh.y_min),'xs','text_muted')
  centered(60+width/2,281,coordinate(mesh.x_min),'xs','text_muted')
  centered(410-width/2,281,coordinate(mesh.x_max),'xs','text_muted')
  centered(235,281,'X (mm)','xs','text_muted')
  centered(235,304,T('mesh_front'),'xs','text_muted')
 end

 local function show_mesh(mesh)
  panel(0,56,424,271)
  panel(436,56,240,271)
  text(14,67,T('mesh_map_title'),'body')
  map_points(mesh)
  text(452,71,T('mesh_variation'),'small','text_muted')
  text(452,94,decimal(mesh.span,3)..' mm','heading')
  text(452,141,T('mesh_points'),'small','text_muted')
  text(452,165,('%d × %d'):format(mesh.columns,mesh.rows),'body')
  text(452,201,T('mesh_coverage'),'small','text_muted')
  text(452,224,coordinate(mesh.x_max-mesh.x_min)..' × '..coordinate(mesh.y_max-mesh.y_min)..' mm','body')
  for n,color in ipairs(colors) do
   canvas:rect(452+(n-1)*42,271,38,12,{fill=color,opa=64,radius=3})
  end
  text(452,290,'0','xs','text_muted')
  local maximum=decimal(mesh.span,3)..' mm'
  text(658-helix.ui.text_width(maximum,'xs'),290,maximum,'xs','text_muted')
 end

 local function draw()
  canvas:clear()
  lighter_button(0,171,T('mesh_active'),tab=='active')
  lighter_button(182,180,T('mesh_saved'),tab=='saved')
  lighter_button(526,150,T(loading and 'mesh_loading' or 'mesh_refresh'),false)
  local mesh=tab=='active' and active or tab=='saved' and profiles[saved]
  if mesh and not failure then
   show_mesh(mesh)
   local tag=mesh.name~='' and mesh.name or T('mesh_active')
   if tab=='active' and tag:match('^adaptive%-') then tag=T('mesh_adaptive',tag) end
   if tab=='saved' then
    tag=('%s  ·  %d/%d'):format(tag,saved,#profiles)
    canvas:line(26,349,20,355,{color=saved>1 and 'secondary' or 'text_muted',width=2})
    canvas:line(20,355,26,361,{color=saved>1 and 'secondary' or 'text_muted',width=2})
    canvas:line(650,349,656,355,{color=saved<#profiles and 'secondary' or 'text_muted',width=2})
    canvas:line(656,355,650,361,{color=saved<#profiles and 'secondary' or 'text_muted',width=2})
   end
   centered(338,342,model.title_lines(tag,535,1,'small'),'small','text_muted')
  else
   panel(0,56,676,271)
   local key=loading and 'mesh_reading' or failure and 'mesh_unavailable'
       or tab=='active' and 'mesh_no_active' or 'mesh_no_saved'
   centered(338,171,T(key),'body','text_muted')
  end
  canvas:commit()
 end

 local function refresh()
  if loading or not view then return end
  local current_view=view
  loading=true
  draw()
  local reply=helix.moonraker.query({bed_mesh={'profile_name','mesh_min','mesh_max','probed_matrix','profiles'}})
  loading=false
  if view~=current_view then return end
  local result=reply and (reply.result or reply)
  local status=result and result.status and result.status.bed_mesh
  failure=type(status)~='table'
  if not failure then
   local old_name=profiles[saved] and profiles[saved].name
   active,profiles=read_mesh(status)
   saved=1
   for i,profile in ipairs(profiles) do
    if profile.name==old_name then saved=i;break end
   end
  end
  draw()
 end

 helix.ui.on('bed_mesh',function()
  if view or loading then return end
  active,profiles=nil,{}
  tab,saved,failure='active',1,false
  view=submenus.show('brasa__bed_mesh',{title=T('mesh_title'),on_close=function()view=nil end})
  refresh()
 end)

 helix.ui.on('bed_mesh_refresh',refresh)
 helix.ui.on('bed_mesh_tab',function(mode)
  if not view or (mode~='active' and mode~='saved') then return end
  tab=mode
  draw()
 end)
 helix.ui.on('bed_mesh_saved',function(direction)
  if not view or tab~='saved' or loading or failure then return end
  if direction~='next' and direction~='previous' then return end
  local candidate=saved+(direction=='next' and 1 or -1)
  if candidate>=1 and candidate<=#profiles then
   saved=candidate
   draw()
  end
 end)
end
