#!/usr/bin/env bash
# Stage 1 of drill 1: get the bare server ready to run VMs.
# Run as root on the bare server. Spec: docs/10-drill-cluster.md (R1).
#
# Done when:
#   - /dev/kvm exists and `virsh list --all` works
#   - the libvirt network "default" is active and set to autostart
#   - the base image from BASE_IMAGE_URL sits in IMG_DIR
#   - root on this server has an SSH key pair
#
# Steps to write. Keep every step safe to run twice.
#   1. Stop with a clear message if /dev/kvm is missing (no hardware
#      virtualisation, or nested virtualisation is off in the cloud VM).
#   2. Install the virtualisation packages (qemu-kvm, libvirt, virt-install,
#      plus genisoimage or cloud-utils if your cloud-init method needs them)
#      and start libvirt.
#   3. Make sure the "default" network is defined, started and autostarted.
#   4. Download the base image into IMG_DIR unless it is already there.
#      Onsite, start this download first: it is the slowest step.
#   5. Create root's SSH key if it does not exist. 02-vms.sh puts the
#      public half into every VM.

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

echo "${0##*/}: not written yet, see the steps at the top of this file" >&2
exit 1
