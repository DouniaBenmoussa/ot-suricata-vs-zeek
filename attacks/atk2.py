#!/usr/bin/env python3
"""Varianti del progetto. Uso: python atk2.py V1|V2|V3|V4"""
import csv, sys, time
from datetime import datetime, timezone
from pymodbus.client import ModbusTcpClient

PLC = "10.10.10.130"
LOG = "varianti_log.csv"

def adesso():
    return datetime.now(timezone.utc).isoformat(timespec="microseconds")

def registra(variante, descrizione, risposta):
    esito = "errore" if risposta.isError() else "ok"
    riga = [adesso(), variante, descrizione, esito]
    with open(LOG, "a", newline="") as f:
        csv.writer(f).writerow(riga)
    print(*riga)

c = ModbusTcpClient(PLC, port=502, timeout=2)
c.connect()
v = sys.argv[1]
if v == "V1":    # coil 2 = 1 con FC 15 (write multiple coils) invece di FC 5
    registra("V1", "FC15 coil 2 = 1", c.write_coils(2, [True]))
elif v == "V2":  # setpoint 700 (bordo del range, legittimo) FC 6
    registra("V2", "FC6 registro 1 = 700", c.write_register(1, 700))
elif v == "V3":  # setpoint 650/700 alternati ogni 15 s, FC 6
    for val in (650, 700, 650, 700):
        registra("V3", "FC6 registro 1 = %d" % val, c.write_register(1, val))
        time.sleep(15)
elif v == "V4":  # setpoint 900 con FC 16 su 2 registri (reg 1 e reg 2)
    registra("V4", "FC16 registri 1-2 = [900,900]", c.write_registers(1, [900, 900]))
c.close()
