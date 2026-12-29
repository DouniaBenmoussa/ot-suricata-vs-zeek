# ICT Risk Assessment: Detecting Malicious Modbus Commands on an OpenPLC Testbed: Suricata vs Zeek

![Suricata](https://img.shields.io/badge/Suricata-8.0.8-E4002B)
![Zeek](https://img.shields.io/badge/Zeek-9.0.2-4B9CD3)
![OpenPLC](https://img.shields.io/badge/OpenPLC-v3-2E7D32)

Virtual OT testbed built for the **ICT Risk Assessment** course. It compares **Suricata** (signature-based IDS/IPS) and **Zeek** (traffic logs and scripts) at detecting malicious **Modbus/TCP** commands sent to an **OpenPLC** controller that runs a simulated water tank.

The repository contains the lab files, the detection rules, the attack scripts and the results.

## Testbed

Four VirtualBox VMs on two internal networks, one for each IEC 62443 zone, the gateway connects the two zones and runs both tools. Diagram and addresses are in [`lab/network.md`](lab/network.md).

| VM | Role | IP |
|---|---|---|
| ot-gateway | router, Suricata, Zeek | 10.10.10.1, 10.10.10.129 |
| ot-plc | OpenPLC with `tank.st` | 10.10.10.130 |
| ot-hmi | `hmi.py`, legitimate traffic | 10.10.10.10 |
| Kali | attacker | 10.10.10.66 |

Versions: Ubuntu Server 24.04.5 LTS, Suricata 8.0.8, Zeek 9.0.2, OpenPLC v3, pymodbus 3.6.9.

## Detection policy

I wrote one policy and implemented it in both tools, everything that is not allowed is a violation (default deny). The files were frozen before the attacks, and their SHA-256 hashes are in [`results/congelamento.txt`](results/congelamento.txt).

| Rule | What is allowed |
|---|---|
| P1 | only the HMI (10.10.10.10) sends Modbus requests to the PLC |
| P2 | only function codes 1, 3 and 6 |
| P3 | no writes to coils 2 and 3 (maintenance) |
| P4 | no writes to register 0 and coils 0 and 4 (process state) |
| P5 | setpoint (register 1) only from 400 to 700 |
| P6 | reads only inside the Modbus map (coils 0-4, registers 0-1) |
| P7 | no more than one write to the PLC in 10 seconds |

## Results

| | Suricata | Zeek |
|---|---|---|
| Attacks detected | 8/8 | 8/8 |
| False positives in one hour of HMI traffic | 0 | 0 |
| Mean detection time (P1) | 37 ms | 729 ms |
| Can block | yes, in IPS mode | no |

These numbers are for my policy, while the public ruleset for Suricata detected 0/8 attacks and raised 3,572 false positives in the same hour. Full tables are in [`results/results.md`](results/results.md).


## Repository structure

```
lab/         PLC program, HMI script, network layout
detection/   Suricata rules, Zeek scripts, IPS notes
attacks/     attack scripts
results/     file hashes, HMI logs, results
```

## How to reproduce

1. Create the four VMs and the two internal networks ([`lab/network.md`](lab/network.md)).
2. Load `lab/tank.st` in OpenPLC and run `lab/hmi.py` on the HMI.
3. Install Suricata and Zeek on the gateway and copy the files in `detection/`. In `suricata.yaml` set `HOME_NET` to `10.10.10.0/24` and the interface to `enp0s8`, enable the Modbus parser, set the stream reassembly `depth` to 0, and add `ot-policy.rules` to `rule-files`.
4. Start Suricata, then restart `hmi.py`. Suricata ignores connections that were already open when it started.
5. Run the attacks one at a time. A3, V2 and V3 run from the HMI, the others from Kali. A5 is `nmap -p 502 --script modbus-discover 10.10.10.130`.
6. For IPS mode follow [`detection/suricata/suricata-notes.md`](detection/suricata/suricata-notes.md).
