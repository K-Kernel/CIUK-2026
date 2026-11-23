#!/usr/bin/env bash
# Stage 2 of drill 1: create the head and compute VMs with their base config.
# Run as root on the bare server. Spec: docs/10-drill-cluster.md (R1, R2).
#
# Done when (on HEAD, as root, with this repo copied there):
#   ./verify.sh ssh names time
#
# Steps to write. Skip VMs that already exist so the script can run twice.
#   1. For HEAD and each COMPUTE node: a qcow2 overlay disk of DISK_GB
#      backed by the base image (qemu-img create -f qcow2 -F qcow2 -b ...).
#   2. cloud-init user-data from templates/user-data.tmpl: hostname, root's
#      public key from the server, timezone, chrony. Fill the template per
#      node (envsubst or sed) instead of pasting YAML into this script.
#   3. virt-install --import with the overlay disk and cloud-init; vCPUs and
#      RAM from inventory.env; no graphics, serial console only.
#   4. Fixed IPs from inventory.env: a DHCP host entry per VM on the libvirt
#      network (virsh net-update) or static network config in cloud-init.
#   5. /etc/hosts on every node lists every node.
#   6. Root on HEAD can ssh to every compute node without a password or a
#      host key prompt (verify.sh and the later stages run from HEAD).
#   7. Wait until every VM answers on SSH, then print name, IP and state.
#   8. A --destroy flag that removes every VM and its overlay disk. Timed
#      runs start from nothing, so you will use it often.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
