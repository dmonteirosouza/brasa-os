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

    def test_saved_networks_remain_selectable_with_an_empty_scan_cache(self):
        with mock.patch.object(wifi_control, 'scan', return_value=[]), \
             mock.patch.object(wifi_control, 'read_saved_profiles', new=mock.AsyncMock(
                 return_value={('Saved', 'wpa-psk'): '/profile'})):
            entries = wifi_control.scan_with_profiles(False)
        self.assertEqual(entries, [{'ssid': 'Saved', 'security': 'wpa-psk', 'signal': 0,
                                    'active': False, 'saved': True, 'seen': False}])

    def test_no_join_during_print(self):
        manager = wifi_control.Wifi()
        with mock.patch.object(wifi_control, 'idle', return_value=False):
            manager._join('example', 'wpa-psk', 'test-only')
        self.assertEqual(manager.status()['result'], 'busy')

    def test_reconnect_uses_only_a_persisted_matching_profile(self):
        calls = []
        phases = []
        v = lambda value: types.SimpleNamespace(value=value)
        states = iter([1, 1, 2])
        device_states = iter([60, 70])

        async def call(path, interface, method, _signature='', body=()):
            calls.append((method, path, body))
            if method == 'ListConnections':
                return [['/old', '/saved', '/hotspot', '/unsaved']]
            if method == 'GetSettings':
                return [{
                    'connection': {'timestamp': v({'/old': 1, '/saved': 3, '/unsaved': 5}.get(path, 4))},
                    '802-11-wireless': {'ssid': v(b'Saved'),
                                        'mode': v('ap' if path == '/hotspot' else 'infrastructure')},
                    '802-11-wireless-security': {'key-mgmt': v('wpa-psk')},
                }]
            if method == 'Get' and body[-1] == 'Unsaved':
                return [v(path == '/unsaved')]
            if method == 'Get' and path == '/device':
                return [v(next(device_states))]
            if method == 'Get' and path == '/active':
                return [v(next(states))]
            return {'GetDeviceByIpIface': ['/device'], 'CheckpointCreate': ['/checkpoint'],
                    'ActivateConnection': ['/active'], 'CheckpointDestroy': []}[method]

        with mock.patch.object(wifi_control.asyncio, 'sleep', new=mock.AsyncMock()):
            asyncio.run(wifi_control.activate(call, None, 'Saved', 'wpa-psk', None, phases.append))
        self.assertIn(('ActivateConnection', wifi_control.NM_PATH, ['/saved', '/device', '/']), calls)
        self.assertNotIn('GetSecrets', [method for method, *_ in calls])
        self.assertNotIn('Save', [method for method, *_ in calls])
        self.assertEqual(phases, ['auth', 'address', 'finishing'])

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
