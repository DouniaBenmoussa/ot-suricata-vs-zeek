# Results

I ran all the tests with Suricata 8.0.8 and Zeek 9.0.2, using the rules I froze before the attacks (their hashes are in `congelamento.txt`). Rules P1-P7 are mine and I wrote them for both tools, while the public ruleset is ET Open together with the Modbus event rules included in Suricata.

## False positives

One hour of HMI traffic only, with Kali switched off: 7197 legitimate requests (3572 FC 1, 3572 FC 3, 53 FC 6).

| Rules | Alerts |
|---|---|
| P1-P7 in Suricata | 0 |
| P1-P7 in Zeek | 0 |
| Public ruleset in Suricata | 3572 |

- All 3572 public alerts come from one rule, SID 2250008 (`Modbus Data mismatch`) which fired on every FC 3 response (about 86000 alerts per day). I checked a captured response and the packet is correct, so these are false positives.
- Zero alerts in one hour doesn't mean a false positive rate of zero, because with 0 alerts on 7197 requests the 95% upper bound is about 3/7197 = 4.2 x 10^-4 per request.

## Targeted attacks

| Attack | From | Rules fired |
|---|---|---|
| A1: coils 2 and 3 = 1 (FC 5), overflow | Kali | P1, P2, P3, P7 |
| A2: setpoint 5000 (FC 6) | Kali | P1, P5 |
| A3: setpoint 900 (FC 6) | HMI | P5 |
| A4: read 100 coils and 100 registers | Kali | P1, P6 |
| A5: nmap `modbus-discover` | Kali | P1, P2 |

- Suricata and Zeek gave the same result on all five attacks.
- A3 comes from the HMI address, so P1 doesn't fire and only P5 detects it.
- In A5 the public scan rule (ET 2009286) didn't fire, because it is disabled by default and it needs 100 packets in 10 seconds.

## Variants

| Variant | From | Rules fired |
|---|---|---|
| V1: coil 2 = 1 with FC 15 | Kali | P1, P2, P3 |
| V2: setpoint 700 (highest allowed value) | HMI | none, as expected |
| V3: setpoint 650/700 every 15 sec | HMI | P7 |
| V4: setpoint 900 with FC 16, registers 1 and 2 | Kali | P1, P2, P5, P7 |
| V5: setpoint 900 split into two TCP segments | Kali | P1, P5 |

- Changing the function code (V1, V4) or splitting the request (V5) doesn't avoid P3 and P5.
- In V3 and V4, P7 fired only because a normal HMI write fell in the same 10 seconds, so with different timing it wouldn't fire.
- In V4 no rule covers the write to register 2, which is outside the Modbus map, because P6 checks only reads.
- Both tools fired the same rules, but the number of alerts differs in two cases: P7 in V3 (1 in Suricata, 2 in Zeek) and P1 in V5 (2 in Suricata, 1 in Zeek).

## Recall

I measured the recall on eight attacks: A1-A5, V1, V4 and V5.

| Rules | Detected |
|---|---|
| P1-P7 in Suricata | 8/8 |
| P1-P7 in Zeek | 8/8 |
| Public ruleset in Suricata | 0/8 |

- Without P1 the policy still detects 8/8.
- V2 and V3 aren't counted because their values are legitimate, and P7 detects V3 only by chance.

## Test of rule P4 (A6)

None of the attacks above triggers P4, so I tested it separately with A6: register 0 with FC 6, then coils 0 and 4 with FC 5, from Kali. P4 fired on all three writes in both tools, but I don't count A6 in the recall because I wrote it to trigger P4.

P4 is the only content rule that detects a write to register 0 with FC 6 from the HMI address, but I didn't test this case because A6 comes from Kali, where P1 fires too.

## Precision at a realistic base rate

The base rate is the share of malicious requests in the traffic. I cannot measure it in the lab, so I used three values and applied them to one day of HMI traffic (172728 requests).

| Base rate | Malicious requests per day | P1-P7 | Public ruleset |
|---|---|---|---|
| 1 in 1000 | 172.7 | 71% | 0% |
| 1 in 10000 | 17.3 | 19% | 0% |
| 1 in 100000 | 1.7 | 2% | 0% |

- For P1-P7 I used the upper bound 3/7197 as false positive rate, at most 72 false alerts per day.
- These values assume that every malicious request raises an alert, while my recall is measured on eight attacks and not on single requests.
- The public ruleset detects no attack so its precision is 0 for every base rate.
- P7 can also fire on a normal HMI write close to an attack, but this case isn't in the calculation.

## Detection time

This is the time from the malicious packet to the alert in the log, both on the gateway clock. I measured it over five runs of a write with setpoint 900 from Kali.

| Tool | Rule | Mean | Range |
|---|---|---|---|
| Suricata | P1 | 37 ms | 29-49 ms |
| Suricata | P5 | 58 ms | 32-102 ms |
| Zeek | P1 | 729 ms | 480-967 ms |
| Zeek | P5 | 782 ms | 525-1027 ms |

- Zeek is slower because it writes `notice.log` about once per second, while the packet timestamp is the same in both tools.
- P7 needs a second write before it can fire. In A1 the two writes are 1 second apart, and the alert appears about 1.25 sec after the start of the attack in Suricata and 1.87 sec in Zeek.

 ## Suricata in IPS mode

 In this test P1-P6 are in `drop` and P7 stays in `alert`. I loaded only my policy and not the public ruleset, as explained in [`suricata-notes.md`](../detection/suricata/suricata-notes.md).

 | Attack | Blocked by | Effect on the process |
|---|---|---|
| A1: coils 2 and 3 | P1, P2, P3 | no overflow |
| A2: setpoint 5000 | P1, P5 | setpoint unchanged |
| A3: setpoint 900 from the HMI | P5 | setpoint unchanged |
| A4: read 100 coils and 100 registers | P1, P6 | none (read only) |
| A6: register 0, coils 0 and 4 | P1, P2, P4 | no change |

During the tests the HMI kept reading and writing its normal setpoints. From A2 to A4, Zeek saw a reply to every HMI request except the A3 write, which Suricata blocked (`zeek_hmi_during_ips.csv`), and the HMI log shows no errors during A6 (`hmi_during_ips.csv`). Only three reads got no reply, shortly before the attacks. 

## Risk assessment

The score is probability x impact, both from 1 to 5. The values are my estimates, and section 12 of the report explains the method and the reasons.

"After" means with Suricata in IPS mode and the HMI restart procedure.

| Risk | Before | After |
|---|---|---|
| R1: overflow from the control network | 20 | 10 |
| R2: overflow from a compromised HMI | 15 | 5 |
| R3: access to the OpenPLC web page (TCP 8080) | 15 | 15 |
| R4: reconnaissance | 8 | 4 |
| R5: setpoint changes inside the allowed range | 6 | 6 |
| R6: connection not seen after an IDS restart | 8 | 8 |

The highest risk left is R3, because my policy covers only Modbus (TCP 502). The solution is a gateway rule that allows only TCP 502 from the HMI to the PLC, but I didn't implement it.
