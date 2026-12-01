#!/usr/bin/env bash

set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

#Check for root
if [[ $EUID -ne 0 ]]; then 
	echo "sudo is needed to run this" >&2
	exit 1
fi

# Check if /dev/kvm exist
if [[ ! -c /dev/kvm ]]; then
	echo "/dev/kvm is missing" >&2
	exit 1
fi

# Install packages
apt-get update
apt-get install -y  qemu-system-arm qemu-efi-aarch64 qemu-utils libvirt-daemon-system libvirt-daemon-config-network virtinst genisoimage xorriso

if ! virsh list --all >/dev/null; then 
	echo " libvirt is not answering">&2
	exit 1
fi

# Check if default network is already running 
info=$(virsh net-info default)
if ! grep -q '^Active: *yes' <<< "$info"; then
	virsh net-start default
fi

if ! grep -q '^Autostart: *yes' <<< "$info"; then
	virsh net-autostart default
fi


# Base image directory
mkdir -p "$IMG_DIR" 
img="$IMG_DIR/${BASE_IMAGE_URL##*/}"
if [[ ! -f $img ]]; then
	curl -fL -o "$img.part" "$BASE_IMAGE_URL"
	mv "$img.part" "$img"
fi

#root SSH key
if [[ ! -f /root/.ssh/id_ed25519 ]]; then
	mkdir -p /root/.ssh
	chmod 700 /root/.ssh
	ssh-keygen -q -t ed25519 -N "" -f /root/.ssh/id_ed25519
fi

echo "Stage 1: done"
virsh net-list --all
ls -lh "$img"
