#!/usr/bin/env bash
# Stage 5 of drill 1: users.
# Run as root on HEAD; reach the compute nodes with ssh.
# Spec: docs/10-drill-cluster.md (R6).
#
# Done when: ./verify.sh users  (run as TEST_USER on HEAD)
#
# Level 1, write this first:
#   1. Create TEST_USER with TEST_UID (and a matching group) on every node.
#      The home directory lives on HEAD under the NFS-shared /home.
#   2. Give TEST_USER an SSH key in the shared ~/.ssh, authorised for
#      itself, so the user can ssh between nodes without a password.
#   3. Make node-to-node ssh skip the host key prompt: a system-wide
#      /etc/ssh/ssh_known_hosts with every node's host key, or
#      StrictHostKeyChecking accept-new for the cluster names.
#
# Level 2, stretch: FreeIPA server on HEAD (it needs 4 GB RAM and a
# proper hostname and DNS), clients enrolled on the compute nodes, the
# test user created in IPA. Time it once at home before deciding to use
# it onsite.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
