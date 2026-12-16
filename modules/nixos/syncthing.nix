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

  # `syncthing-init` rewrites the live syncthing config on every activation.
  # Any folder whose config it changes is restarted, and a folder restart
  # triggers a full scan; while that scan runs, REST calls needing the model
  # mutex -- including the merge's own POST -- do not answer. The generated
  # merge script waits with `curl --retry 1000` but no `--max-time`, and curl
  # only retries *errors*: a request that is merely waiting never becomes one.
  # So the merge waits as long as the scan takes, and since syncthing-init is
  # part of the activation transaction, `nixos-rebuild switch` waits with it.
  # Observed 2026-12-14, when a tierRoot bug pointed this folder at the whole
  # disk: six-minute scans, and merges that hung for minutes at a time.
  #
  # A healthy merge is sub-second, so bound it and retry: a slow scan then
  # costs a little switch time instead of hanging the rebuild or silently
  # dropping the config.
  systemd.services.syncthing-init = lib.mkIf config.services.syncthing.enable {
    serviceConfig = {
      TimeoutStartSec = "30s";
      # the merge can also be stopped mid-flight, e.g. by the
      # `POST /rest/system/restart` at the end of its own run
      TimeoutStopSec = "30s";
      Restart = "on-failure";
      RestartSec = "15s";
    };
    # cap the retries so a genuinely broken config cannot loop forever
    startLimitIntervalSec = 300;
    startLimitBurst = 3;
  };

  # No default folder path: each host must say where its notes live.
  assertions = lib.mkIf config.services.syncthing.enable [
    {
      assertion = config.services.syncthing.settings.folders.notes ? path;
      message = "services.syncthing.settings.folders.notes.path must be set explicitly on ${config.networking.hostName}";
    }
  ];
}
