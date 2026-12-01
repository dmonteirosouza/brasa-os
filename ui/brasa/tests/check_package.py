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
for f in (p/'ui').glob('*.xml'):
 for e in E.parse(f).iter():
  assert e.tag!='styles','Plugin policy disallows styles blocks'
  if e.tag in modal_names:
   assert all(e.get(part+'_name','').startswith('brasa__') for part in modal_names[e.tag]),(f,e.tag)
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
logo=next(e for e in r.iter('lv_image') if e.get('bind_src')=='brasa__logo')
assert logo.get('align')=='center' and not logo.get('x') and not logo.get('y')
labels={e.get('bind_text'): e for e in r.iter('lv_label') if int(e.get('y','0'))>=120}
for slot in range(1, 5):
 material=labels[f'brasa__material{slot}']
 state=labels[f'brasa__slot_state{slot}']
 assert int(material.get('y'))+int(material.get('height'))<int(state.get('y'))
badges=[element for element in r.iter('lv_obj')
        if element.find("./lv_label[@bind_text='brasa__ifs_state']") is not None]
assert len(badges)==2
idle,busy=badges
flag="[@subject='brasa__ifs_locked'][@flag='hidden'][@ref_value='1']"
assert idle.find('./bind_flag_if_eq'+flag) is not None
assert busy.find('./bind_flag_if_not_eq'+flag) is not None
footer=next(element for element in r.iter('lv_obj') if busy in element)
assert int(footer.get('y'))>=260 and footer.find("./lv_label[@bind_text='brasa__selection']") is not None
for view in ('screen','progress'):
 root=E.parse(p/f'ui/brasa__{view}.xml')
 time=next(e for e in root.iter('lv_label') if e.get('bind_text')=='brasa__job_time')
 layers=next(e for e in root.iter('lv_label') if e.get('bind_text')=='brasa__job_layers')
 assert time.get('long_mode')=='dots' and layers.get('long_mode')=='dots'
 if view=='screen':
  assert int(time.get('y'))+int(time.get('height'))<=int(layers.get('y'))
 else:
  assert time.get('y')==layers.get('y') and int(time.get('x'))+int(time.get('width'))<int(layers.get('x'))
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
  for action, title in (('tune','$tune'),('print_light','$light'),('cancel','$cancel')):
   button=next(e for e in root.iter('lv_obj') if e.find(f"event_cb[@user_data='brasa__{action}']") is not None)
   group=button.find('lv_obj')
   assert group.get('align')=='center' and group.get('style_flex_cross_place')=='center'
   assert group.find('icon') is not None and group.find('lv_label').get('text')==title

badge=E.parse(p/'ui/brasa__badge_icon.xml').find('./view/icon')
assert badge.get('align')=='center'
motion=E.parse(p/'ui/brasa__motion.xml')
steps=[e for e in motion.iter('lv_obj') if any(cb.get('user_data','').startswith('brasa__motion_step:')
                                            for cb in e.findall('event_cb'))]
assert len(steps)==3 and {int(e.get('y')) for e in steps}=={239}
assert all(int(b.get('x'))-int(a.get('x'))-int(a.get('width'))==14 for a,b in zip(steps,steps[1:]))
sounds=E.parse(p/'ui/brasa__sounds.xml')
assert next(sounds.iter('lv_switch')).find('event_cb').get('trigger')=='value_changed'
volume=next(sounds.iter('lv_slider'))
assert volume.get('bind_value')=='brasa__preference_choice'
assert sorted(cb.get('trigger') for cb in volume.findall('event_cb'))==['press_lost','pressed','released']
print('PASS: native XML, owned bindings, handlers, centered icons, jog spacing and protected fans')
