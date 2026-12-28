# Network and testbed layout

Two VirtualBox **internal networks** act as two **IEC 62443 zones**, joined only by the gateway (the **conduit**). All traffic between the two zones crosses the gateway, so Suricata and Zeek observe every Modbus request.

```
  Zone A — ot-control 10.10.10.0/25        Zone B — ot-plant 10.10.10.128/25
  HMI 10.10.10.10                          PLC 10.10.10.130 (Modbus/TCP 502)
  Kali 10.10.10.66                               |
        \____ enp0s8 ____ [ ot-gateway ] ____ enp0s9 ____/
          10.10.10.1      Suricata + Zeek     10.10.10.129
```

## Virtual machines

| VM | Zone / network | IP |
|---|---|---|
| ot-gateway | both (conduit) | 10.10.10.1 / 10.10.10.129 |
| ot-hmi | ot-control | 10.10.10.10 |
| Kali | ot-control | 10.10.10.66 |
| ot-plc | ot-plant | 10.10.10.130 |

## Zones

- **Zone A - control** (`10.10.10.0/25`, addresses .1-.127): HMI and attacker.
- **Zone B - plant** (`10.10.10.128/25`, addresses .129-.255): the PLC.

The `/25` split puts the two zones in separate subnets; the gateway has one interface in each and routes between them (IP forwarding enabled). Because it is the only path, the natural place to run the IDS/IPS.
