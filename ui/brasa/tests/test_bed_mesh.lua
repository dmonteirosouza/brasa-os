-- Read-only Klipper mesh, XY orientation and saved-profile navigation.
local root=os.getenv('BRASA_ROOT') or 'work/kiln-os/ui/brasa/helix-plugin/brasa'
package.path=root..'/?.lua;'..package.path
local handlers={}
local labels,boxes,options_started,queries
local active={
 profile_name='adaptive-test',mesh_min={10,20},mesh_max={50,50},
 probed_matrix={{-.15,-.05,.05},{.30,.20,.10},{.05,0,-.05}},
 profiles={
  wide={points={{0,.1},{.2,.3}},mesh_params={min_x=0,max_x=200,min_y=0,max_y=210}},
  narrow={points={{.01,.01},{.01,.01}},mesh_params={min_x=5,max_x=15,min_y=5,max_y=20}},
 },
}
local mock=active
queries=0
helix={
 ui={on=function(key,handler)handlers[key]=handler end,
     overlay=function(_,attrs)options_started=attrs;return {} end,
     text_width=function(value) return utf8.len(value)*8 end},
 canvas=function()
  return {
   clear=function()labels={};boxes={} end,commit=function()end,
   rect=function(_,x,y,w,h,style) boxes[#boxes+1]={x,y,w,h,style.fill} end,line=function()end,
   text=function(_,x,y,value)labels[#labels+1]=value end,
  }
 end,
 settings={get=function()return 'pt' end},
 moonraker={query=function(fields)
  queries=queries+1
  assert(#fields.bed_mesh==5 and fields.bed_mesh[4]=='probed_matrix')
  return mock and {result={status={bed_mesh=mock}}}
 end},
 gcode=function()error('Mesh viewer must not run any G-code')end,
}
local pt=require('locales.pt')
require('bed_mesh')(function(k,...)return select('#',...)>0 and pt[k]:format(...) or pt[k]end)
local function shows(value)
 for _,label in ipairs(labels) do if label==value then return true end end
 return false
end
handlers.bed_mesh()
assert(options_started.title=='Malha da mesa' and queries==1)
assert(shows('0,450 mm') and shows('40 × 30 mm') and shows('Adaptativa · adaptive-test'))
assert(boxes[6][2]>boxes[12][2],'Y must increase away from the front of the build plate')
handlers.bed_mesh_tab('saved')
assert(shows('narrow  ·  1/2') and shows('0,000 mm'))
handlers.bed_mesh_saved('next')
assert(shows('wide  ·  2/2') and shows('200 × 210 mm') and shows('0,300 mm'))
handlers.bed_mesh_saved('previous')
assert(shows('narrow  ·  1/2') and shows('0,000 mm'))
assert(queries==1,'Switching profiles is a local view change')
mock={profile_name='',probed_matrix={{0},{1,2}},mesh_min={0,0},mesh_max={1,1},profiles={}}
handlers.bed_mesh_refresh()
assert(shows(pt.mesh_no_saved))
handlers.bed_mesh_tab('active')
assert(shows(pt.mesh_no_active))
mock=nil
handlers.bed_mesh_refresh()
assert(shows(pt.mesh_unavailable))
options_started.on_close()
handlers.bed_mesh_refresh()
assert(queries==3,'Closed viewers must not query the printer')
print('PASS: measured mesh range, front/back orientation, read-only profile selection and missing data')
