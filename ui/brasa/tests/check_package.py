import json,re,xml.etree.ElementTree as E
from pathlib import Path
p=Path(__file__).resolve().parents[1]/'helix-plugin/brasa'
x=json.loads((p/'manifest.json').read_text());assert x['id']=='brasa'
lua=(p/'main.lua').read_text();handlers=set(re.findall(r'helix.ui.on\("([a-z0-9_]+)"',lua))|{'load','eject'}
assert x['settings'][0]['callback']=='brasa__open'
for f in (p/'ui').glob('*.xml'):
 r=E.parse(f).getroot()
 for e in r.iter():
  assert e.tag!='styles', 'Plugin policy disallows styles blocks'
  for k,v in e.attrib.items():
   if k=='name':assert v.startswith('brasa__'),(f,k,v)
   if k=='callback':assert v=='plugin_event'
   if k=='user_data':assert v.split(':')[0].removeprefix('brasa__') in handlers,(f,v)
   if k=='subject' or k.startswith('bind_'):assert v.startswith('brasa__'),(f,k,v)
assert 'SET_FAN_SPEED FAN=fanM106' in lua
assert re.findall(r'command\("(SET_FAN_SPEED[^"]+)',lua)==['SET_FAN_SPEED FAN=fanM106 SPEED=']
assert 'verify_heater' not in lua
print('PASS: native XML, subject ownership, handlers, manifest, protected fan isolation')
