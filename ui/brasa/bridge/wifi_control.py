#!/usr/bin/env python3
"""Explicit, local Wi-Fi scans and transactional NetworkManager joins."""
import asyncio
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


async def join(ssid, security, secret):
    # D-Bus keeps the passphrase out of process arguments, files and logs.
    from dbus_fast import BusType, Message, MessageType, Variant
    from dbus_fast.aio import MessageBus

    bus = await MessageBus(bus_type=BusType.SYSTEM).connect()

    async def call(path, interface, member, signature='', body=()):
        reply = await asyncio.wait_for(bus.call(Message(
            destination=NM, path=path, interface=interface, member=member,
            signature=signature, body=list(body))), 12)
        if reply.message_type is MessageType.ERROR:
            raise RuntimeError('NetworkManager rejected the request')
        return reply.body

    checkpoint = None
    committed = False
    try:
        [device] = await call(NM_PATH, NM, 'GetDeviceByIpIface', 's', [IFACE])
        # Roll back this interface and remove the candidate if activaton fails.
        [checkpoint] = await call(NM_PATH, NM, 'CheckpointCreate', 'aouu', [[device], 55, 2])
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
        for _ in range(30):
            [state] = await call(active, 'org.freedesktop.DBus.Properties', 'Get', 'ss',
                                 [NM + '.Connection.Active', 'State'])
            if state.value == 2:
                break
            if state.value == 4:
                raise RuntimeError('Activation failed')
            await asyncio.sleep(1)
        else:
            raise RuntimeError('Activation timed out')
        await call(profile, NM + '.Settings.Connection', 'Save')
        await call(NM_PATH, NM, 'CheckpointDestroy', 'o', [checkpoint])
        committed = True
    finally:
        try:
            if checkpoint and not committed:
                await call(NM_PATH, NM, 'CheckpointRollback', 'o', [checkpoint])
        finally:
            bus.disconnect()


class Wifi:
    def __init__(self):
        self.lock = threading.Lock()
        self.networks = []
        self.operation = 'idle'
        self.result = ''

    def status(self):
        with self.lock:
            return {'networks': self.networks, 'operation': self.operation, 'result': self.result}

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
            elif operation == 'join':
                ssid, security, secret = (request.get(k) for k in ('ssid', 'security', 'password'))
                item = next((n for n in self.networks if (n['ssid'], n['security']) == (ssid, security)), None)
                if not item or not valid_secret(security, secret):
                    return {'result': 'invalid'}
                if item['active']:
                    return {'result': 'connected'}
                args = (ssid, security, secret)
                worker = self._join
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

    def _scan(self, rescan):
        try:
            if rescan and not idle():
                self._done('busy')
                return
            self._done('scanned', scan(rescan))
        except Exception:
            self._done('scan_failed')

    def _join(self, ssid, security, secret):
        try:
            if not idle():
                self._done('busy')
                return
            asyncio.run(join(ssid, security, secret))
        except Exception:
            self._done('join_failed')
            return
        try:
            networks = scan(False)
        except (OSError, subprocess.SubprocessError):
            networks = None
        self._done('connected', networks)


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
