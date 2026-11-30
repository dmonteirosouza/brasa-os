# SPDX-License-Identifier: GPL-3.0-or-later
"""Loopback-only touchscreen RPCs forwarded to Brasa's private Unix socket."""
import asyncio
import json
import logging

SOCKET = '/run/brasa-wifi/control.sock'
SENSITIVE = '"server.brasa_wifi.join"'


class HideCredentials(logging.Filter):
    def filter(self, record):
        message = record.getMessage()
        return not (SENSITIVE in message and 'Received::' in message)


def local_touchscreen(request):
    addr = request.get_ip_address()
    connection = request.get_client_connection()
    web = getattr(connection, 'request', None)
    if not addr or not addr.is_loopback or web is None:
        return False
    # Local browser origins and nginx forwarded WebSockets use other routes.
    return not any(header in web.headers for header in (
        'Origin', 'Sec-Websocket-Origin', 'X-Real-IP', 'X-Forwarded-For', 'Forwarded', 'X-Scheme'))


class BrasaWifi:
    def __init__(self, config):
        self.server = config.get_server()
        # Moonraker's extended mode logs JSON-RPC arguments before dispatch.
        for handler in logging.getLogger().handlers:
            handler.addFilter(HideCredentials())
        self.server.register_endpoint('/server/brasa_wifi/status', ['GET'], self.status, transports=['websocket'])
        self.server.register_endpoint('/server/brasa_wifi/list', ['POST'], self.scan, transports=['websocket'])
        self.server.register_endpoint('/server/brasa_wifi/join', ['POST'], self.join, transports=['websocket'])

    async def forward(self, request, payload):
        if not local_touchscreen(request):
            raise self.server.error('Brasa Wi-Fi is only available on the printer touchscreen', 403)
        async def exchange():
            reader, writer = await asyncio.open_unix_connection(SOCKET)
            try:
                writer.write(json.dumps(payload, ensure_ascii=False).encode() + b'\n')
                await writer.drain()
                return json.loads(await reader.readline())
            finally:
                writer.close()
                await writer.wait_closed()
        try:
            return await asyncio.wait_for(exchange(), 3)
        except (OSError, ValueError, asyncio.TimeoutError):
            return {'result': 'unavailable'}

    async def status(self, request):
        return await self.forward(request, {'action': 'status'})

    async def scan(self, request):
        mode = request.get_args().get('rescan')
        return await self.forward(request, {'action': 'scan' if mode is True else 'cached'})

    async def join(self, request):
        fields = request.get_args()
        ssid, security, password = (fields.get(key) for key in ('ssid', 'security', 'password'))
        if not local_touchscreen(request):
            raise self.server.error('Brasa Wi-Fi is only available on the printer touchscreen', 403)
        if not isinstance(ssid, str) or not isinstance(security, str):
            return {'result': 'invalid'}
        if not 1 <= len(ssid.encode()) <= 32 or len(security) > 12:
            return {'result': 'invalid'}
        if 'password' in fields and (not isinstance(password, str) or len(password.encode()) > 64):
            return {'result': 'invalid'}
        return await self.forward(request, {'action': 'join', 'ssid': ssid, 'security': security, 'password': password})


def load_component(config):
    return BrasaWifi(config)
