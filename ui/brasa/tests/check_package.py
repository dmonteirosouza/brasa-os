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
assert 'edit_text' not in lua, 'IFS must not accept free-form input'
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
  assert all(not list(cell.iter('icon')) for cell in cells)
  for cell, subject, heading in zip(cells,subjects,('brasa__t_nozzle','brasa__t_bed','$fan_title')):
   caption, value = cell.findall('lv_label')
   assert (caption.get('bind_text') or caption.get('text'))==heading
   assert value.get('bind_text')==subject and value.get('y')=='18'
   assert all(label.get('align')=='top_mid' and label.get('width')=='content' for label in (caption,value))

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
