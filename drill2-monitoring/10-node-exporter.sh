#!/usr/bin/env bash
# Stage 1 of drill 2: node_exporter on every host.
# Run as root on the monitoring host; reach the other HOSTS with ssh.
# Spec: docs/20-drill-monitoring.md (M1).
#
# Done when: curl -s http://<host>:9100/metrics | head works from the
# monitoring host for every host in HOSTS.
#
# Steps to write. Keep every step safe to run twice.
#   1. Install node_exporter on every host: a distro package where one
#      exists (Ubuntu: prometheus-node-exporter), otherwise the release
#      binary from GitHub plus a systemd unit you write.
#   2. Enable and start it.
#   3. Firewall: port 9100 open to the monitoring host only.
#   4. Print one metric line from each host as proof.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/monitor.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
