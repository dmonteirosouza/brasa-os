"""Advertise this AD5X on the local network for the Universal Orca plugin."""

import ipaddress
import json
import logging
from pathlib import Path
import subprocess
import uuid

try:
    from zeroconf import IPVersion, ServiceInfo, Zeroconf
except ImportError:
    Zeroconf = None

SERVICE = '_brasa-ad5x._tcp.local.'
SETTINGS = Path('/data/ad5x/helixscreen/config/settings.json')
IDENTITY = Path('/data/ad5x/printer_data/.moonraker.uuid')
LOG = logging.getLogger(__name__)


class Discovery:
    def __init__(self):
        self.zeroconf = None
        self.service = None
        self.key = None

    def close(self):
        if self.zeroconf is not None:
            self.zeroconf.close()
        self.zeroconf = self.service = self.key = None

    def update(self):
        if Zeroconf is None:
            return
        try:
            addresses = self.addresses()
            if not addresses:
                self.close()
                return
            ident = uuid.UUID(IDENTITY.read_text().strip())
            settings = json.loads(SETTINGS.read_text())
            brasa = settings.get('plugins', {}).get('settings', {}).get('brasa', {})
            name = brasa.get('printer_display_name')
            if not name:
                name = settings.get('printers', {}).get('default', {}).get('printer_name')
            if not isinstance(name, str) or name.strip().casefold() in ('', 'ad5x', 'flashforge ad5x'):
                name = 'AD5X ' + ident.hex[:6].upper()
            if (addresses, name, ident) == self.key:
                return
            self.close()
            alias = 'AD5X-' + ident.hex[:12]
            client = Zeroconf(interfaces=addresses, ip_version=IPVersion.V4Only)
            self.zeroconf = client
            self.service = ServiceInfo(
                SERVICE, alias + '.' + SERVICE, port=80,
                addresses=[ipaddress.IPv4Address(value).packed for value in addresses],
                properties={'uuid': str(ident), 'name': name[:60], 'model': 'AD5X'},
                server=alias.lower() + '.local.',
                host_ttl=30, other_ttl=45,
            )
            client.register_service(self.service, allow_name_change=True)
            self.key = (addresses, name, ident)
        except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
            self.close()
            LOG.warning('Brasa discovery is temporarily unavailable: %s', error)

    @staticmethod
    def addresses():
        output = subprocess.check_output(
            ['ip', '-o', '-4', 'addr', 'show', 'scope', 'global'],
            text=True, timeout=2, stderr=subprocess.DEVNULL,
        )
        found = []
        for line in output.splitlines():
            fields = line.split()
            if len(fields) > 3 and fields[1] in ('wlan0', 'eth0') and fields[2] == 'inet':
                found.append(str(ipaddress.IPv4Interface(fields[3]).ip))
        return sorted(set(found))
