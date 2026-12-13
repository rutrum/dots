{
  pkgs,
  config,
  lib,
  ...
}:
{
  config = {
    services.homepage-dashboard = {
      enable = true;
      listenPort = 8181;
      allowedHosts = "localhost:8181,127.0.0.1:8181,rum.internal,internal.rutrum.net";
      openFirewall = false; # handled by caddy

      settings = {
        title = "Selfhosted";
        language = "en";
        theme = "dark";
      };

      services = [
        {
          Networking = [
            {
              Router = {
                icon = "asus";
                href = "http://192.168.50.1";
                description = "Home router";
              };
            }
            {
              "AdGuard Home" = {
                icon = "adguard-home";
                href = "https://adguard.internal.rutrum.net";
                description = "Local DNS and ad blocker";
              };
            }
          ];
        }
        {
          Monitoring = [
            {
              Grafana = {
                icon = "grafana";
                href = "https://grafana.internal.rutrum.net";
                description = "Data visualization";
              };
            }
            {
              Prometheus = {
                icon = "prometheus";
                href = "https://prometheus.internal.rutrum.net";
                description = "Metrics database";
              };
            }
            {
              Alertmanager = {
                icon = "alertmanager";
                href = "https://alertmanager.internal.rutrum.net";
                description = "Alert routing";
              };
            }
            {
              ntfy = {
                icon = "ntfy";
                href = "https://ntfy.internal.rutrum.net";
                description = "Notifications";
              };
            }
            {
              "Home Assistant" = {
                icon = "home-assistant";
                href = "https://hass.internal.rutrum.net";
                description = "Home automation";
              };
            }
          ];
        }
        {
          Misc = [
            {
              Doorbell = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/reolink.webp";
                href = "http://192.168.50.100";
                description = "Front doorbell camera";
              };
            }
            {
              Octoprint = {
                icon = "octoprint";
                href = "http://192.168.50.2:5000";
                description = "3D printing";
              };
            }
            {
              "WeatherStar 4000+" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/weatherstar-4000-plus.webp";
                href = "https://weatherstar.internal.rutrum.net";
                description = "Retro 90s Weather Channel";
              };
            }
            {
              Forgejo = {
                icon = "forgejo";
                href = "https://forgejo.internal.rutrum.net";
                description = "Git forge";
              };
            }
            {
              "Pocket ID" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/pocket-id.webp";
                href = "https://pocket-id.internal.rutrum.net";
                description = "OIDC / passkey sign-in";
              };
            }
          ];
        }
        {
          Downloads = [
            {
              Sonarr = {
                icon = "sonarr";
                href = "https://sonarr.internal.rutrum.net";
                description = "TV fetcher";
              };
            }
            {
              Radarr = {
                icon = "radarr";
                href = "https://radarr.internal.rutrum.net";
                description = "Movie fetcher";
              };
            }
            {
              Prowlarr = {
                icon = "prowlarr";
                href = "https://prowlarr.internal.rutrum.net";
                description = "Indexer";
              };
            }
            {
              Lidarr = {
                icon = "lidarr";
                href = "https://lidarr.internal.rutrum.net";
                description = "Music fetcher";
              };
            }
            {
              qBittorrent = {
                icon = "qbittorrent";
                href = "https://qbittorrent.internal.rutrum.net";
                description = "Torrent client";
              };
            }
            {
              ErsatzTV = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons/svg/ersatztv.svg";
                href = "https://ersatztv.internal.rutrum.net";
                description = "Stream TV channels";
              };
            }
          ];
        }
        {
          AI = [
            {
              "LocalAI (rumnas)" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/localai.webp";
                href = "https://local-ai.internal.rutrum.net";
                description = "Local LLM inference server";
              };
            }
            {
              "LocalAI (rumtower)" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/localai.webp";
                href = "http://rumtower.local-ai.rum.internal";
                description = "Local LLM inference server (RTX 4070)";
              };
            }
            {
              "Hermes AI" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/hermes-agent.webp";
                href = "https://hermes.internal.rutrum.net";
                description = "Local AI agent";
              };
            }
            {
              "Hermes WebUI" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/hermes-agent.webp";
                href = "https://hermes-webui.internal.rutrum.net";
                description = "Web chat UI for the Hermes agent";
              };
            }
            {
              LiteLLM = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/litellm.webp";
                href = "https://litellm.internal.rutrum.net/ui";
                description = "AI gateway";
              };
            }
          ];
        }
        {
          Libraries = [
            {
              Vikunja = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/vikunja.webp";
                href = "https://vikunja.internal.rutrum.net";
                description = "Task manager";
              };
            }
            {
              Immich = {
                icon = "immich";
                href = "https://immich.internal.rutrum.net";
                description = "Photo gallery";
              };
            }
            {
              Pipances = {
                icon = "pipances";
                href = "https://pipances.internal.rutrum.net";
                description = "Photo gallery";
              };
            }
            {
              "Calibre Web" = {
                icon = "calibre-web";
                href = "https://calibre-web.internal.rutrum.net";
                description = "Book browser";
              };
            }
            {
              RomM = {
                icon = "romm";
                href = "https://romm.internal.rutrum.net";
                description = "Game manager";
              };
            }
            {
              Grimmory = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/grimmory.webp";
                href = "https://grimmory.internal.rutrum.net";
                description = "Book library and reader";
              };
            }
            {
              "Zotero Sync (altero)" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/zotero.webp";
                href = "https://altero.internal.rutrum.net/app/";
                description = "Academic paper library sync";
              };
            }
            {
              Jellyfin = {
                icon = "jellyfin";
                href = "https://jellyfin.internal.rutrum.net";
                description = "Home media server";
              };
            }
            {
              Paperless = {
                icon = "paperless-ngx";
                href = "https://paperless.internal.rutrum.net";
                description = "Document organization";
              };
            }
            {
              NocoDB = {
                icon = "nocodb";
                href = "https://nocodb.internal.rutrum.net";
                description = "No code database";
              };
            }
            {
              Mealie = {
                icon = "mealie";
                href = "https://mealie.internal.rutrum.net";
                description = "Recipe manager";
              };
            }
            {
              FreshRSS = {
                icon = "freshrss";
                href = "https://freshrss.internal.rutrum.net";
                description = "RSS feed aggregator";
              };
            }
            {
              LubeLogger = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/lubelogger.webp";
                href = "https://lubelogger.internal.rutrum.net";
                description = "Vehicle maintenance tracker";
              };
            }
            {
              "Joplin Server" = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/joplin.webp";
                href = "https://joplin.internal.rutrum.net";
                description = "Notes sync server";
              };
            }
          ];
        }
        {
          "Cloud Hosted" = [
            {
              Nextcloud = {
                icon = "nextcloud";
                href = "https://cloud.rutrum.net";
                description = "Cloud suite";
              };
            }
            {
              "Paradisus Docs" = {
                icon = "https://paradisus.day/paradisus-logo-128x128.png";
                href = "https://paradisus.day";
                description = "Minecraft server documentation";
              };
            }
            {
              "stringcase.org" = {
                href = "https://stringcase.org";
                description = "Multiword identifiers";
              };
            }
            {
              "rutrum.net" = {
                href = "https://rutrum.net";
                description = "Personal website";
              };
            }
          ];
        }
        {
          "Managed Services" = [
            {
              Vultr = {
                icon = "vultr";
                href = "https://my.vultr.com";
                description = "Cloud provider";
              };
            }
            {
              Namecheap = {
                icon = "namecheap";
                href = "https://www.namecheap.com/myaccount/login";
                description = "DNS registrar";
              };
            }
            {
              Porkbun = {
                icon = "porkbun";
                href = "https://porkbun.com/account/domainsSpeedy";
                description = "DNS registrar";
              };
            }
            {
              Tailscale = {
                icon = "tailscale";
                href = "https://login.tailscale.com/login";
                description = "Mesh VPN service";
              };
            }
            {
              Proton = {
                icon = "proton";
                href = "https://account.proton.me/login";
                description = "Email provider";
              };
            }
            {
              BorgBase = {
                href = "https://borgbase.com/login";
                description = "Encrypted cloud backup";
              };
            }
            {
              SimpleLogin = {
                icon = "simplelogin";
                href = "https://app.simplelogin.io/auth/login";
                description = "Email aliasing";
              };
            }
            {
              Mullvad = {
                icon = "mullvad";
                href = "https://mullvad.net/en/account/login";
                description = "VPN service";
              };
            }
            {
              BitWarden = {
                icon = "bitwarden";
                href = "https://bitwarden.com/";
                description = "Password manager";
              };
            }
            {
              OpenRouter = {
                icon = "https://cdn.jsdelivr.net/gh/selfhst/icons@main/webp/openrouter.webp";
                href = "https://openrouter.ai/";
                description = "Multi-model LLM API";
              };
            }
          ];
        }
      ];
    };
  };
}
