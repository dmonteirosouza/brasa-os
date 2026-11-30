#!/usr/bin/env python3
"""Explicit, local Wi-Fi scans and transactional NetworkManager joins."""
import asyncio
from contextlib import asynccontextmanager
import grp
import json
import os
from pathlib import Path
import re
import socketserver
import subprocess
import threading
import urllib.request

SOCKET = Path('/run/brasa-wifi/control.sock')
API = 'http://127.0.0.1:7125'
NM = 'org.freedesktop.NetworkManager'
NM_PATH = '/org/freedesktop/NetworkManager'
IFACE = 'wlan0'
PROPERTIES = 'org.freedesktop.DBus.Properties'
SETTINGS = NM + '.Settings'
PROFILE = SETTINGS + '.Connection'


def idle():
    url = API + '/printer/objects/query?print_stats=state&virtual_sdcard=is_active&ad5x_setup=state'
    with urllib.request.urlopen(url, timeout=3) as response:
        data = json.load(response)['result']['status']
    return (data['print_stats']['state'] in ('standby', 'complete', 'cancelled')
            and not data['virtual_sdcard']['is_active']
            and data['ad5x_setup']['state'] not in ('running', 'waiting_user'))


def wifi_type(security):
    if security in ('', '--') or not security.strip('- '):
        return 'open'
    if '802.1X' in security or 'WEP' in security or 'OWE' in security:
        return 'unsupported'
    if 'WPA3' in security and 'WPA2' not in security and 'WPA1' not in security:
        return 'sae'
    return 'wpa-psk' if 'WPA' in security else 'unsupported'


def parse_networks(output):
    networks = {}
    for line in output.splitlines():
        fields, field, escaped = [], '', False
        for char in line:
            if escaped:
                field += char
                escaped = False
            elif char == '\\':
                escaped = True
            elif char == ':':
                fields.append(field)
                field = ''
            else:
                field += char
        fields.append(field)
        if len(fields) != 4:
            continue
        current, ssid, security, signal = fields
        if not ssid or ssid == '--' or len(ssid.encode()) > 32 or not ssid.isprintable():
            continue
        if not signal.isdecimal() or not 0 <= int(signal) <= 100:
            continue
        entry = {'ssid': ssid, 'security': wifi_type(security),
                 'signal': int(signal), 'active': current == '*'}
        key = (ssid, entry['security'])
        previous = networks.get(key)
        if previous is None or (entry['active'], entry['signal']) > (previous['active'], previous['signal']):
            networks[key] = entry
    return sorted(networks.values(), key=lambda n: (not n['active'], -n['signal'], n['ssid']))[:40]


def scan(rescan):
    output = subprocess.check_output(
        ['nmcli', '-t', '-e', 'yes', '-f', 'IN-USE,SSID,SECURITY,SIGNAL',
         'device', 'wifi', 'list', 'ifname', IFACE, '--rescan', 'yes' if rescan else 'no'],
        text=True, errors='replace', timeout=35 if rescan else 14, stderr=subprocess.DEVNULL)
    return parse_networks(output)


def valid_secret(security, secret):
    if not isinstance(secret, str):
        return False
    length = len(secret.encode())
    if security == 'open':
        return not secret
    if not secret.isprintable():
        return False
    if security == 'sae':
        return 1 <= length <= 63
    return security == 'wpa-psk' and (8 <= length <= 63 or bool(re.fullmatch('[0-9a-fA-F]{64}', secret)))


@asynccontextmanager
async def network_manager():
    from dbus_fast import BusType, Message, MessageType
    from dbus_fast.aio import MessageBus

    bus = await asyncio.wait_for(MessageBus(bus_type=BusType.SYSTEM).connect(), 5)

    async def call(path, interface, member, signature='', body=()):
        reply = await asyncio.wait_for(bus.call(Message(
            destination=NM, path=path, interface=interface, member=member,
            signature=signature, body=list(body))), 12)
        if reply.message_type is MessageType.ERROR:
            raise RuntimeError('NetworkManager rejected the request')
        return reply.body

    try:
        yield call
    finally:
        bus.disconnect()


async def saved_profiles(call):
    [paths] = await call(NM_PATH + '/Settings', SETTINGS, 'ListConnections')
    profiles = {}
    for path in paths:
        try:
            [settings] = await call(path, PROFILE, 'GetSettings')
            config = settings['connection']
            wireless = settings['802-11-wireless']
            interface = config.get('interface-name')
            mode = wireless.get('mode')
            if (interface and interface.value != IFACE) or (mode and mode.value != 'infrastructure'):
                continue
            ssid = bytes(wireless['ssid'].value).decode()
            if not 1 <= len(ssid.encode()) <= 32 or not ssid.isprintable():
                continue
            wireless_security = settings.get('802-11-wireless-security', {})
            method = wireless_security.get('key-mgmt')
            security = method.value if method else 'open'
            if security not in ('open', 'sae', 'wpa-psk'):
                continue
            [unsaved] = await call(path, PROPERTIES, 'Get', 'ss', [PROFILE, 'Unsaved'])
        except (KeyError, UnicodeError, RuntimeError):
            # A profile may have disappeared while the list was being read.
            continue
        if not unsaved.value:
            timestamp = config.get('timestamp')
            rank = timestamp.value if timestamp else 0
            key = (ssid, security)
            if key not in profiles or rank >= profiles[key][0]:
                profiles[key] = (rank, path)
    return {key: value[1] for key, value in profiles.items()}


async def read_saved_profiles():
    async with network_manager() as call:
        return await asyncio.wait_for(saved_profiles(call), 6)


def scan_with_profiles(rescan):
    networks = scan(rescan)
    try:
        saved = asyncio.run(read_saved_profiles())
    except Exception:
        saved = {}
    visible = {(entry['ssid'], entry['security']): entry for entry in networks}
    entries = [dict(entry, saved=key in saved) for key, entry in visible.items()]
    entries.extend(
        {'ssid': ssid, 'security': security, 'signal': 0, 'active': False, 'saved': True, 'seen': False}
        for ssid, security in saved.keys() - visible.keys()
    )
    return sort_networks(entries)


def sort_networks(networks):
    return sorted(networks, key=lambda entry: (
        not entry['active'], not entry.get('saved'), -entry['signal'], entry['ssid']))[:40]


def join_phase(state):
    if state >= 70:
        return 'address'
    if state == 60:
        return 'auth'
    return 'link'


async def join(ssid, security, secret, progress=lambda phase: None):
    # D-Bus keeps passphrases out of process arguments and app logs.
    from dbus_fast import Variant

    async with network_manager() as call:
        await activate(call, Variant, ssid, security, secret, progress)


async def activate(call, Variant, ssid, security, secret, progress):
    checkpoint = None
    committed = False
    fresh = secret is not None
    try:
        [device] = await call(NM_PATH, NM, 'GetDeviceByIpIface', 's', [IFACE])
        if not fresh:
            saved = await asyncio.wait_for(saved_profiles(call), 6)
            profile = saved.get((ssid, security))
            if not profile:
                raise RuntimeError('Saved Wi-Fi profile is unavailable')
        # Roll back this interface and remove the candidate if activation fails.
        [checkpoint] = await call(NM_PATH, NM, 'CheckpointCreate', 'aouu', [[device], 55, 2])
        if fresh:
            settings = {
                'connection': {'id': Variant('s', ssid), 'type': Variant('s', '802-11-wireless'),
                               'interface-name': Variant('s', IFACE)},
                '802-11-wireless': {'ssid': Variant('ay', ssid.encode()), 'mode': Variant('s', 'infrastructure')},
                'ipv4': {'method': Variant('s', 'auto')},
                'ipv6': {'method': Variant('s', 'auto')},
            }
            if security != 'open':
                settings['802-11-wireless-security'] = {'key-mgmt': Variant('s', security),
                                                       'psk': Variant('s', secret)}
            profile, active, _ = await call(NM_PATH, NM, 'AddAndActivateConnection2', 'a{sa{sv}}ooa{sv}',
                                           [settings, device, '/', {'persist': Variant('s', 'memory')}])
        else:
            [active] = await call(NM_PATH, NM, 'ActivateConnection', 'ooo', [profile, device, '/'])
        for _ in range(30):
            [state] = await call(active, PROPERTIES, 'Get', 'ss',
                                 [NM + '.Connection.Active', 'State'])
            if state.value == 2:
                break
            if state.value == 4:
                raise RuntimeError('Activation failed')
            [device_state] = await call(device, PROPERTIES, 'Get', 'ss', [NM + '.Device', 'State'])
            progress(join_phase(device_state.value))
            await asyncio.sleep(1)
        else:
            raise RuntimeError('Activation timed out')
        progress('finishing')
        if fresh:
            await call(profile, PROFILE, 'Save')
        await call(NM_PATH, NM, 'CheckpointDestroy', 'o', [checkpoint])
        committed = True
    finally:
        if checkpoint and not committed:
            await call(NM_PATH, NM, 'CheckpointRollback', 'o', [checkpoint])


class Wifi:
    def __init__(self):
        self.lock = threading.Lock()
        self.networks = []
        self.operation = 'idle'
        self.result = ''
        self.target = None
        self.phase = None

    def status(self):
        with self.lock:
            return {'networks': self.networks, 'operation': self.operation, 'result': self.result,
                    'target': self.target, 'phase': self.phase}

    def dispatch(self, request):
        operation = request.get('action')
        if operation == 'status':
            return self.status()
        with self.lock:
            if self.operation != 'idle':
                return {'result': 'busy'}
            if operation in ('scan', 'cached'):
                args = (operation == 'scan',)
                worker = self._scan
                self.target = None
            elif operation == 'join':
                ssid, security, secret = (request.get(k) for k in ('ssid', 'security', 'password'))
                item = next((n for n in self.networks if (n['ssid'], n['security']) == (ssid, security)), None)
                if not item or not (item.get('saved') if secret is None else valid_secret(security, secret)):
                    return {'result': 'invalid'}
                if item['active']:
                    return {'result': 'connected'}
                args = (ssid, security, secret)
                worker = self._join
                self.target = {'ssid': ssid, 'security': security, 'saved': secret is None}
                self.phase = 'link'
            else:
                return {'result': 'invalid'}
            self.result = ''
            self.operation = operation
            threading.Thread(target=worker, args=args, daemon=True).start()
            return {'result': 'started'}

    def _done(self, result, networks=None):
        with self.lock:
            if networks is not None:
                self.networks = networks
            self.operation = 'idle'
            self.result = result
            self.phase = None

    def _progress(self, phase):
        with self.lock:
            self.phase = phase

    def _scan(self, rescan):
        try:
            if rescan and not idle():
                self._done('busy')
                return
            self._done('scanned', scan_with_profiles(rescan))
        except Exception:
            self._done('scan_failed')

    def _join(self, ssid, security, secret):
        try:
            if not idle():
                self._done('busy')
                return
            asyncio.run(join(ssid, security, secret, self._progress))
        except Exception:
            self._done('join_failed')
            return
        networks = [
            dict(entry, active=True, saved=True) if (entry['ssid'], entry['security']) == (ssid, security)
            else dict(entry, active=False)
            for entry in self.networks
        ]
        self._done('connected', sort_networks(networks))


class Handler(socketserver.StreamRequestHandler):
    def handle(self):
        self.connection.settimeout(2)
        try:
            line = self.rfile.readline(1025)
            if not line.endswith(b'\n') or len(line) > 1024:
                return
            request = json.loads(line)
            result = self.server.wifi.dispatch(request) if isinstance(request, dict) else {'result': 'invalid'}
            self.wfile.write(json.dumps(result).encode() + b'\n')
        except (OSError, ValueError):
            return


def start():
    SOCKET.parent.mkdir(mode=0o750, exist_ok=True)
    group = grp.getgrnam('klipper').gr_gid
    os.chown(SOCKET.parent, 0, group)
    SOCKET.unlink(missing_ok=True)
    server = socketserver.UnixStreamServer(str(SOCKET), Handler)
    server.wifi = Wifi()
    os.chown(SOCKET, 0, group)
    SOCKET.chmod(0o660)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server
