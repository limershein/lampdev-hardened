#!/bin/bash
set -euo pipefail

QCOW2="./output/qcow2/disk.qcow2"
VM_NAME="lampdev-hardened"
LIBVIRT_URI="qemu:///system"

if [ ! -f "$QCOW2" ]; then
  echo "Error: $QCOW2 not found. Run build-qcow2.sh first."
  exit 1
fi

EXISTING_STATE=$(virsh --connect "$LIBVIRT_URI" domstate "$VM_NAME" 2>/dev/null || true)

if [ -n "$EXISTING_STATE" ]; then
  echo "VM '$VM_NAME' already exists (state: $EXISTING_STATE)."
  read -rp "Remove existing VM and redeploy? [y/N] " answer
  if [[ "$answer" =~ ^[Yy]$ ]]; then
    if [ "$EXISTING_STATE" = "running" ]; then
      echo "Shutting down VM..."
      virsh --connect "$LIBVIRT_URI" destroy "$VM_NAME" 2>/dev/null || true
    fi
    echo "Removing VM definition..."
    virsh --connect "$LIBVIRT_URI" undefine "$VM_NAME" 2>/dev/null || true
  else
    echo "Aborted."
    exit 0
  fi
fi

echo "Launching VM: $VM_NAME"
sudo virt-install \
  --connect "$LIBVIRT_URI" \
  --name "$VM_NAME" \
  --cpu host-model \
  --vcpus 2 \
  --memory 4096 \
  --network network=default \
  --noautoconsole \
  --import \
  --disk "${QCOW2},format=qcow2" \
  --os-variant rhel10-unknown

echo ""
echo "VM '$VM_NAME' started. Waiting for IP address..."

VM_IP=""
for i in $(seq 1 30); do
  VM_IP=$(sudo virsh domifaddr "$VM_NAME" 2>/dev/null \
    | awk '/ipv4/ {split($4, a, "/"); print a[1]}')
  if [ -n "$VM_IP" ]; then
    break
  fi
  sleep 2
done

echo ""
if [ -n "$VM_IP" ]; then
  echo "VM '$VM_NAME' is running at: $VM_IP"
  echo "App: http://${VM_IP}:8080"
else
  echo "VM '$VM_NAME' started but IP not yet available."
  echo "Check manually: sudo virsh domifaddr $VM_NAME"
fi
echo "Console: sudo virsh console $VM_NAME"
echo "Login: admin / changeme"
