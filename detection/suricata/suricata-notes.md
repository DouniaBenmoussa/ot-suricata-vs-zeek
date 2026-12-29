# Suricata: from IDS to IPS

By default Suricata runs as an **IDS** on the gateway, with the frozen config (`/etc/suricata/suricata.yaml`) and the frozen rules (`ot-policy.rules` + the public ruleset). It only raises alerts and doesn't touch the packets.

To run it as an **IPS** I used a second set of rules, a second config file and two iptables rules.

## 1. Rules in `drop` mode

The frozen `ot-policy.rules` is not modified, a copy changes the action from `alert` to `drop` for every rule except P7 (sid `1000701`):

```bash
cp ot-policy.rules ot-policy-ips.rules
sed -i '/sid:1000701/!s/^alert/drop/' ot-policy-ips.rules    # 27 drop + P7 alert
```

P7 stays in alert because it counts all writes to the PLC in 10 seconds, whoever sends them. If the HMI changes the setpoint right after an attack, P7 fires on that change too, and in drop mode Suricata would block it.

## 2. Config with inline stream

`suricata-ips.yaml` is a copy of the frozen `suricata.yaml` with one line changed:

```yaml
stream:
  inline: yes    # frozen config: auto
```

## 3. Send the traffic to Suricata (NFQUEUE)

Stop the IDS, start Suricata on queue 0, then send the Modbus traffic of the PLC to that queue, in both directions:

```bash
sudo systemctl stop suricata

sudo suricata -c /etc/suricata/suricata-ips.yaml -q 0 \
     -S /etc/suricata/rules/ot-policy-ips.rules -l /var/log/suricata -D

sudo iptables -I FORWARD -p tcp -d 10.10.10.130 --dport 502 -j NFQUEUE --queue-num 0 --queue-bypass
sudo iptables -I FORWARD -p tcp -s 10.10.10.130 --sport 502 -j NFQUEUE --queue-num 0 --queue-bypass
```

`-S` loads only this rule file, so the public ruleset is not active in IPS mode.

## Why the first IPS runs didn't block

The first runs raised alerts but dropped nothing (`action: allowed`, `drop_reason.rules: 0`). Only the requests went through the queue, so Suricata never saw the replies of the PLC. After I added the `--sport 502` rule, the drops started to work.

## Back to IDS

Remove the two iptables rules, stop the IPS process and restart the service:

```bash
sudo iptables -D FORWARD -p tcp -d 10.10.10.130 --dport 502 -j NFQUEUE --queue-num 0 --queue-bypass
sudo iptables -D FORWARD -p tcp -s 10.10.10.130 --sport 502 -j NFQUEUE --queue-num 0 --queue-bypass
sudo pkill -F /var/run/suricata.pid
sudo systemctl start suricata
```
