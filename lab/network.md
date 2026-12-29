# Network and testbed layout

The testbed uses two VirtualBox internal networks, one for each **IEC 62443 zone**:

- **ot-control** (`10.10.10.0/25`, hosts .1-.126): HMI and attacker
- **ot-plant** (`10.10.10.128/25`, hosts .129-.254): PLC

The gateway is the **conduit**, it has one interface in each zone and routes between them (IP forwarding enabled). All Modbus traffic to the PLC goes through it, so Suricata and Zeek run there, both on `enp0s8`.

```
      ot-control                                              ot-plant
    10.10.10.0/25                                         10.10.10.128/25

 HMI  10.10.10.10 ---+
                     |         +------------------+
                     +- enp0s8 |    ot-gateway    | enp0s9 --- PLC 10.10.10.130
                     |         |  Suricata, Zeek  |            Modbus/TCP 502
 Kali 10.10.10.66 ---+         +------------------+
```

## Virtual machines

| VM | Network | IP |
|---|---|---|
| ot-gateway | both | 10.10.10.1 (`enp0s8`), 10.10.10.129 (`enp0s9`) |
| ot-hmi | ot-control | 10.10.10.10 |
| Kali | ot-control | 10.10.10.66 |
| ot-plc | ot-plant | 10.10.10.130 |

Each VM also has a NAT adapter, used only for SSH and updates. It is not part of the tests.
