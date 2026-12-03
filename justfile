# List available recipes
default:
    @just --list

# rumnas acts as the build farm and binary cache (nix-serve).
builder := "ssh-ng://rutrum@rumnas.lynx-chromatic.ts.net"
# Flake attribute of the machine running just.
here := `hostname`

# Build a host configuration on rumnas, without switching.
# Defaults to this machine; pass a hostname to build another into the cache.
build host=here:
    nixos-rebuild build --flake .#{{ host }} --build-host {{ builder }} --use-substitutes

# Build this machine on rumnas, then activate it locally.
switch:
    nixos-rebuild switch --flake .#{{ here }} --build-host {{ builder }} --use-substitutes

# Deploy nosk — builds locally, switches remotely via sudo
deploy-nosk:
    nixos-rebuild switch --flake .#nosk --target-host rutrum@rutrum.net --sudo

# Run git hooks (prek) against all files
lint:
    prek run --all-files
