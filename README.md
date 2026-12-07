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
