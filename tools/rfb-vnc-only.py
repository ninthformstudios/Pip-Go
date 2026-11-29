#!/usr/bin/env python3
"""RFB relay that offers only VNC-password sign-in (security type 2).

macOS Screen Sharing lists Apple's username sign-ins first (types 30, 33, 35, 36, then 2). Viewers such as noVNC take
the first type they support, so they ask for a macOS account name and password the runner does not have. This relay
sits between the viewer and Screen Sharing, rewrites only the server's list of security types to [2] when 2 is
offered, and then copies bytes both ways unchanged. Usage: rfb-vnc-only.py LISTEN_PORT TARGET_PORT
"""
import asyncio
import sys

LISTEN, TARGET = int(sys.argv[1]), int(sys.argv[2])


async def pipe(reader, writer):
    try:
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
    except (ConnectionError, asyncio.IncompleteReadError):
        pass
    finally:
        writer.close()


async def handle(client_r, client_w):
    try:
        server_r, server_w = await asyncio.open_connection("127.0.0.1", TARGET)
    except OSError:
        client_w.close()
        return
    try:
        client_w.write(await server_r.readexactly(12))          # server protocol version
        await client_w.drain()
        version = await client_r.readexactly(12)                  # client protocol version
        server_w.write(version)
        await server_w.drain()
        if version.startswith(b"RFB 003.00") and version[10:11] in (b"7", b"8"):
            count = (await server_r.readexactly(1))[0]
            types = await server_r.readexactly(count) if count else b""
            if count and 2 in types:
                client_w.write(b"\x01\x02")                       # offer VNC password only
            else:
                client_w.write(bytes([count]) + types)
            await client_w.drain()
    except (asyncio.IncompleteReadError, ConnectionError):
        client_w.close()
        server_w.close()
        return
    await asyncio.gather(pipe(client_r, server_w), pipe(server_r, client_w))


async def main():
    server = await asyncio.start_server(handle, "127.0.0.1", LISTEN)
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    asyncio.run(main())
