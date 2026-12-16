{
  config,
  pkgs,
  inputs,
  ...
}:
let
  # https://github.com/jdoscher/kist — self-hosted visual library / moodboards.
  # Bump these together to upgrade: the systemd oneshot below builds the
  # images fresh from the new source; old tags stay on disk until pruned.
  version = "2.1.0";
  rev = "5e446bab6abe8656810a189f4608b36c2baff096";
  srcHash = "sha256-JbQYiXnjGI0Xh/ZysY3WE7kJQyZH2SjCVstPBH0VZtA=";

  src = pkgs.fetchFromGitHub {
    owner = "jdoscher";
    repo = "kist";
    inherit rev;
    hash = srcHash;
  };

  dataDir = "/mnt/barracuda/kist";
in
{
  services.caddyProxy.services.kist.port = 8086;

  systemd.services = inputs.self.lib.mkPodmanNetwork config "kist" // {
    # Kist publishes no container images (its README badge notwithstanding):
    # upstream compose builds app/worker from ./Dockerfile and the ML service
    # from ./ml/Dockerfile. Build both on the host from the pinned source.
    # First boot takes a while (npm + pip + onnxruntime), and the ml container
    # downloads ~600 MB of models on first start.
    kist-build-images = {
      description = "Build kist container images from pinned source";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];
      before = [
        "kist.service"
        "kist-worker.service"
        "kist-ml.service"
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script =
        let
          podman = "${config.virtualisation.podman.package}/bin/podman";
        in
        ''
          ${podman} image exists ghcr.io/jdoscher/kist:v${version} || \
            ${podman} build -t ghcr.io/jdoscher/kist:v${version} \
              --build-arg KIST_GIT_COMMIT=v${version} ${src}
          ${podman} image exists ghcr.io/jdoscher/kist-ml:v${version} || \
            ${podman} build -f ${src}/ml/Dockerfile -t ghcr.io/jdoscher/kist-ml:v${version} ${src}
        '';
    };
  };

  # The owner bearer token for the UI, API and MCP endpoint (16+ chars).
  # Add `kist/token` to secrets/secrets.yaml: sops edit secrets/secrets.yaml
  sops.templates."kist.env".content = ''
    KIST_TOKEN=${config.sops.placeholder."kist/token"}
  '';
  sops.templates."kist.env".restartUnits = [
    "kist.service"
    "kist-worker.service"
  ];
  sops.secrets."kist/token".restartUnits = [
    "kist.service"
    "kist-worker.service"
  ];

  # the containers
  virtualisation.oci-containers.containers = {
    kist = {
      # Built locally by kist-build-images.service from the pinned source
      # (upstream publishes no images). Tagged with upstream's own ghcr path
      # per their README badge; pull = "never" keeps podman from ever trying
      # to fetch it. If upstream ever publishes releases, switch to
      # pull = "missing" and the tag resolves for real.
      image = "ghcr.io/jdoscher/kist:v${version}";
      pull = "never";
      cmd = [ "api" ];
      # Kist insists on uid/gid 1000; keep in sync with the tmpfiles owner
      user = "1000:1000";
      ports = [ "127.0.0.1:8086:8000" ]; # loopback-only: Caddy proxies to it
      volumes = [ "${dataDir}/library:/library" ];
      environment = {
        # internal to the podman network only (db publishes no port)
        KIST_DATABASE_URL = "postgresql+psycopg://kist:password@kist-db:5432/kist";
        KIST_PUBLIC_URL = "https://kist.internal.rutrum.net";
        TZ = config.time.timeZone;
        # Captions are off by default. To enable with the local LocalAI
        # (host-networked on :8089), set:
        #   KIST_CAPTION_PROVIDER = "openai";
        #   KIST_CAPTION_URL = "http://<podman-gateway>:8089/v1";
        #   KIST_CAPTION_MODEL = "<vision model loaded in LocalAI>";
      };
      environmentFiles = [ config.sops.templates."kist.env".path ];
      dependsOn = [ "kist-db" ];
      autoStart = true;
      networks = [ "kist" ];
    };

    kist-worker = {
      # see the kist container comment: locally built, pull = "never"
      image = "ghcr.io/jdoscher/kist:v${version}";
      pull = "never";
      cmd = [ "worker" ];
      user = "1000:1000";
      volumes = [ "${dataDir}/library:/library" ];
      environment = {
        KIST_DATABASE_URL = "postgresql+psycopg://kist:password@kist-db:5432/kist";
        # our container is kist-ml, not upstream's "ml"
        KIST_ML_URL = "http://kist-ml:8000";
        TZ = config.time.timeZone;
      };
      environmentFiles = [ config.sops.templates."kist.env".path ];
      dependsOn = [
        "kist-db"
        "kist-ml"
      ];
      autoStart = true;
      networks = [ "kist" ];
    };

    kist-db = {
      image = "docker.io/pgvector/pgvector:pg16";
      volumes = [ "${dataDir}/db:/var/lib/postgresql/data" ];
      environment = {
        POSTGRES_USER = "kist";
        POSTGRES_PASSWORD = "password";
        POSTGRES_DB = "kist";
      };
      autoStart = true;
      networks = [ "kist" ];
    };

    kist-ml = {
      # see the kist container comment: locally built, pull = "never"
      image = "ghcr.io/jdoscher/kist-ml:v${version}";
      pull = "never";
      user = "1000:1000";
      volumes = [ "${dataDir}/ml-models:/models" ];
      environment = {
        KIST_ML_DEVICE = "cpu";
        KIST_ML_THREADS = "4";
        KIST_ML_CONCURRENCY = "1";
        TZ = config.time.timeZone;
      };
      autoStart = true;
      networks = [ "kist" ];
    };
  };

  # pre-create host dirs so podman doesn't create them root-owned
  systemd.tmpfiles.settings."10-kist" = {
    "${dataDir}".d = {
      user = "rutrum";
      group = "users";
      mode = "0755";
    };
    "${dataDir}/library".d = {
      user = "rutrum";
      group = "users";
      mode = "0775";
    };
    "${dataDir}/db".d = {
      user = "rutrum";
      group = "users";
      mode = "0755";
    };
    "${dataDir}/ml-models".d = {
      user = "rutrum";
      group = "users";
      mode = "0755";
    };
  };
}
