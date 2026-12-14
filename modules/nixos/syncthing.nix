{
  config,
  lib,
  ...
}:
let
  # Every device in the sync mesh. Hosts enable services.syncthing and set
  # their own dataDir/folder paths; folders automatically pair with every
  # other device here except themselves.
  syncthingDevices = {
    rumnas.id = "RTQB3TE-44YKVNI-GUEENNI-XN7WIFQ-ZKTLAZ4-6ZUNVF7-37JZ3QW-XWBE7AO";
    rumprism.id = "OLEKHRG-6BF7JZC-X4Y24UP-TECMIPV-3ZDRQCV-FLM2AUI-DGYJABL-XQK2KQJ";
    # Regenerated identity: rumtower's previous ID (VAMK7HO-...) no longer
    # matches its certificate; rumnas was rejecting it as an unknown device.
    rumtower.id = "4VYPLSA-CGOLFJP-6O6EGVA-WF7WPXT-ZDXSUXO-WD2N5I7-GUBRK6T-O57BGAO";
    pixel7.id = "MSUJMBA-Y43BYQV-46UWP42-MILYJF7-NTPNIKQ-Y6I6BZ7-PGW4YPK-HCZGZQK";
  };
in
{
  services.syncthing.settings = {
    devices = syncthingDevices;

    folders.notes = {
      id = lib.mkDefault "mqkjy-xoe93";
      devices = lib.mkDefault (
        lib.filter (d: d != config.networking.hostName) (builtins.attrNames syncthingDevices)
      );
    };
  };

  # No default folder path: each host must say where its notes live.
  assertions = lib.mkIf config.services.syncthing.enable [
    {
      assertion = config.services.syncthing.settings.folders.notes ? path;
      message = "services.syncthing.settings.folders.notes.path must be set explicitly on ${config.networking.hostName}";
    }
  ];
}
