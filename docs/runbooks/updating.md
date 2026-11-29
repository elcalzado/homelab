# Runbook: Update / upgrade (`flake.lock`)

---

## 1. Bump the lock

```bash
cd ~/homelab
git switch -c update-inputs

nix flake update                 # all inputs
nix flake update nixpkgs         # or one only

git commit -am "flake.lock: update inputs"
git push -u origin update-inputs
```

## Bump to a new NixOS release

1. Edit `flake.nix`: `nixpkgs.url = "github:NixOS/nixpkgs/nixos-XX.YY";`
2. `nix flake update nixpkgs`
3. Commit `flake.nix` and `flake.lock` together.

> Never change `system.stateVersion` when bumping releases.

---

## 2. Deploy

Actions → **deploy** → pick host → `dry-activate` → Run workflow.
Approve when the `production` environment prompts.

Review the `-- package changes --` diff in the log, then repeat with `switch`.

### From the workstation instead

```bash
cd ~/homelab
./scripts/deploy.sh <node> dry-activate
./scripts/deploy.sh <node> switch
```

Node names are the keys of `deploy.nodes` in `flake.nix`.

---

## 3. If it breaks

See [rollback.md](rollback.md).

```bash
git revert <lock-commit> && git push
```

Then deploy the reverted lock.

---

## Notes

- `flake.nix` and its `flake.lock` change go in the **same commit**.
- `nixpkgs` builds every host whose `meta.nix` sets `channel = "stable"`.
- A host goes on `channel = "unstable"` only when its NixOS module, not just its
  package, must be newer.
- A single newer package comes from the `pkgs-unstable` module argument: name it
  in the module header and use `pkgs-unstable.<name>`.
