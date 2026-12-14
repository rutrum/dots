# rutrum's dots

This directory manages the configuration and deployment of my personal computers using [NixOS](https://wiki.nixos.org/wiki/Overview_of_the_NixOS_Linux_distribution).  It also manages my user configuration using [home-manager](https://github.com/nix-community/home-manager).  The organization of this repo follows the structure set by [numtide/blueprint](https://github.com/numtide/blueprint).

This also manages my [pi coding agent](https://pi.dev) configuration.

## Directory Structure

* `hosts/<hostname>/configuration.nix`: NixOS configuration for `<hostname>`
* `hosts/<hostname>/users/rutrum.nix`: home-manager configuration on `<hostname>`
* `modules/nixos`: shared NixOS modules
* `modules/home`: shared home-manager modules
* `secrets`: secret files encrypted with sops-nix
* `pi`: pi coding agent configuration

The modules are not polished, nor meant for external use.  They are simply used to break up parts of my configuration and share between hosts and users.  Similarly for any packages.

## Hosts

I manage a few host machines on my home network:

| Host | Description |
|------|-------------|
| rumnas | Home server / NAS |
| rumtower | Gaming and workstation |
| rumprism | Laptop |
| saibaman | WIP remote gateway |
| nosk | VPS (rutrum.net) |
| rumpi | Raspberry pi that's currently unused |
| standalone | Home manager only for non-NixOS hosts |

## Storage

After (almost) losing some data that wasn't backed up, I have devised a new strategy for organizing my personal files.  This strategy is enforced in the `storage.nix` modules.  I had a few concerns about how to store my personal data.  I wanted them organized such that
1. I could easily add read/write privileges for human or process users to directories,
2. I could explicitly back up certain directories with a local-only backup or an encrypted cloud backup, and
3. I could easily navigate the directory structure to find existing files or insert new data.

Originally I considered top level directories based on use case or file type, like `books`, `repos`, `media`, etc.  But when losing data, having a maintainable backup strategy is the most important, which lead to making the top level directories align with back up strategy instead.  This lead to the follow tier system.
1. `guard` is intended for the most important of data.  It gets local and encrypted cloud backups.
2. `keep` is for important data, but isn't feasible to do encrypted cloud backups with, so its only local backups.
3. `mirror` is for data that is stored or managed by a different service, such as git repositories with remote locations, or syncthing directories, or nextcloud files.
4. `test` is for ephemeral files that I dont care about.  I dont necessarily want them in `/tmp` but if I lose them, I don't care.

Using this as the top level directories _forces_ me to consider how I want to backup some data.  Further, I can enforce that backup strategy across the entire directory via my configuration.  I dont need to modify my backup scheme to add individual directories as I remember them.

Inside these teirs are directories that are shaped like I originally imagined: similar file types/usage patterns.  This is also the level at which I would want to modify privileges for process users, or write symlinks, or mount in a container, etc.
