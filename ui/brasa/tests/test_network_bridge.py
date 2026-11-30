import importlib.util
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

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
if __name__=='__main__':unittest.main()
