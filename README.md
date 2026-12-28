# ICT Risk Assessment: Detecting Malicious Modbus Commands on an OpenPLC Testbed — Suricata vs Zeek

**Comparative Hands-On Evaluation: Suricata vs Zeek on Modbus/TCP**

![Suricata](https://img.shields.io/badge/Suricata-8.0.8-E4002B)
![Zeek](https://img.shields.io/badge/Zeek-9.0.2-4B9CD3)
![OpenPLC](https://img.shields.io/badge/OpenPLC-v3-2E7D32)

This repository contains the virtual OT testbed built for the **ICT Risk Assessment** course. It compares **Suricata** (signature IDS/IPS, can block) and **Zeek** (logging + scripts) at detecting malicious **Modbus/TCP** commands sent to an **OpenPLC** that controls a water tank.

Methodology, measures and risk analysis are documented in the report (`Report_OT_Suricata_vs_Zeek.pdf`) and the slides (`Presentation_OT_Suricata_vs_Zeek.pdf`); this repository holds the lab, the frozen detection policy, the attack scripts and the results, so the experiment can be reproduced.

## Testbed

Everything runs in VirtualBox. Two internal networks = two IEC 62443 zones; the only path between them is the gateway (the conduit), where Suricata and Zeek observe the traffic.

```
  ot-control 10.10.10.0/25            ot-plant 10.10.10.128/25
  HMI 10.10.10.10                     PLC 10.10.10.130 (Modbus/TCP 502)
  Kali 10.10.10.66                          |
        \______ enp0s8 __ [ ot-gateway ] __ enp0s9 ______/
                          Suricata + Zeek
```

| VM | Role | IP (lab) |
|---|---|---|
| ot-gateway | router + conduit, Suricata + Zeek | 10.10.10.1 / 10.10.10.129 |
| ot-plc | OpenPLC v3 (`tank.st`) | 10.10.10.130 |
| ot-hmi | `hmi.py` (legitimate traffic) | 10.10.10.10 |
| Kali | attacker | 10.10.10.66 |

Versions: Ubuntu Server 24.04.5 LTS · Suricata 8.0.8 (OISF PPA) · Zeek 9.0.2 (`zeek-lts`) ·
OpenPLC v3 · pymodbus 3.6.9.

## Detection policy (P1-P7)

A single policy, **default deny**, implemented identically in Suricata and Zeek and **frozen** (SHA-256) before the attacks, so recall is measured honestly.

| Rule | Meaning |
|---|---|
| P1 | only the HMI (10.10.10.10) may send Modbus requests to the PLC |
| P2 | allowed function codes: only 1, 3, 6 |
| P3 | maintenance coils (2, 3) never written |
| P4 | register 0 and coils 0, 4 never written |
| P5 | setpoint (register 1) only in 400–700 |
| P6 | reads outside the declared map |
| P7 | ≥ 2 write requests to the PLC within 10 s |

## What is measured

- **Recall** against targeted attacks (A1-A5) and evasive variants (V1-V5).
- **False positives / precision** on a full day of legitimate HMI traffic.
- **Detection time**: end-to-end latency between packet and alert, for both tools.
- **Suricata in IPS mode**: detection vs actual blocking of the malicious command.

## Repository structure

```
lab/        PLC program (tank.st), HMI script (hmi.py), network config
detection/  Suricata rules + Zeek scripts (the frozen policy) and IPS notes
attacks/    attacker scripts: targeted attacks and evasive variants
results/    frozen hashes, HMI logs (ground truth), results summary
```

## How to reproduce 
1. Build the four VMs and the two internal networks (see `lab/network.md`).
2. Load `tank.st` in OpenPLC; run `hmi.py` as a service on the HMI.
3. On the gateway, install Suricata and Zeek and deploy the rules in `detection/`.
4. Freeze the rules (hashes in `results/`), then run the attacks in `attacks/` on at a time.
5. For IPS mode, follow `detection/suricata/suricata-notes.md`.

Numbers and tables are in `results/results.md`.
