#!/usr/bin/env python3
"""Enable Brasa UI on this AD5X only. Run after stopping HelixScreen."""
import json, os, shutil
from pathlib import Path
root=Path('/data/ad5x'); settings=root/'helixscreen/config/settings.json'
backup=root/'backups/brasa-before-20261129'
backup.mkdir(parents=True,exist_ok=True)
saved=backup/'settings-before-brasa.json'
if not saved.exists():
 shutil.copy2(settings,saved);saved.chmod(0o600)
x=json.loads(settings.read_text())
x.setdefault('display',{})['theme']='brasa'
if x.get('plugins',{}).get('enabled',{}).get('brasa',{}).get('version') != '0.3.0':
 x['dark_mode']=False
x.setdefault('plugins',{}).setdefault('enabled',{})['brasa']={'version':'0.3.0','permissions':['gcode','moonraker_write']}
p=x['printers']['default'];p['printer_name']='AD5X 2'
# Keep every other native control, and expose a Brasa launcher in the former
# unload tile. Unload remains in the native Filament screen and Brasa IFS.
for layout in p.get('panel_widgets',{}).values():
 if not isinstance(layout,dict): continue
 for page in layout.get('pages',[]):
  ws=page.get('widgets',[])
  if not any(w.get('id')=='brasa__tile' for w in ws):
   for w in ws:
    if w.get('id')=='favorite_macro' and w.get('enabled'):
     w['id']='brasa__tile';w.pop('config',None);break
new=settings.with_suffix('.brasa.tmp');new.write_text(json.dumps(x,indent=2,ensure_ascii=False)+'\n');new.chmod(0o600);os.replace(new,settings)
print('Settings updated; original at',saved)
