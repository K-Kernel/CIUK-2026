# Drill 2: monitoring, logs, alerts, hardening

Copies the shape of the OCF challenge (Fri 4 Dec, 10am to 1pm). Use the drill 1 VMs as the hosts with the stack on head, or any two or three Linux machines.

## Brief

A small cluster needs metrics, central logs, alerts to the team chat, and basic hardening. Everything comes from files in this repo, so a rebuild gives the same result.

## Requirements

| ID | Requirement | verify.sh checks |
|---|---|---|
| M1 | Prometheus scrapes node_exporter on every host, and every target is up. | prometheus, targets, nodes |
| M2 | Loki receives the system journal from every host. SSH logs carry the label `job="sshd"`. | loki, sshlogs |
| M3 | Grafana with Prometheus and Loki data sources, provisioned from files. | grafana, datasources |
| M4 | A dashboard tagged `ciuk` with at least 4 panels: CPU, memory, disk, failed SSH logins. | dashboard |
| M5 | An alert rule with SSH in its title that fires when more than 3 failed SSH logins land within 5 minutes, delivered to a Slack, Discord or webhook contact point. | alert, contact, policy, fire |
| M6 | On every host: SSH keys only, no root login, a fail2ban jail for sshd, a firewall with only the needed ports open. | hardening |

## Stages and target times

The target is every check, plus `./verify.sh fire`, passing by t+1:30.

| Stage | Script or files | Checks passing after it | Target |
|---|---|---|---|
| node_exporter everywhere | 10-node-exporter.sh | none yet (`curl <host>:9100/metrics`) | t+0:15 |
| Stack up | 20-stack.sh, compose.yaml, prometheus/, loki/, grafana/provisioning/datasources/ | prometheus targets nodes loki grafana datasources | t+0:35 |
| Logs | 30-alloy.sh, alloy/config.alloy | sshlogs | t+0:55 |
| Dashboard and alert | grafana/provisioning/dashboards/, grafana/provisioning/alerting/ | dashboard alert contact policy, then fire | t+1:15 |
| Hardening | 40-hardening.sh | hardening | t+1:30 |

## Running the checks

```
cd ciuk26-final/drill2-monitoring
cp monitor.env.example monitor.env   # first time, then edit
./verify.sh                          # 12 checks
sudo ./verify.sh hardening           # needs root
./verify.sh fire                     # 6 failed logins to SSH_TARGET, then times the alert
```

`fire` reports two times: when Loki had the failed logins, and when the rule fired. If Loki has them and the rule never fires, the problem is in the rule. If Loki never gets them, it is the log shipper or its labels. After a PASS, look at the chat channel: the message has to arrive there too.

## Promtail or Alloy

Promtail reached end of life on 2 March 2026, and Grafana now points users to Alloy. This drill uses Alloy. If the onsite brief asks for Promtail by name, ask whether Alloy is acceptable and give the end-of-life date as the reason. Keep a working Promtail config in your notes in case the answer is no.

## Pitfalls that cost time

- Inside a container, `localhost` is the container. Prometheus scrapes hosts by name or IP, and Grafana reaches Loki and Prometheus by their compose service names.
- With password logins off, a failed SSH attempt logs `Invalid user ...` for an unknown user and `Connection closed by authenticating user ...` for a known user without a valid key. Your alert query has to count those lines, and `verify.sh fire` uses unknown users.
- Grafana treats an empty Loki result as No Data. With the default setting, the rule then sends DatasourceNoData messages, so set the rule's no-data state to OK.
- A contact point does nothing until a notification policy routes the alert to it. Set it on the default policy, or on the rule itself.
- Files in `/etc/ssh/sshd_config.d/` are read in name order and the first value wins. Cloud images ship one that turns password login back on. `sshd -T` shows the values in force.
- `KbdInteractiveAuthentication yes` lets PAM ask for a password even with `PasswordAuthentication no`.
- Keep a second root session open while you change sshd and the firewall, and run `sshd -t` before every reload.
- Ports that Docker publishes can skip ufw rules. Bind internal ports to 127.0.0.1 in compose.yaml and test from another machine.
- The Alloy service user needs read access to the journal (the systemd-journal group).
- On EL9, fail2ban reads SSH failures from the journal: `backend = systemd` in the sshd jail.
- Pin the image versions in compose.yaml and write the tested versions in the drill log.

## Stretch goals

1. One alert message per burst of failures, with the host and the source address in the text.
2. A second alert: any node_exporter target down for 2 minutes.
3. Retention set in Loki and Prometheus, with the reasoning for the numbers in the write-up.
4. Grafana behind HTTPS (a reverse proxy with a self-signed certificate) with anonymous access off.

## Reset for a timed run

```
docker compose down -v               # drops the stack and its volumes
```

Then undo the hardening and remove Alloy and node_exporter on every host, or rebuild the drill 1 VMs from scratch.
