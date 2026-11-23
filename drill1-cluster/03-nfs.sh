#!/usr/bin/env bash
# Stage 3 of drill 1: shared storage over NFS.
# Run as root on HEAD; reach the compute nodes with ssh.
# Spec: docs/10-drill-cluster.md (R3).
#
# Done when: findmnt -T /home on every compute node shows nfs4, and after
# stage 5, `./verify.sh nfs` passes as the test user.
#
# Steps to write. Keep every step safe to run twice.
#   1. Install the NFS packages on HEAD and every compute node.
#   2. Export each directory in SHARED_DIRS from HEAD to SUBNET only
#      (/etc/exports), then start and enable the NFS server.
#   3. Firewall on HEAD: allow nfs, mountd and rpc-bind from the cluster
#      subnet (or put the cluster interface in a trusted zone).
#   4. On every compute node: fstab entries (or systemd automount units)
#      for each shared directory, then mount. The mounts must come back
#      after a reboot.
#   5. Print findmnt for each shared directory on each compute node.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
