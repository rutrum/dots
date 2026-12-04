{ config, ... }: {
  sops.secrets."nix-serve/secret-key-file".owner = "root";
  services.harmonia = {
    cache = {
      enable = true;
      # Reuses the old nix-serve signing key, so the public key trusted by all
      # hosts (modules/nixos/system.nix) stays valid. nix-serve itself is dead
      # on 26.11 (Nix perl bindings removed) and starman only serves
      # connections that never answer.
      signKeyPaths = [ config.sops.secrets."nix-serve/secret-key-file".path ];
      settings.bind = "[::]:9999";
    };
  };
}
