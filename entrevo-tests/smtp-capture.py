#!/usr/bin/env python3
"""Mini serveur SMTP de test : enregistre chaque e-mail reçu dans un dossier (un fichier .eml par message).
Usage : python3 smtp-capture.py <port> <dossier>   (Entrevo : régler smtp_host=127.0.0.1, smtp_port=<port>, smtp_secure vide)"""
import asyncio, os, sys, time

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 2525
OUT = sys.argv[2] if len(sys.argv) > 2 else '/tmp/smtp-capture'
os.makedirs(OUT, exist_ok=True)
n = 0

async def handle(reader, writer):
    global n
    send = lambda s: writer.write((s + '\r\n').encode())
    send('220 capture ESMTP'); rcpt = []
    while True:
        line = await reader.readline()
        if not line: break
        cmd = line.decode(errors='replace').strip(); up = cmd.upper()
        if up.startswith('EHLO'): writer.write(b'250-capture\r\n250 8BITMIME\r\n')
        elif up.startswith('HELO'): send('250 capture')
        elif up.startswith('MAIL'): rcpt = []; send('250 OK')
        elif up.startswith('RCPT'): rcpt.append(cmd[8:].strip(' <>')); send('250 OK')
        elif up == 'DATA':
            send('354 go'); await writer.drain(); data = []
            while True:
                l = await reader.readline()
                if l in (b'.\r\n', b'.\n', b''): break
                data.append(l[1:] if l.startswith(b'..') else l)
            n += 1
            with open(os.path.join(OUT, '%d-%03d.eml' % (int(time.time()), n)), 'wb') as f: f.write(('X-To: ' + ','.join(rcpt) + '\r\n').encode() + b''.join(data))
            send('250 OK queued')
        elif up in ('RSET', 'NOOP'): send('250 OK')
        elif up == 'QUIT': send('221 bye'); await writer.drain(); break
        else: send('250 OK')
        await writer.drain()
    writer.close()

async def main():
    srv = await asyncio.start_server(handle, '127.0.0.1', PORT)
    async with srv: await srv.serve_forever()

asyncio.run(main())
