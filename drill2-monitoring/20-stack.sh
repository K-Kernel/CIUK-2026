#!/usr/bin/env bash
# Stage 2 of drill 2: Prometheus, Loki and Grafana on the monitoring host.
# Run as root on the monitoring host. Spec: docs/20-drill-monitoring.md (M1 to M5).
#
# Done when: ./verify.sh prometheus targets nodes loki grafana datasources
#
# Steps to write. Keep every step safe to run twice.
#   1. Install Docker with the compose plugin, or Podman with podman-compose.
#   2. Fill in compose.yaml, prometheus/prometheus.yml, loki/loki.yaml and
#      the files under grafana/provisioning/.
#   3. Pass WEBHOOK_URL from monitor.env into the Grafana container
#      (docker compose --env-file monitor.env, and ${WEBHOOK_URL} under the
#      grafana service's environment).
#   4. docker compose up -d, then wait until /-/ready (Prometheus), /ready
#      (Loki) and /api/health (Grafana) answer; give up after 2 minutes
#      with the logs of whichever is not up.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/monitor.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
