#!/bin/bash
set -euo pipefail

IMAGE="localhost/lampdev-hardened-bootc:latest"
OUTPUT_DIR="./output"
USER_STORAGE="${HOME}/.local/share/containers/storage"

# Logically bound images that must be present in root storage for bootc install
BOUND_IMAGES=(
  "registry.access.redhat.com/hi/mariadb:latest"
  "registry.access.redhat.com/hi/php:latest-fpm"
  "registry.access.redhat.com/hi/httpd:latest"
)

mkdir -p "$OUTPUT_DIR"

# Copy bootc image from rootless to root storage
echo "Copying bootc image to root storage..."
sudo podman pull "containers-storage:[overlay@${USER_STORAGE}]${IMAGE}"

# Pull bound images into root storage so bootc install can resolve them
echo "Pulling logically bound images into root storage..."
for img in "${BOUND_IMAGES[@]}"; do
  echo "  Pulling $img..."
  sudo podman pull "$img"
done

echo "Building qcow2 disk image from $IMAGE..."
sudo podman run --rm --privileged \
  --security-opt label=type:unconfined_t \
  -v /var/lib/containers/storage:/var/lib/containers/storage \
  -v "${OUTPUT_DIR}:/output" \
  -v ./config.toml:/config.toml:ro \
  registry.redhat.io/rhel10/bootc-image-builder:latest \
  --type qcow2 \
  "$IMAGE"

echo "qcow2 image created at: ${OUTPUT_DIR}/qcow2/disk.qcow2"
