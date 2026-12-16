# Shared borg plumbing for backup jobs: the borg service account used by
# outgoing jobs and incoming borg serve connections. Hosts define their
# jobs in their own borg module (hosts/rumnas/borg.nix,
# hosts/rumtower/borg.nix) and import this one.
{
  pkgs,
  ...
}:
{
  users = {
    users.borg = {
      isSystemUser = true;
      group = "borg";
      home = "/var/lib/borg";
      createHome = true;
      description = "Borg backup service account";
      # sshd runs authorized_keys command= through the user's shell, so
      # incoming borg serve connections need a real shell. Outgoing jobs
      # are unaffected.
      shell = pkgs.bash;
    };
    groups.borg = { };
  };
}
