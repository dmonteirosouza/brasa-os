import json,re,xml.etree.ElementTree as E
from pathlib import Path
p=Path(__file__).resolve().parents[1]/'helix-plugin/brasa'
x=json.loads((p/'manifest.json').read_text());assert x['id']=='brasa'
lua=(p/'main.lua').read_text()
controller_sources=' '.join(path.read_text() for path in sorted(p.glob('*.lua')))
handlers=set(re.findall(r'''helix.ui.on\(['"]([a-z0-9_]+)['"]''',controller_sources))|{'load','eject'}
modal_names={'modal_header':('icon','title','close'),
             'modal_button_row':('primary','secondary','tertiary','quaternary','tertiary_divider','quaternary_divider')}
assert any(s.get('callback')=='brasa__open' for s in x['settings'])

def luminance(color):
 channels=[value / 255 for value in bytes.fromhex(color.removeprefix('#'))]
 linear=[value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4
         for value in channels]
 return sum(value * weight for value,weight in zip(linear,(0.2126,0.7152,0.0722)))

def contrast(first, second):
 low,high=sorted((luminance(first),luminance(second)))
 return (high+0.05)/(low+0.05)

theme=json.loads((p.parents[1]/'brasa.json').read_text())
for mode in ('light','dark'):
 colors=theme[mode]
 surfaces=('screen_bg','card_bg','overlay_bg','elevated_bg')
 for tone in ('text','text_muted','text_subtle','secondary','success','warning','danger'):
  for surface in surfaces:
   assert contrast(colors[tone],colors[surface])>=4.5,(mode,tone,surface)
 for surface in surfaces:
  assert contrast(colors['focus'],colors[surface])>=3,(mode,surface)
 assert contrast('#ffffff',colors['primary'])>=4.5,mode

for f in (p/'ui').glob('*.xml'):
 for e in E.parse(f).iter():
  assert e.tag!='styles','Plugin policy disallows styles blocks'
  if e.tag in modal_names:
   assert all(e.get(part+'_name','').startswith('brasa__') for part in modal_names[e.tag]),(f,e.tag)
  if e.find('event_cb') is not None or e.tag in ('lv_switch','lv_slider','lv_dropdown'):
   height=e.get('height','')
   if height.isdecimal():
    assert int(height)+2*int(e.get('ext_click_area','0'))>=44,(f,e.attrib)
  for k,v in e.attrib.items():
   if k=='name' and e.tag!='prop':assert v.startswith('brasa__'),(f,k,v)
   if k=='callback' or k.endswith('_callback'):assert v=='plugin_event'
   if k=='user_data' or k.endswith('_user_data'):assert v.split(':')[0].removeprefix('brasa__') in handlers,(f,v)
   if k=='subject' or k.endswith('_subject') or k.startswith('bind_'):assert v.startswith('brasa__'),(f,k,v)
assert re.findall(r'''command\(['"](SET_FAN_SPEED[^'"]+)''',lua)==['SET_FAN_SPEED FAN=fanM106 SPEED=']
ifs_editor=lua.split("helix.ui.on('edit',",1)[1].split("helix.ui.on('palette',",1)[0]
assert 'edit_text' not in ifs_editor, 'IFS must not accept free-form input'
assert 'verify_heater' not in lua
# Structural centering is independent from the icon font's baseline.
r=E.parse(p/'ui/brasa__screen.xml')
frame=E.parse(p/'ui/brasa__frame.xml').find('view')
sidebar=E.parse(p/'ui/brasa__sidebar.xml').find('view')
logo=next(e for e in sidebar.iter('lv_image') if e.get('bind_src')=='brasa__logo')
assert logo.get('align')=='center' and not logo.get('x') and not logo.get('y')
assert r.find('view').get('extends')=='brasa__frame'
assert frame.get('width')==frame.get('style_min_width')==frame.get('style_max_width')=='800'
assert frame.find('brasa__sidebar') is not None and sidebar.get('width')=='72'
assert {e.get('user_data') for e in sidebar.iter('event_cb')}=={
 'brasa__about','brasa__sidebar:home','brasa__sidebar:ifs','brasa__sidebar:fans',
 'brasa__sidebar:files','brasa__sidebar:more'}
assert frame.find('brasa__sidebar').get('selection_top')=='$sidebar_selection_top'
assert E.parse(p/'ui/brasa__frame.xml').find("./api/prop[@name='sidebar_selection_top']").get('default')=='352'
assert r.find('view').get('hide_page_selection')=='false'
assert r.find('view').get('hide_fixed_selection')=='true'
for selection, overlays in (
 ('72', ('progress','print_report','tuning','current_layer','heat_and_light')),
 ('142', ('edit','palette','refill')),
 ('282', ('files','file_detail','file_mapping','file_start','history','history_detail')),
):
 for overlay in overlays:
  view=E.parse(p/f'ui/brasa__{overlay}.xml').find('view')
  assert view.get('sidebar_selection_top')==selection,overlay
for overlay in ('alerts','alert_detail','diagnostics'):
 view=E.parse(p/f'ui/brasa__{overlay}.xml').find('view')
 assert view.get('hide_fixed_selection')=='true',overlay
def control_box(screen, event):
 return next(e for e in screen.iter() if e.find(f"event_cb[@user_data='brasa__{event}']") is not None)
def bottom(box):
 return int(box.get('y','0'))+int(box.get('height'))

fan_set=control_box(r,'fan_set')
fan_slider=control_box(r,'fan_press')
assert fan_set.tag=='lv_obj' and fan_set.find(".//icon[@src='pencil']") is not None
assert fan_set.find("bind_state_if_eq[@subject='brasa__fan_locked']") is not None
assert int(fan_slider.get('x'))+int(fan_slider.get('width'))+int(fan_slider.get('ext_click_area'))<int(fan_set.get('x'))

gallery=E.parse(p/'ui/brasa__files.xml')
up=control_box(gallery,'file_parent')
toolbar=next(e for e in gallery.iter('lv_obj') if up in list(e))
tiles=[control_box(gallery,f'file_choose:{i}') for i in range(1,9)]
cards=[e for e in gallery.iter('lv_obj') if e.find('brasa__state_card') is not None]
assert len(cards)==3
assert all(int(box.get('y'))-bottom(toolbar)==12 for box in [*tiles[:4],*cards])
assert all(int(second.get('y'))-bottom(first)==12 for first,second in zip(tiles[:4],tiles[4:]))
assert int(control_box(gallery,'file_page:1').get('y'))-bottom(tiles[-1])==12
for row in (tiles[:4],tiles[4:]):
 for left,right in zip(row,row[1:]):
  assert int(right.get('x'))-int(left.get('x'))-int(left.get('width'))==12

mapping=E.parse(p/'ui/brasa__file_mapping.xml')
step=next(e for e in mapping.iter('lv_obj') if e.find("lv_label[@bind_text='brasa__job_step']") is not None)
tool=control_box(mapping,'file_tool:1')
slot=control_box(mapping,'file_slot:1')
assert int(step.get('y'))-bottom(tool)==12
assert int(slot.get('y'))-bottom(step)==12
assert int(control_box(mapping,'file_start').get('y'))-bottom(slot)==12

wifi=E.parse(p/'ui/brasa__wifi.xml')
assert int(control_box(wifi,'wifi_select:1').get('y'))-bottom(control_box(wifi,'wifi_scan'))==12

for name,row_action,pages,footer in (
 ('wifi','wifi_select',5,'wifi_page:next'),
 ('history','history_job',4,'history_page:next'),
 ('alerts','alerts_item',4,'alerts_page:next'),
):
 screen=E.parse(p/f'ui/brasa__{name}.xml')
 rows=[control_box(screen,f'{row_action}:{i}') for i in range(1,pages+1)]
 assert all(int(lower.get('y'))-bottom(upper)==12 for upper,lower in zip(rows,rows[1:]))
 assert int(control_box(screen,footer).get('y'))-bottom(rows[-1])==12

system_actions={e.get('user_data') for e in E.parse(p/'ui/brasa__system.xml').iter('event_cb')}
assert 'brasa__service_tools' in system_actions and 'brasa__close' not in system_actions
service_routes={e.get('user_data') for e in E.parse(p/'ui/brasa__service_tools.xml').iter('event_cb')}
assert service_routes=={f'brasa__service_route:{name}' for name in
                        ('display','nozzle','cold_pull','macros','console','power')}
for file in (p/'ui').glob('*.xml'):
 view=E.parse(file).find('view')
 assert view.get('extends')!='overlay_panel',file
 panel=view.find('overlay_panel')
 if panel is not None:
  assert view.get('extends')=='brasa__frame',file
  assert int(sidebar.get('width'))+int(panel.get('width'))==int(frame.get('width')),file
  assert panel.get('height')==frame.get('height'),file
labels={e.get('bind_text'): e for e in r.iter('lv_label') if int(e.get('y','0'))>=120}
for slot in range(1, 5):
 material=labels[f'brasa__material{slot}']
 state=labels[f'brasa__slot_state{slot}']
 assert int(material.get('y'))+int(material.get('height'))<int(state.get('y'))
for view in ('screen','progress'):
 root=E.parse(p/f'ui/brasa__{view}.xml')
 time=next(e for e in root.iter('lv_label') if e.get('bind_text')=='brasa__job_time')
 remaining=next(e for e in root.iter('lv_label') if e.get('bind_text')=='brasa__job_remaining')
 assert bottom(remaining)<=int(time.get('y'))
 if view=='progress':
  subjects=('brasa__nozzle','brasa__bed','brasa__fan_applied')
  cells=[e for e in root.iter('lv_obj') if any(label.get('bind_text') in subjects for label in e.findall('lv_label'))]
  assert len(cells)==3 and all(e.get('height')=='42' for e in cells)
  for cell, subject in zip(cells,subjects):
   value=next(e for e in cell.findall('lv_label') if e.get('bind_text')==subject)
   assert value.get('y')=='18' and value.get('align')=='top_mid' and value.get('width')=='content'
  assert [(e.get('x'),e.get('width')) for e in cells[:2]]==[('0','112'),('113','112')]
  headings=(('nozzle_outline','bind_text','brasa__t_nozzle'),
            ('radiator','bind_text','brasa__t_bed'),('fan','text','$fan_title'))
  for cell, (icon, attr, caption) in zip(cells,headings):
   group=cell.find('lv_obj')
   assert group.get('align')=='top_mid' and group.get('style_pad_gap')=='5'
   assert group.find('icon').get('src')==icon
   assert group.find('lv_label').get(attr)==caption
  buttons=[]
  for action, title in (('job:progress',None),('skip_piece','$skip_piece'),('tune','$tune'),
                        ('print_light','$light'),('cancel','$cancel')):
   button=next(e for e in root.iter('lv_obj') if e.find(f"event_cb[@user_data='brasa__{action}']") is not None)
   buttons.append(button)
   if title:
    content=button.find('brasa__action_content')
    assert content.get('glyph') and content.get('label')==title
  actions=next(e for e in root.iter('lv_obj') if buttons[0] in list(e))
  assert actions.get('y')=='319' and actions.get('flex_flow')=='row' and actions.get('style_pad_gap')=='9'
  assert all(e in list(actions) and e.get('height')=='50' and e.get('flex_grow')=='1' for e in buttons)
  assert buttons[1].find('bind_flag_if_eq').get('subject')=='brasa__can_skip'
  metrics=next(e for e in root.iter('plugin_canvas') if e.get('name')=='brasa__print_metrics')
  slots_card=next(e for e in root.iter('lv_obj') if metrics in list(e))
  slots=[e for e in slots_card.findall('lv_obj') if e.find('.//bind_flag_if_not_eq[@subject="brasa__loaded_slot"]') is not None]
  assert len(slots)==4 and all(int(slots_card.get('height'))-bottom(slot)==12 for slot in slots)
  timeline=next(e for e in root.iter('plugin_canvas') if e.get('name')=='brasa__print_timeline')
  steps_card=next(e for e in root.iter('lv_obj') if timeline in list(e))
  layer_button=next(e for e in steps_card.findall('lv_obj') if e.find('event_cb') is not None)
  assert int(steps_card.get('height'))-bottom(layer_button)>=6 and int(layer_button.get('height'))>=44
  assert timeline.get('x')==layer_button.get('x') and timeline.get('width')==layer_button.get('width')
  assert bottom(timeline)<int(layer_button.get('y'))

action=E.parse(p/'ui/brasa__action_content.xml').find('view')
assert all(action.get(f'style_flex_{axis}_place')=='center' for axis in ('main','cross','track'))
assert int(action.get('style_pad_ver','0'))>=4 and action.get('height')=='100%'
menu=E.parse(p/'ui/brasa__menu_content.xml').find('view')
assert all(child.get('align') in ('left_mid','right_mid') and child.get('y') is None for child in menu)
assert menu.findall('lv_obj')[1].get('height')=='content'
badge=E.parse(p/'ui/brasa__badge_icon.xml').find('./view/icon')
assert badge.get('align')=='center'
motion=E.parse(p/'ui/brasa__motion.xml')
steps=[e for e in motion.iter('lv_obj') if any(cb.get('user_data','').startswith('brasa__motion_step:')
                                            for cb in e.findall('event_cb'))]
assert len(steps)==3 and {int(e.get('y')) for e in steps}=={239}
assert all(int(b.get('x'))-int(a.get('x'))-int(a.get('width'))==14 for a,b in zip(steps,steps[1:]))
sounds=E.parse(p/'ui/brasa__sounds.xml')
sound_switch_row=next(e for e in sounds.iter('ui_card') if e.find('lv_switch') is not None)
assert sound_switch_row.get('style_flex_track_place')=='center'
progress=E.parse(p/'ui/brasa__progress.xml')
primary=next(e for e in progress.iter('lv_label') if e.get('bind_text')=='brasa__job_action')
assert primary.get('long_mode')=='dots' and primary.get('style_text_align')=='center'
assert 0<int(primary.get('style_max_width','0'))<=120
assert next(sounds.iter('lv_switch')).find('event_cb').get('trigger')=='value_changed'
volume=next(sounds.iter('lv_slider'))
assert volume.get('bind_value')=='brasa__preference_choice'
assert sorted(cb.get('trigger') for cb in volume.findall('event_cb'))==['press_lost','pressed','released']
for view, count in (('heat_and_light',1),('bed_soak_target',1),('edit',2)):
 dropdowns=list(E.parse(p/f'ui/brasa__{view}.xml').iter('lv_dropdown'))
 assert len(dropdowns)==count
 for dropdown in dropdowns:
  menu=dropdown.find('lv_dropdown-list')
  assert dropdown.get('scrollbar_mode')=='off' and menu is not None
  assert 0<int(menu.get('style_max_height','0'))<=248
  assert menu.get('scrollbar_mode')=='auto' and menu.get('scroll_dir')=='ver'
print('PASS: native XML, owned bindings, handlers, centered icons, jog spacing, protected fans and bounded dropdowns')
