import asyncio
import importlib.util
import ipaddress
import logging
from pathlib import Path
import sys
import types
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'bridge'))
import wifi_control

spec = importlib.util.spec_from_file_location('wifi_component', ROOT / 'brasa-wifi/moonraker/components/brasa_wifi.py')
component = importlib.util.module_from_spec(spec)
spec.loader.exec_module(component)


class WifiTests(unittest.TestCase):
    def test_scan_escape_and_sort(self):
        data = '*:House\\: Access:WPA2:66\n:House\\: Access:WPA2:84\n:Demo:--:60\n:Office:WPA2 802.1X:30'
        entries = wifi_control.parse_networks(data)
        self.assertEqual([n['ssid'] for n in entries], ['House: Access', 'Demo', 'Office'])
        self.assertTrue(entries[0]['active'])
        self.assertEqual(entries[2]['security'], 'unsupported')

    def test_only_direct_loopback(self):
        for addr,headers,allowed in [
            ('127.0.0.1', {}, True), ('192.0.2.22', {}, False),
            ('127.0.0.1', {'X-Forwarded-For':'192.0.2.22'}, False),
            ('127.0.0.1', {'Origin':'http://another-machine'}, False),
        ]:
            req = mock.Mock()
            req.get_ip_address.return_value = ipaddress.ip_address(addr)
            req.get_client_connection.return_value = types.SimpleNamespace(request=types.SimpleNamespace(headers=headers))
            self.assertEqual(component.local_touchscreen(req), allowed)
        log = logging.LogRecord('test', logging.DEBUG, '', 0,
            'WEBSOCKET Received::{"method":"server.brasa_wifi.join","params":{"password":"test-only"}}', (), None)
        self.assertFalse(component.HideCredentials().filter(log))

    def test_fresh_scan_allows_longer_than_cached_lookup(self):
        with mock.patch.object(wifi_control.subprocess, 'check_output', return_value='') as nmcli:
            wifi_control.scan(False)
            self.assertEqual(nmcli.call_args.args[0][-2:], ['--rescan', 'no'])
            self.assertEqual(nmcli.call_args.kwargs['timeout'], 14)
            wifi_control.scan(True)
            self.assertEqual(nmcli.call_args.args[0][-2:], ['--rescan', 'yes'])
            self.assertEqual(nmcli.call_args.kwargs['timeout'], 35)

    def test_no_join_during_print(self):
        manager = wifi_control.Wifi()
        with mock.patch.object(wifi_control, 'idle', return_value=False):
            manager._join('example', 'wpa-psk', 'test-only')
        self.assertEqual(manager.status()['result'], 'busy')

    def test_checkpoint_rolls_back_candidate_and_commits_success(self):
        for passes in (False, True):
            calls = []
            ok, error = object(), object()
            class FakeBus:
                def __init__(self, **_kwargs):
                    pass
                async def connect(self):
                    return self
                async def call(self, message):
                    calls.append(message.member)
                    values = {
                        'GetDeviceByIpIface':['/device'], 'CheckpointCreate':['/checkpoint'],
                        'AddAndActivateConnection2':['/profile','/active',{}],
                        'Get':[types.SimpleNamespace(value=2)],
                    }
                    kind = error if message.member == 'AddAndActivateConnection2' and not passes else ok
                    return types.SimpleNamespace(message_type=kind, body=values.get(message.member, []))
                def disconnect(self):
                    calls.append('disconnect')
            dbus = types.SimpleNamespace(
                BusType=types.SimpleNamespace(SYSTEM=0), Message=types.SimpleNamespace,
                MessageType=types.SimpleNamespace(ERROR=error), Variant=lambda _signature,value:value)
            with mock.patch.dict(sys.modules, {'dbus_fast':dbus, 'dbus_fast.aio':types.SimpleNamespace(MessageBus=FakeBus)}):
                if passes:
                    asyncio.run(wifi_control.join('example','wpa-psk','test-only'))
                    self.assertEqual(calls[-3:],['Save','CheckpointDestroy','disconnect'])
                else:
                    with self.assertRaises(RuntimeError):
                        asyncio.run(wifi_control.join('example','wpa-psk','test-only'))
                    self.assertEqual(calls[-2:],['CheckpointRollback','disconnect'])
                    self.assertNotIn('Save',calls)


if __name__ == '__main__':
    unittest.main()
