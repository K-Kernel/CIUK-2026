#!/usr/bin/env bash
# Stage 2 of drill 1: create the head and compute VMs.
# Run as root on the bare server:
#   sudo ./02-vms.sh            create head, c1, c2 (skips any that already exist)
#   sudo ./02-vms.sh --destroy  remove them all, for a run from scratch
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=/dev/null
source "$here/inventory.env"

if [[ $EUID -ne 0 ]]; then
  echo "run this with sudo" >&2
  exit 1
fi

read -r -a computes <<<"$COMPUTE"
read -r -a compute_ips <<<"$COMPUTE_IPS"
names=("$HEAD" "${computes[@]}")
ips=("$HEAD_IP" "${compute_ips[@]}")
base="$IMG_DIR/${BASE_IMAGE_URL##*/}"

# Each VM gets a fixed MAC address built from the last number of its IP
# (.10 becomes 0a), so the DHCP reservation always gives it the same IP.
mac_for() { printf '52:54:00:00:00:%02x' "${1##*.}"; }

if [[ ${1:-} == --destroy ]]; then
  for i in "${!names[@]}"; do
    n=${names[$i]}
    ip=${ips[$i]}
    mac=$(mac_for "$ip")
    if virsh dominfo "$n" >/dev/null 2>&1; then
      virsh destroy "$n" >/dev/null 2>&1 || true   # power it off if it is running
      virsh undefine "$n" --nvram >/dev/null        # delete the VM and its UEFI settings file
    fi
    rm -f "$IMG_DIR/$n.qcow2"
    netxml=$(virsh net-dumpxml default)
    if grep -q "mac='$mac'" <<<"$netxml"; then
      virsh net-update default delete ip-dhcp-host "<host mac='$mac' name='$n' ip='$ip'/>" --live --config >/dev/null
    fi
    ssh-keygen -R "$ip" >/dev/null 2>&1 || true     # forget its old host key
  done
  echo "all VMs removed"
  exit 0
fi

# Keys allowed into every VM as root: this server's root key, plus the keys you
# log in to the Pi with, so you can also reach the VMs from your Mac.
keys=$(cat /root/.ssh/id_ed25519.pub; cat "/home/${SUDO_USER:-kk}/.ssh/authorized_keys" 2>/dev/null || true)

# The same /etc/hosts goes on every node.
hosts="127.0.0.1 localhost"
for i in "${!names[@]}"; do
  hosts+=$'\n'"${ips[$i]} ${names[$i]}"
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

for i in "${!names[@]}"; do
  n=${names[$i]}
  ip=${ips[$i]}
  mac=$(mac_for "$ip")
  if virsh dominfo "$n" >/dev/null 2>&1; then
    echo "$n already exists, skipping"
    continue
  fi
  if [[ $n == "$HEAD" ]]; then
    ram=$HEAD_RAM_MB
    cpus=$HEAD_VCPUS
  else
    ram=$COMPUTE_RAM_MB
    cpus=$COMPUTE_VCPUS
  fi

  # 1. DHCP reservation: this MAC always gets this IP. Ask first, add only if missing.
  netxml=$(virsh net-dumpxml default)
  if ! grep -q "mac='$mac'" <<<"$netxml"; then
    virsh net-update default add ip-dhcp-host "<host mac='$mac' name='$n' ip='$ip'/>" --live --config
  fi

  # 2. Disk: a thin layer on top of the base image. It stores only this VM's
  #    changes, so making one takes a second and the base image stays untouched.
  qemu-img create -q -f qcow2 -F qcow2 -b "$base" "$IMG_DIR/$n.qcow2" "${DISK_GB}G"

  # 3. cloud-init settings. The VM reads them once, on its first boot.
  cat >"$work/$n.yaml" <<EOF
#cloud-config
hostname: $n
fqdn: $n
timezone: Europe/London
ssh_pwauth: false
disable_root: false
ssh_authorized_keys:
$(sed -e '/^[[:space:]]*$/d' -e '/^#/d' -e 's/^/  - /' <<<"$keys")
manage_etc_hosts: false
write_files:
  - path: /etc/hosts
    content: |
$(sed 's/^/      /' <<<"$hosts")
runcmd:
  - systemctl enable --now chronyd
EOF

  # 4. Create the VM and boot it from its disk (--import), with the cloud-init file attached.
  virt-install --name "$n" --memory "$ram" --vcpus "$cpus" \
    --arch aarch64 --machine virt --boot uefi --cpu host-passthrough \
    --osinfo rocky9 \
    --disk "path=$IMG_DIR/$n.qcow2,format=qcow2,bus=virtio" \
    --network "network=default,mac=$mac,model=virtio" \
    --cloud-init "user-data=$work/$n.yaml" \
    --import --graphics none --noautoconsole
done

# 5. Wait until every VM answers on SSH. The first boot takes a minute or two.
for i in "${!names[@]}"; do
  ip=${ips[$i]}
  printf 'waiting for %s (%s)' "${names[$i]}" "$ip"
  for _ in $(seq 1 60); do
    if ssh -o BatchMode=yes -o ConnectTimeout=3 -o StrictHostKeyChecking=accept-new "root@$ip" true 2>/dev/null; then
      echo " up"
      continue 2
    fi
    printf '.'
    sleep 5
  done
  echo " no answer after 5 minutes" >&2
  exit 1
done

# 6. Root on the head node can ssh to every node: give it this server's key and
#    every node's host key. verify.sh and the later stages run from the head node.
scp -q /root/.ssh/id_ed25519 "root@$HEAD_IP:/root/.ssh/id_ed25519"
ssh "root@$HEAD_IP" "chmod 600 /root/.ssh/id_ed25519 && ssh-keyscan -q ${names[*]} > /root/.ssh/known_hosts"

echo
virsh list --all
for i in "${!names[@]}"; do echo "${names[$i]}  ${ips[$i]}"; done
