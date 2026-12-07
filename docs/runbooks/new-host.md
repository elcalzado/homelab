# Runbook: New host

**Goal:** get a new service running on a new machine, deployed from this repo.

---

## Step 1 — Repo work

Make these three changes, then commit and push **before** touching the machine.

**1. Service module** — `modules/services/<name>.nix`
What the host runs. Platform-agnostic; reusable by any host.

**2. Host file** — `hosts/<name>/default.nix`
Identity + which modules it pulls in. No platform details.

```nix
{ ... }:
{
  imports = [
    ../../modules/default.nix
    ../../modules/services/<name>.nix
  ];

  networking.hostName = "<name>";
  system.stateVersion = "XX.YY";    # set once per host, never change
}
```

If this service will perform backups to the NAS, use the following command to populate
the SSH private key:

```bash
sops set secrets/<host>.yaml   '["backup"]["sshKey"]'   "$(jq -Rs . < /path/to/key)"
```

**Commit + push:**

```bash
cd ~/homelab
git add .
git commit -m "<name>: new host"
git push
```

---

## Step 2 (LXC) — Provision + first deploy

### 2a. Create the container

Generate the container script with `bash proxmox/generate.sh <name> lxc`; it writes
`proxmox/lxc/<name>.sh`. Run that on the Proxmox host to `pct create` the container, then:

```bash
pct start <ctid>
pct enter <ctid>

# Now inside of the lxc
source /etc/set-environment
```

SSH will be set up when the build is finished using the public key(s) in default.nix

### 2b. First build

```bash
passwd root                               # temp root password

# sops hosts: age key first
install -d -m700 /var/lib/sops-nix
cat > /var/lib/sops-nix/key.txt           # paste key, then Ctrl-D
chmod 600 /var/lib/sops-nix/key.txt

# swap the template's key-only sshd for a throwaway permissive one (absolute path required)
systemctl stop sshd.socket sshd.service 2>/dev/null; pkill -x sshd 2>/dev/null
ssh-keygen -A
/run/current-system/sw/bin/sshd -o PermitRootLogin=yes -o PasswordAuthentication=yes
```

From your workstation, builds on `builder`, activates in the container:

```bash
ssh-copy-id root@<host-ip>

nix run --extra-experimental-features 'nix-command flakes' \
  nixpkgs#nixos-rebuild-ng -- switch \
  --flake .#<host>-amd64-lxc \
  --target-host root@<host-ip>
```

Jump to Step 3.

---

## Install images

VMs, PCs, and Raspberry Pis install from an image built from the host's own
config, so the installer boots with the host's address, hostname, and SSH keys.
Only the image gets passwordless sudo and root SSH login, for the first deploy.

| Platform | Image | Build |
|---|---|---|
| VM, PC | ISO | `nix build .#nixosConfigurations.<host>-<target>.config.system.build.images.iso` |
| Raspberry Pi | SD card | `nix build .#nixosConfigurations.<host>-arm64-rpi.config.system.build.images.sd-card` |

The ISO lands in `result/iso/`, the SD image in `result/sd-image/`.

---

## Step 2 (VM) — Provision + first deploy

### 2a. Create the VM

Build the host's ISO and upload it to Proxmox's ISO storage as `<name>.iso`:

```bash
nix build .#nixosConfigurations.<name>-amd64-vm.config.system.build.images.iso
```

Create the VM with `proxmox/vm/<name>.sh` (using `proxmox/generate.sh <name> vm`),
then start it.

### 2b. Install from your workstation

Set a temporary root password over SSH:

```bash
ssh guster@<host-ip>
sudo passwd root
```

For hosts that use sops, hand the age key to the installer so it's present on
first boot:

```bash
mkdir -p /tmp/extra/var/lib/sops-nix && cp /path/to/key.txt /tmp/extra/var/lib/sops-nix/key.txt
```

The following command partitions the disk, installs the whole config, and reboots:

```bash
nix run --extra-experimental-features "nix-command flakes"  \
  github:nix-community/nixos-anywhere --                    \
  --flake .#<host>-amd64-vm                                 \
  --extra-files /tmp/extra                                  \
  root@<host-ip>
```

Jump to Step 3

---

## Step 2 (PC) — Provision + first deploy

### 2a. Describe the disks

Set the install disk in `hosts/<name>/meta.nix`:

```nix
{
  targets = {
    amd64-pc = {
      channel = "stable";
      diskLayout.disks.default = "/dev/nvme0n1";
    };
  };
}
```

### 2b. Write the ISO to a USB stick

```bash
nix build .#nixosConfigurations.<name>-amd64-pc.config.system.build.images.iso
sudo dd if=$(echo result/iso/*.iso) of=/dev/sdX bs=4M conv=fsync status=progress
```

Disable Secure Boot in the firmware setup, then boot the PC from the USB stick
in UEFI mode.

### 2c. Install from your workstation

Set a temporary root password over SSH:

```bash
ssh guster@<host-ip>
sudo passwd root
```

For hosts that use sops, hand the age key to the installer so it's present on
first boot:

```bash
mkdir -p /tmp/extra/var/lib/sops-nix && cp /path/to/key.txt /tmp/extra/var/lib/sops-nix/key.txt
```

The following command partitions the disk, installs the whole config, and reboots:

```bash
nix run --extra-experimental-features "nix-command flakes"  \
  github:nix-community/nixos-anywhere --                    \
  --flake .#<host>-amd64-pc                                 \
  --extra-files /tmp/extra                                  \
  root@<host-ip>
```

Remove the USB stick when the PC reboots. Jump to Step 3

---

## Step 2 (Raspberry Pi) — Provision + first deploy

Every board boots the same way: the Pi firmware on the SD card's FIRMWARE
partition loads U-Boot, and U-Boot boots the generation in `/boot` on the SD
card's second partition. On disko hosts root lives on NVMe, but `/boot` stays
on the SD card.

If this is being done on the Raspberry Pi with no Ethernet, a temporary SSID and
PSK must be used.

It's a chicken and the egg situation where we need the network to install the age key but
the target needs the age key to decrypt the secrets and connect to the network. This can also be solved
using serial console but for me, that's more work than using a temporary WLAN.

### 2a. Fill in temporary details

For wireless targets create your temporary WLAN and place its information in the host's
`default.nix`:

```nix
# Comment out any secretsFile if set since wpa_supplicant will fail with it on before age key is in
networking.wireless.networks."<your-ssid>".psk = "<your-psk>";
```

### 2b. Flash the image to the SD card

```bash
nix build .#nixosConfigurations.<host>-arm64-rpi.config.system.build.images.sd-card
sudo dd if=$(echo result/sd-image/*.img) of=/dev/sdX bs=4M conv=fsync status=progress
```

### 2c. Install from your workstation

Set a temporary root password over SSH:

```bash
ssh guster@<host-ip>
sudo passwd root
```

#### Non-disko

The SD card becomes the system. On target over SSH:

```bash
sudo install -d -m700 /var/lib/sops-nix
sudo tee /var/lib/sops-nix/key.txt > /dev/null    # paste key, then Ctrl-D
sudo chmod 600 /var/lib/sops-nix/key.txt
```

On workstation:

```bash
nix run --extra-experimental-features 'nix-command flakes' \
  nixpkgs#nixos-rebuild-ng -- switch                       \
  --flake .#<host>-arm64-rpi                               \
  --target-host root@<host-ip>
```

#### Disko

For hosts that use sops, hand the age key to the installer so it's present on
first boot:

```bash
mkdir -p /tmp/extra/var/lib/sops-nix && cp /path/to/key.txt /tmp/extra/var/lib/sops-nix/key.txt
```

The following command partitions the NVMe, installs the whole config with
`/boot` on the SD card, and reboots. Leave the SD card in.

```bash
nix run --extra-experimental-features "nix-command flakes" \
  github:nix-community/nixos-anywhere --                   \
  --flake .#<host>-arm64-rpi                               \
  --build-on remote                                        \
  --extra-files /tmp/extra                                 \
  root@<host-ip>
```

Jump to Step 3

---

## Step 3 — Add it to the deploy pipeline

**1.** Add `<name>` to the `host` dropdown in `.github/workflows/deploy.yml`
and `.github/workflows/rollback.yml`.

**2.** Add the host to the README table.

Commit and push, then deploy from `Actions` → `deploy` → `dry-activate`,
then `switch`.

---

## Step 4 — Steady state

`Actions` → `deploy` → _pick host_ → `switch`. See [updating.md](updating.md).

...or...

From workstation (builds on builder):
```bash
nix run --extra-experimental-features 'nix-command flakes' \
  nixpkgs#nixos-rebuild-ng -- switch \
  --flake .#<host>-<arch>-<platform> \
  --target-host guster@<host>.home.arpa \
  --sudo --ask-sudo-password
```

...or...

From workstation (builds on host):
```bash
rsync -a --delete --exclude='.git' ./ guster@<host>.home.arpa:~/homelab/ 
ssh -t guster@<host>.home.arpa 'cd ~/homelab && sudo nixos-rebuild switch --flake .#<host>-<arch>-<platform>'
```


---

## Notes

- **stateVersion** is per-host and set once. Never bump it to "upgrade". More info in
  [updating.md](updating.md).
- Steps 1-2 are the only manual `nixos-rebuild` a host ever needs. Everything
  after goes through Actions.
- The workstation offloads Linux builds to `builder` via `/etc/nix/machines`. 
