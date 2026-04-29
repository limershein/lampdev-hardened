# LAMP on RHEL 10 — Hardened Images with bootc

A hello world LAMP (Linux, Apache, MariaDB, PHP) application packaged as a RHEL 10 bootc image using Red Hat Hardened Images (Project Hummingbird) and logically bound images.

## Architecture

```
Browser :8080 → Apache httpd → proxy:fcgi → PHP-FPM :9000 → MariaDB :3306
```

Three containers run as systemd services via Podman Quadlets, managed by the bootc host OS:

| Service | Image | Description |
|---------|-------|-------------|
| httpd | `registry.access.redhat.com/hi/httpd:latest` | Apache 2.4 reverse proxy |
| php-fpm | `registry.access.redhat.com/hi/php:latest-fpm` | PHP 8.5 FastCGI process manager |
| mariadb | `registry.access.redhat.com/hi/mariadb:latest` | MariaDB 11.8 database server |

The base OS image is `registry.redhat.io/rhel10/rhel-bootc:latest`.

All application container images are [logically bound](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/using_image_mode_for_rhel_to_build_deploy_and_manage_operating_systems/building-and-managing-logically-bound-images) to the bootc image, meaning they are pre-fetched during `bootc upgrade` and available at boot without network access.

## Project Structure

```
lampdev-hardened/
├── Containerfile.bootc          # RHEL 10 bootc image definition
├── Containerfile                # Standalone PHP container (for podman-compose)
├── podman-compose.yml           # Standalone dev compose file
├── config.toml                  # VM user/disk config for bootc-image-builder
├── build-bootc.sh               # Build the bootc container image
├── build-qcow2.sh              # Convert bootc image to qcow2 disk image
├── test-container.sh            # Test bootc image in container mode
├── launch-vm.sh                 # Boot qcow2 as a VM with virt-install
├── app/
│   └── index.php                # Hello World PHP application
├── httpd/
│   └── proxy-php.conf           # Apache → PHP-FPM FastCGI proxy config
└── quadlets/
    ├── lamp.network             # Podman network for container DNS
    ├── mariadb-data.volume      # Persistent database volume
    ├── mariadb.container        # MariaDB systemd quadlet
    ├── php-fpm.container        # PHP-FPM systemd quadlet
    └── httpd.container          # Apache httpd systemd quadlet
```

## Prerequisites

- RHEL or Fedora host with an active Red Hat subscription
- Podman
- Authenticated to `registry.redhat.io` (`podman login registry.redhat.io`)
- For VM deployment: `virt-install` and `libvirt`

## Quick Start — Standalone (podman-compose)

Run the LAMP stack directly without bootc:

```bash
podman-compose up -d
# App at http://localhost:8080
```

## Quick Start — bootc Image

### 1. Build the bootc image

```bash
./build-bootc.sh
```

### 2. Test in container mode

```bash
./test-container.sh
# App at http://127.0.0.1:8080
```

### 3. Build a bootable qcow2 disk image

```bash
./build-qcow2.sh
# Output: ./output/qcow2/disk.qcow2
```

### 4. Launch as a VM

```bash
./launch-vm.sh
# Login: admin / changeme
# App at http://<vm-ip>:8080
```

## How Logically Bound Images Work

1. Quadlet `.container` files in `/usr/share/containers/systemd/` define each service
2. Symlinks in `/usr/lib/bootc/bound-images.d/` register them as logically bound
3. During `bootc upgrade`, bootc pre-fetches all bound images into `/usr/lib/bootc/storage`
4. At boot, systemd starts containers in dependency order: mariadb → php-fpm → httpd
5. Each container uses `GlobalArgs=--storage-opt=additionalimagestore=/usr/lib/bootc/storage` to access pre-fetched images

## The Application

`index.php` is a hello world page that:

- Connects to MariaDB via PDO
- Creates a `visits` table on first load
- Inserts a row on each page view
- Displays PHP version, MariaDB connection status, and total visit count

## Container Mode Testing Notes

When testing the bootc image in container mode (`test-container.sh`), the script works around two limitations that do not apply to real bootc deployments:

- **Broken storage symlink**: `/usr/lib/bootc/storage` is a symlink to `/sysroot/ostree/bootc/storage` which doesn't exist outside of a booted ostree system. The script replaces it with a real directory.
- **Image pre-fetching**: In a real bootc deployment, images are pre-fetched automatically. In container mode, they must be pulled manually.

## References

- [Red Hat Hardened Images (Project Hummingbird)](https://images.redhat.com/)
- [RHEL 10 — Building and managing logically bound images](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/10/html/using_image_mode_for_rhel_to_build_deploy_and_manage_operating_systems/building-and-managing-logically-bound-images)
- [How to embed containers on image mode for RHEL](https://developers.redhat.com/articles/2025/05/29/how-embed-containers-image-mode-rhel)
- [Podman Quadlet documentation](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html)

## Authors

- **Lucas Imershein** — limershe@redhat.com
- **Claude** (Anthropic) — AI pair programming assistant

## License

This project is licensed under the [Apache License, Version 2.0](LICENSE).

Red Hat container images used by this project are subject to the [Red Hat EULA](https://www.redhat.com/en/about/red-hat-end-user-license-agreements).
