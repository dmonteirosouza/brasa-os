import importlib.util
from concurrent.futures import Future
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import Mock, patch

path=Path(__file__).resolve().parents[1]/'bridge/network_status.py'
sys.path.insert(0,str(path.parent))
spec=importlib.util.spec_from_file_location('bridge',path)
bridge=importlib.util.module_from_spec(spec);spec.loader.exec_module(bridge)

class BridgeTests(unittest.TestCase):
 def test_actual_ssid_not_profile_name_and_no_scan(self):
  with patch.object(bridge.subprocess,'check_output',side_effect=['100 (connected)','uuid-test','Actual SSID']) as command:
   state=bridge.read_network()
   self.assertEqual(state['ssid'],'Actual SSID');self.assertTrue(state['connected'])
   args=[call.args[0] for call in command.call_args_list]
   self.assertEqual(args[-1],['nmcli','--terse','--escape','no','-g','802-11-wireless.ssid','connection','show','uuid','uuid-test'])
   self.assertTrue(all(not {'wifi','rescan','password','--show-secrets'}.intersection(a) for a in args))
 def test_disconnected_never_publishes_saved_profile(self):
  with patch.object(bridge.subprocess,'check_output',return_value='30 (disconnected)') as command:
   state=bridge.read_network();self.assertEqual(state['ssid'],'');self.assertFalse(state['connected']);self.assertEqual(command.call_count,1)
 def test_timeout_is_unavailable(self):
  with patch.object(bridge.subprocess,'check_output',side_effect=subprocess.TimeoutExpired('nmcli',4)):
   state=bridge.read_network();self.assertTrue(state['unavailable']);self.assertFalse(state['connected'])

 def test_file_request_publishes_the_matching_plan_once(self):
  pool = Mock()
  pool.submit.return_value = future = Future()
  request = {'nonce': 8, 'filename': 'plate.gcode'}
  plan = {'tools': [{'tool': 2, 'material': 'PLA', 'color': '#0000FF'}]}
  with patch.object(bridge, 'request_value', return_value=request), \
       patch.object(bridge, 'publish') as publish:
   requests = bridge.file_requests(pool)
   next(requests)
   next(requests)
   publish.assert_not_called()
   future.set_result(plan)
   next(requests)
   next(requests)
   pool.submit.assert_called_once_with(bridge.scan, 'plate.gcode')
   publish.assert_called_once_with({**request, **plan}, key='file_plan')

 def test_gallery_publishes_all_eight_tiles_progressively(self):
  class ImmediatePool:
   def submit(self, fn, name):
    done=Future()
    done.set_result(fn(name))
    return done

  files=[f'{index}.gcode' for index in range(8)]
  updates=[]
  with patch.object(bridge,'request_value',return_value={'id':'page', 'files':files}), \
       patch.object(bridge,'file_thumbnail',side_effect=lambda name, cache_only=False: name+'.png' if not cache_only else None), \
       patch.object(bridge,'publish',side_effect=lambda value, key: updates.append(
         (key,value['processed'],value['pending'],set(value['images'])))):
   job=bridge.gallery_requests(ImmediatePool())
   for _ in range(9): next(job)
  self.assertEqual(updates[0],('thumbnails',0,True,set()))
  self.assertEqual(updates[1],('thumbnails',1,True,{files[0]}))
  self.assertEqual(updates[-1],('thumbnails',8,False,set(files)))

 def test_gallery_publishes_cached_tiles_without_queueing_renders(self):
  files=['a.gcode','b.gcode']
  pool=Mock()
  with patch.object(bridge,'request_value',return_value={'id':'cached', 'files':files}), \
       patch.object(bridge,'file_thumbnail',side_effect=lambda name, cache_only: name+'.png'), \
       patch.object(bridge,'publish') as publish:
   next(bridge.gallery_requests(pool))
  pool.submit.assert_not_called()
  publish.assert_called_once_with(
   {'id':'cached','images':{name:name+'.png' for name in files},'processed':2,'pending':False},
   key='thumbnails')

 def test_gallery_keeps_pending_tile_alive_and_prefetches_after_it_when_idle(self):
  foreground, background = Mock(), Mock()
  foreground.submit.return_value = visible = Future()
  warm = Mock()
  warm.done.return_value = False
  background.submit.return_value = warm
  request = {'id':'page','files':['visible.gcode'],
             'prefetch':['visible.gcode','cached.gcode','old.gcode']}
  with patch.object(bridge,'request_value',return_value=request), \
       patch.object(bridge,'file_thumbnail',side_effect=lambda name, cache_only: 'cached.png' if name=='cached.gcode' else None) as render, \
       patch.object(bridge,'preview_prefetch_idle',side_effect=[False,True]) as idle, \
       patch.object(bridge.time,'monotonic',side_effect=[0,5,6,10]), \
       patch.object(bridge,'publish') as publish:
   job = bridge.gallery_requests(foreground,background)
   next(job)
   next(job)
   self.assertTrue(publish.call_args.args[0]['pending'])
   self.assertEqual(publish.call_args.args[0]['heartbeat'],5)
   idle.assert_not_called()
   visible.set_result('visible.png')
   next(job)
   self.assertFalse(publish.call_args.args[0]['pending'])
   background.submit.assert_not_called()
   next(job)
   background.submit.assert_called_once_with(render,'old.gcode')
   self.assertEqual(publish.call_count,3)

 def test_long_job_thumbnail_keeps_polling_and_discards_an_outdated_job(self):
  lost, current = Future(), Future()
  lost.set_running_or_notify_cancel()
  pool = Mock()
  pool.submit.side_effect = [lost,current]
  first = {'id':'first','files':['old.gcode']}
  second = {'id':'second','files':['active.gcode']}
  with patch.object(bridge,'request_value',side_effect=[first,first,second,second]), \
       patch.object(bridge.time,'monotonic',side_effect=[1,40,41]), \
       patch.object(bridge,'publish') as publish:
   job = bridge.preview_requests(pool,'job_thumbnail',bridge.file_thumbnails,keep_alive=True)
   next(job)
   next(job)
   self.assertEqual(publish.call_args.args[0],{'id':'first','pending':True,'heartbeat':40})
   next(job)
   self.assertEqual(publish.call_args.args[0],{'id':'second','pending':True,'heartbeat':41})
   lost.set_result({'images':{'old.gcode':'old.png'}})
   current.set_result({'images':{'active.gcode':'active.png'}})
   next(job)
   publish.assert_called_with({'id':'second','images':{'active.gcode':'active.png'}},key='job_thumbnail')
   self.assertEqual(publish.call_count,4)
if __name__=='__main__':unittest.main()
