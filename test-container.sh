#!/bin/bash
set -euo pipefail

IMAGE="localhost/lampdev-hardened-bootc:latest"
NAME="lampdev-bootc"

# Clean up any previous run
podman rm -f "$NAME" 2>/dev/null || true

echo "Starting bootc image in container mode..."
podman run -d --name "$NAME" \
  --privileged \
  --tmpfs /var/lib/containers:rw \
  -p 8080:8080 \
  "$IMAGE" \
  /sbin/init

echo "Waiting for systemd to initialize..."
sleep 5

echo "Fixing bootc storage symlink (container mode only)..."
podman exec "$NAME" bash -c '
  rm -f /usr/lib/bootc/storage
  mkdir -p /usr/lib/bootc/storage
'

echo "Provisioning podman secrets..."
podman exec "$NAME" /usr/local/bin/setup-secrets.sh

echo "Generated credentials:"
podman exec "$NAME" cat /root/lamp-secrets-generated.txt

echo "Pulling container images inside bootc..."
podman exec "$NAME" podman pull registry.access.redhat.com/hi/mariadb:latest
podman exec "$NAME" podman pull registry.access.redhat.com/hi/php:latest-fpm
podman exec "$NAME" podman pull registry.access.redhat.com/hi/httpd:latest

echo "Starting services..."
podman exec "$NAME" systemctl restart mariadb
sleep 10
podman exec "$NAME" systemctl restart php-fpm
sleep 5
podman exec "$NAME" systemctl restart httpd
sleep 2

echo "Service status:"
podman exec "$NAME" systemctl is-active mariadb php-fpm httpd

echo ""
echo "Setting up port forwarding..."
HTTPD_IP=$(podman exec "$NAME" podman inspect httpd --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}')
podman exec "$NAME" bash -c "nohup socat TCP-LISTEN:8080,fork,reuseaddr,bind=0.0.0.0 TCP:${HTTPD_IP}:8080 &"

echo ""
echo "Application is running at: http://127.0.0.1:8080"
echo "To stop: podman stop $NAME && podman rm $NAME"
