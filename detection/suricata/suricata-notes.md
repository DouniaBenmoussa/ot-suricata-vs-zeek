# Suricata: from IDS to IPS

By default Suricata runs as an **IDS** on the gateway, reading traffic passively with the frozen config (`/etc/suricata/suricata.yaml`) and the frozen rules (`ot-policy.rules` + the public ruleset). It only *alerts*, it doesn't touch the packets.

To make it an **IPS** (actually block the malicious command) three things are needed.

## 1. Rules in `drop` mode

The frozen `ot-policy.rules` is left untouched. A separate copy turn the action from `alert` to `drop`, exept P7 (sid `1000701`), which stays `alert`:

```bash
cp ot-policy.rules ot-policy-ips.rules
sed -i '/sid:1000701/!s/^alert/drop/' ot-policy-ips.rules    # 27 drop + P7 alert
```
P7 stays in alert on purpose: it can fire on a legitimate HMI write when it coincides with an attack, so dropping it would risk blocking a valid setpoint.

## 2. Config with inline stream

The IPS needs the TCP stream engine in inline mode. A dedicated copy of the frozen `suricata-ips.yaml`, differs from `suricata.yaml` in **one line only**:

```yaml
stream:
  inline:yes    # frozen config has: inline: auto
```

## 3. Divert the traffic to Suricata (NFQUEUE)

Suricata is started on queue 0, and `iptables` sends the PLC's Modbus traffic to that queue in the `FORWARD` chain - **both directions** of the flow:

```bash
sudo suricata -c /etc/suricata/suricata-ips.yaml -q 0 \
     -S /etc/suricata/rules/ot-policy-ips.rules -l /var/log/suricata -D

iptables -I FORWARD -p tcp -d 10.10.10.130 --dport 502 -j NFQUEUE --queue-num 0 --queue-bypass
iptables -I FORWARD -p tcp -s 10.10.10.130 --sport 502 -j NFQUEUE --queue-num 0 --queue-bypass
```

## Why the first IPS runs didn't block

The first runs alerted but did not drop (`action: allowed`, `drop_reason.rules:0`). Two fixes were needed:
- **`stream.inline: yes`** - the rules use `flow:established`, so they depend on the TCP stream engine.
- **Queue both directions in iptables** - with only `--dport 502`, Suricata saw client->PLC but not the replies, never built the full TCP state, and couldn't drop (while still detecting). Adding `--sport 502` fixed it. 

An inline IPS must see the **whole bidirectional flow**.

## Back to IDS

Remove the two iptables rules and restart the normal service:

```bash
iptables -D FORWARD -p tcp -d 10.10.10.130 --dport 502 -j NFQUEUE --queue-num 0 --queue-bypass
iptables -D FORWARD -p tcp -s 10.10.10.130 --sport 502 -j NFQUEUE --queue-num 0 --queue-bypass
sudo systemctl start suricata
```
