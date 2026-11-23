#!/usr/bin/env bash
# Stage 6 of drill 1: software stack.
# Run as root on HEAD; reach the compute nodes with ssh.
# Spec: docs/10-drill-cluster.md (R7, R8, R9).
#
# Done when: ./verify.sh apptainer mpi modules  (run as TEST_USER)
#
# Steps to write. Keep every step safe to run twice.
#   1. Enable EPEL (and CRB) on every node.
#   2. Apptainer on every node.
#   3. A C compiler and Open MPI on every node; mpicc works after
#      `module load $MPI_MODULE`.
#   4. One module system on every node (Lmod or environment-modules, not
#      both), with SITE_MODULEPATH (on the shared /opt/apps) in MODULEPATH.
#   5. At least one site modulefile under SITE_MODULEPATH, for the MD code
#      the md workload uses.
#   Stretch: Spack under /opt/apps/spack generating modules into
#   SITE_MODULEPATH. Time one build at home first: GROMACS plus its
#   dependencies on a 2-vCPU VM can take well over an hour.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
