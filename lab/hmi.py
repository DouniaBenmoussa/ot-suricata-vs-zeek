#!/usr/bin/env python3
"""HMI simulata: legge il serbatoio ogni secondo e cambia il setpoint a intervalli casuali di 45-90 sec."""
import csv, random, time
from datetime import datetime, timezone
from pymodbus.client import ModbusTcpClient

PLC = "10.10.10.130"
PERIODO_LETTURA = 1.0            # secondi tra due letture
INTERVALLO_SCRITTURA = (45, 90)  # secondi tra due cambi di setpoint
SETPOINT_LEGITTIMI = [450, 500, 550, 600]
LOG = "/home/dounia/hmi_log.csv"

def adesso():
    return datetime.now(timezone.utc).isoformat(timespec="microseconds")

def main():
    client = ModbusTcpClient(PLC, port=502, timeout=2)
    prossima = time.monotonic() + random.uniform(*INTERVALLO_SCRITTURA)
    with open(LOG, "a", newline="") as f:
        out = csv.writer(f)
        while True:
            try:
                if not client.connected:
                    client.connect()
                regs = client.read_holding_registers(0, count=2)    # FC3
                coils = client.read_coils(0, count=5)               # FC1
                if regs.isError() or coils.isError():
                    raise IOError("risposta di errore dal PLC")
                level, setpoint = regs.registers
                pump, overflow = coils.bits[0], coils.bits[4]
                azione = ""
                if time.monotonic() >= prossima:
                    nuovo = random.choice([v for v in SETPOINT_LEGITTIMI if v != setpoint])
                    r = client.write_register(1, nuovo)              # FC6
                    azione = f"write_setpoint={nuovo}" + (" ERRORE" if r.isError() else "")
                    prossima = time.monotonic() + random.uniform(*INTERVALLO_SCRITTURA)
                out.writerow([adesso(), level, setpoint, int(pump), int(overflow), azione])
            except Exception as e:
                out.writerow([adesso(), "", "", "", "", f"errore: {e}"])
                client.close()
            f.flush()
            time.sleep(PERIODO_LETTURA)

if __name__ == "__main__":
    main()
