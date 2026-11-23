#!/usr/bin/env bash
# Stage 3 of drill 2: ship logs to Loki with Grafana Alloy on every host.
# Run as root on the monitoring host; reach the other HOSTS with ssh.
# Spec: docs/20-drill-monitoring.md (M2).
#
# Done when: ./verify.sh sshlogs  (after at least one ssh login somewhere)
#
# Steps to write. Keep every step safe to run twice.
#   1. Add Grafana's package repository and install alloy on every host.
#   2. Fill alloy/config.alloy with MON_HOST as the Loki address and copy
#      it to /etc/alloy/config.alloy on every host.
#   3. Let the alloy user read the journal (systemd-journal group).
#   4. Enable and restart alloy; print `systemctl is-active alloy` per host.
#
# If the brief names Promtail: it reached end of life on 2 March 2026 and
# Alloy replaces it. Say so in the write-up, and keep a Promtail config in
# your notes in case they insist.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/monitor.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
