#!/usr/bin/env bash
# Stage 4 of drill 2: hardening on every host.
# Run as root on the monitoring host; reach the other HOSTS with ssh.
# Spec: docs/20-drill-monitoring.md (M6).
#
# Done when: sudo ./verify.sh hardening  (with HARDEN_HOSTS covering every host)
#
# Before you start: keep a second root session open on each host and test
# the sshd config with `sshd -t` before every reload. Locking yourself out
# onsite costs the whole slot.
#
# Steps to write. Keep every step safe to run twice.
#   1. sshd drop-in with PasswordAuthentication no,
#      KbdInteractiveAuthentication no and PermitRootLogin no. Files in
#      /etc/ssh/sshd_config.d/ are read in name order and the first value
#      wins, so name yours to sort before the cloud image's file.
#   2. fail2ban with an sshd jail (on EL9 the journal is the log source:
#      backend = systemd). Put your own addresses in ignoreip.
#   3. Firewall, default deny inbound: 22 open, 9100 from the monitoring
#      host only, 3000 for Grafana users, 9090 and 3100 internal.
#      Ports Docker publishes can skip host firewall rules (ufw in
#      particular): bind internal ports to 127.0.0.1 in compose.yaml and
#      test from another machine with curl.
#   4. Print sshd -T values, fail2ban-client status sshd and the firewall
#      rules for each host.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/monitor.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
