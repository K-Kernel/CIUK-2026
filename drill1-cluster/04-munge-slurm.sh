#!/usr/bin/env bash
# Stage 4 of drill 1: munge and Slurm.
# Run as root on HEAD; reach the compute nodes with ssh.
# Spec: docs/10-drill-cluster.md (R4, R5).
#
# Done when: ./verify.sh munge slurm nodes srun
#
# Steps to write. Keep every step safe to run twice.
#   1. Create the munge and slurm users and groups with the same fixed
#      UID/GID on every node, before installing the packages.
#   2. Install munge everywhere. Make the key once on HEAD, copy it to the
#      compute nodes (owner munge:munge, mode 0400), start munge everywhere.
#   3. Install Slurm from EPEL or OpenHPC: slurmctld on HEAD, slurmd on the
#      compute nodes. Use the same Slurm version on every node.
#   4. Write slurm.conf once from templates/slurm.conf.tmpl: SlurmctldHost
#      is HEAD; node lines come from `slurmd -C` on a compute node; one
#      partition named PARTITION with Default=YES. Install the same file
#      (and cgroup.conf) on every node.
#   5. Create StateSaveLocation and SlurmdSpoolDir owned by the right users.
#   6. Firewall: slurmctld (6817) on HEAD, slurmd (6818) on compute nodes,
#      and the port range srun listens on (set SrunPortRange to pin it).
#   7. Start slurmctld and slurmd; resume nodes that come up down.
#   Stretch: slurmdbd with MariaDB on HEAD so sacct works.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
