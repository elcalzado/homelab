# Homelab

My attempt at at an almost all-NixOS homelab!

## Design
Host files (`hosts/`) are platform-agnostic and describe WHAT a machine runs.
The platform is layered on in `flake.nix`, so each host produces multiple outputs
from one definition.

Modules (`modules/`) define reusable platform targets for each host and services
that any host can import. If a service definition has no variants then it lives
as a flat file within `modules/services`. Otherwise it gets a directory with a
`default.nix` as the "template".

## Layout
- `hosts/`    per-machine config
- `modules/`  shared building blocks
  - `default.nix`  baseline for every host
  - `disk.nix`     disk set up
  - `lxc.nix`      LXC platform adapter
  - `vm.nix`       VM platform adapter
  - `pc.nix`       Bare metal platform adapter
  - `rpi.nix`      Raspberry Pi platform adapter
  - `services/`    services hosts can import
- `configs/`  per-service config templates
- `scripts/`  per-service helper scripts
- `proxmox/`  Proxmox-host notes + container-creation scripts
- `docs/`     runbooks

## Hosts

| Name           | Address       | Platform |
|----------------|---------------|----------|
| manager        | `10.0.10.2`   | RPI      |
| mainsail       | `10.0.30.4`   | RPI      |
| qbittorrent    | `10.0.30.5`   | VM       |
| jellyfin       | `10.0.30.7`   | VM       |
| servarr        | `10.0.30.8`   | VM       |
| immich         | `10.0.30.9`   | VM       |
| portainer      | `10.0.30.10`  | LXC      |
| gatus          | `10.0.30.11`  | LXC      |
| runner         | `10.0.30.12`  | LXC      |
| builder        | `10.0.30.13`  | VM       |
| nextcloud      | `10.0.30.14`  | VM       |
| home-assistant | `10.0.30.15`  | LXC      |
| minebox        | `10.0.50.3`   | VM       |
| worker         | `10.0.50.2`   | RPI      |
| coolify        | `10.0.50.4`   | VM       |
| assistant      | `10.0.30.2`   | RPI      |