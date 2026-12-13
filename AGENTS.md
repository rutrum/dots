# AGENTS.md

## Architecture Overview

### Structure
- **Framework:** [Blueprint](https://github.com/numtide/blueprint) for flake organization
- **NixOS 26.11** (release branch with unstable fallback)
- **Home Manager** for user configuration
- **SOPS-nix** for encrypted secrets management using age encryption
- **Flakes** enabled for reproducible builds

### Directory Organization
```
/hosts/               - Per-machine NixOS configurations
/modules/nixos/       - Shared NixOS modules
/modules/home/        - Shared Home Manager modules
/secrets/             - SOPS-encrypted secrets (age encryption)
/lib/                 - Helper functions (e.g., Podman network creation)
```

### Hosts

| Host | Role | Key Details |
|------|------|-------------|
| rumnas | Home Server/NAS | RAID (btrfs at /mnt/raid), NVIDIA GPU, runs containerized services |
| rumtower | Gaming/Workstation | KDE Plasma + SDDM Wayland, PostgreSQL, CIFS mount |
| rumprism | Laptop | Intel iGPU, Niri Wayland experimental |
| saibaman | WIP remote gateway | Borg backup destination |
| nosk | VPS | Nextcloud, static sites (rutrum.net, stringcase.org) |
| rumpi | 3D Printer | OctoPrint (mostly unused) |
| standalone | Home Manager only | User config only |

### Network

- **Tailscale:** rumnas (100.73.14.110), rumtower as exit nodes
- **LAN:** 192.168.50.0/24 (rumnas: .3)
- **DNS Split-Horizon:** AdGuard provides .3 for LAN, Tailscale IP for VPN clients

### Common Paths

- RAID: `/mnt/raid`
- Immich: `/mnt/raid/immich`
- Paperless: `/mnt/raid/services/paperless`
- Books: `/mnt/raid/homes/rutrum/books`

### Service Access

All services accessible via `*.rum.internal` through Caddy. Key endpoints:
- Dashboard: `rum.internal`
- Grafana: `grafana.rum.internal`

## Managing SOPS Secrets

SOPS-nix with age encryption. Keys at: `/home/rutrum/.config/sops/age/keys.txt`

Secrets live in `/secrets/` as SOPS-encrypted YAML files. The default shared file is `secrets.yaml` (used by most hosts). Per-host files exist for hosts with distinct secrets (e.g. `nosk.yaml`, `saibaman.yaml`).

### Adding a new secret

**The AI must never run `sops` to edit encrypted files - only the user does that.**

The AI can:
1. Define the secret reference in a Nix module
2. Wire it into configs, env vars, etc.

The user then runs:
```bash
sops edit secrets/secrets.yaml
```
And adds the new entry in YAML format.

### Using secrets in Nix configs

There are two common patterns in this repo:

#### Pattern 1: Secret value as a file path (app reads the file)

The secret contains the raw value. The Nix config passes the decrypted file path to the application.

```nix
# Define the secret
sops.secrets."grafana/secret_key" = {
  owner = "grafana";
  restartUnits = ["grafana.service"];
};

# Reference the decrypted file path
secret_key = "$__file{${config.sops.secrets."grafana/secret_key".path}}";
```

The sops file entry for this would be:
```yaml
grafana:
    secret_key: <encrypted-value>
```

#### Pattern 2: Rendered env file via `sops.templates` (KEY=VALUE format)

Used when an app consumes an env file. Non-sensitive env vars stay in plain
Nix (`environment` on the container/service, or literal text in the template);
only secret *values* live in sops, one key each, injected via `sops.placeholder`:

```nix
# Define the secrets (one key per secret value)
sops.secrets."romm/auth-secret-key" = {
  restartUnits = [ "podman-romm.service" ];
};

# Render the env file; plaintext scaffolding is visible in Nix
sops.templates."romm/env" = {
  restartUnits = [ "podman-romm.service" ];
  content = ''
    ROMM_AUTH_SECRET_KEY=${config.sops.placeholder."romm/auth-secret-key"}
  '';
};

# Wire the rendered file into the app
environmentFiles = [ config.sops.templates."romm/env".path ];
```

The sops file entry for this would be:
```yaml
romm:
    auth-secret-key: <encrypted-value>
```

Never store whole `KEY=VALUE` env blocks as a single sops entry, and never
put non-sensitive fields (OIDC client IDs, feature flags, URLs) into sops.

#### Pattern 3: Secret in a command string

Used for things like backup passphrases where the secret value is passed via shell substitution.

```nix
sops.secrets."borg/rumnas_borgbase_passphrase".owner = "borg";

passCommand = "cat \${secrets."borg/rumnas_borgbase_passphrase".path}";
```

### Important rules

- **The AI never edits `.yaml` files in `/secrets/`.** Those are SOPS-encrypted and must be opened with `sops` by the user.
- The AI defines the Nix module side (the `sops.secrets."..."` references and how they're wired in).
- Secret ownership (`owner`) should match the user/group that needs to read it at runtime.
- The decrypted files appear at `/run/secrets/<path>` at activation time.

## Common Workflows

### Nix gotchas

- `builtins.getFlake (toString ./.)` inside `nix eval --expr` needs `--impure` on this repo (dirty git tree); without it the error is "cannot call 'getFlake' on unlocked flake reference".

### Building the System

Don't ever switch the configuration.  But after changes to a system, you can test it with
```bash
nixos-rebuild build --flake .#<system>
```

### Linting / Git Hooks

Git hooks are managed by [prek](https://prek.j178.dev) via `prek.toml` (not pre-commit). The
config enables prek's builtin hooks plus `nixfmt` for Nix files. `devshell.nix` provides both
`prek` and `nixfmt`.

```bash
just lint                        # run all hooks against every file
nix develop -c prek run          # run hooks against staged files
nix develop -c prek run <hook-id>  # run a single hook
nix develop -c prek install -f   # (re)install the .git/hooks/pre-commit shim
```

Nix code is formatted with `nixfmt` (RFC style), not `alejandra`.

### Using Packages from nixpkgs-unstable

In home-manager modules, use `pkgs-unstable.<package>` (provided via `_module.args` in `rutrum.nix` with `allowUnfree = true`). For example:

```nix
{ pkgs, pkgs-unstable, ... }: {
  # In home.packages
  home.packages = [
    pkgs-unstable.yt-dlp
  ];

  # Or for programs with a package option
  programs.opencode = {
    enable = true;
    package = pkgs-unstable.opencode;
  };
}
```

In NixOS modules, use `perSystem.nixpkgs-unstable.<package>` (note: this does not have `allowUnfree` configured).
