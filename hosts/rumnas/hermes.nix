{
  config,
  lib,
  pkgs,
  flake,
  inputs,
  ...
}:
let
  hermes-base = inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  imports = [
    inputs.hermes-agent.nixosModules.default
    inputs.hermes-webui.nixosModules.default
  ];

  services.hermes-agent = {
    enable = true;
    package = hermes-base;

    # web-ddgs is the only keyless web-search provider we keep, but its
    # `ddgs` package is an optional extra the sealed nix venv does not
    # ship. Without it the provider fails to register and web_search /
    # web_extract silently vanish from the tool list.
    extraDependencyGroups = [ "ddgs" ];

    settings = {
      providers.litellm = {
        base_url = "http://litellm.rum.internal/v1";
        key_env = "LITELLM_API_KEY";
        # Pin Hermes to the RTX 4070 instance on rumtower (128K, all-GPU,
        # ~105 tok/s) rather than the fleet default that rumnas served.
        default_model = "rumtower/gemma-4-12b-it-qat-q4_0";
      };
      model = {
        provider = "custom:litellm";
        default = "rumtower/gemma-4-12b-it-qat-q4_0";
        context_length = 128000;
      };
      # The compression summariser defaults to the main model, but a stale
      # context_length hint would clamp compaction to the old window (Hermes
      # lowers the trigger to the aux window; see conversation_compression.py).
      # Keep this in step with model.context_length above.
      auxiliary.compression.context_length = 128000;
      terminal.backend = "local";
      # The webui resolves its tools via _get_platform_tools(cfg, "cli") -- the
      # GLOBAL toolsets key is decorative for that path. With no saved
      # platform_toolsets.cli, it falls back to the platform default composite
      # ("hermes-cli": the full core incl. delegation/clarify/vision), so the
      # real control point is platform_toolsets.cli. Explicit minimal set:
      # every toolset's JSON schema rides on every API call and the 12B model
      # pays for it in attention and prefill (measured 10,251 prompt tokens
      # for a trivial one-turn chat with the default set).
      platform_toolsets.cli = [
        "file"
        "terminal"
        "web"
        "memory"
        "session_search"
        "skills"
      ];
      # Legacy/global surface default (kanban opt-in reads this); keep in step
      # with the cli platform list.
      toolsets = [
        "file"
        "terminal"
        "web"
        "memory"
        "session_search"
        "skills"
      ];

      # --- Token budget (hermes-optimization-guide ch. 05) ---
      # Global toolset suppression; applied last, on every surface. `browser`
      # also removes `browser-use`. `delegation` is deliberately kept for
      # subagents.
      agent.disabled_toolsets = [
        "tts"
        "browser"
        "code_execution"
        "connections"
      ];

      # Cap what tools may dump into the context (defaults target 128K+ models).
      tool_output = {
        max_bytes = 25000;
        max_lines = 1000;
      };
      file_read_max_chars = 50000;
      web.extract_char_limit = 8000;

      # Keep the last few real instructions verbatim through compaction.
      compression.min_tail_user_messages = 3;

      # --- Skills (hermes-optimization-guide ch. 08) ---
      # Each enabled skill adds a ~19-token line to every call's index, whether
      # or not it is used (bodies load lazily). `hermes curator usage` shows
      # only add-mealie-recipe and hermes-agent had ever fired, so keep a small
      # stack-relevant set and disable the rest. The kept 19 are intentionally
      # absent from this list: add-mealie-recipe, hermes-agent,
      # local-ai-interaction, llama-cpp, serving-llms-vllm, messaging-gateways,
      # youtube-content, ocr-and-documents, pdf, openhue, systematic-debugging,
      # python-debugpy, hermes-agent-skill-authoring, github-repo-management,
      # github-pr-workflow, github-issues, arxiv, llm-wiki, obsidian.
      skills.disabled = [
        "airtable"
        "apple-notes"
        "apple-reminders"
        "architecture-diagram"
        "ascii-art"
        "ascii-video"
        "baoyu-infographic"
        "blocked-page-recovery"
        "blogwatcher"
        "box"
        "claude-code"
        "claude-design"
        "codebase-inspection"
        "codex"
        "comfyui"
        "competitor-news-monitor"
        "computer-use"
        "design-md"
        "document-to-action-items"
        "docx"
        "dogfood"
        "email-inbox-triage"
        "evaluating-llms-harness"
        "excalidraw"
        "findmy"
        "gif-search"
        "github"
        "github-auth"
        "github-code-review"
        "google-workspace"
        "grounded-citations"
        "himalaya"
        "huggingface-hub"
        "humanizer"
        "imessage"
        "inspecting-hermes-desktop-dom"
        "manim-video"
        "maps"
        "meeting-action-items"
        "nano-pdf"
        "node-inspect-debugger"
        "notion"
        "opencode"
        "p5js"
        "plan"
        "polymarket"
        "popular-web-designs"
        "powerpoint"
        "pretext"
        "product-price-monitor"
        "requesting-code-review"
        "research-paper-writing"
        "simplify-code"
        "sketch"
        "songsee"
        "songwriting-and-ai-music"
        "spike"
        "teams-meeting-pipeline"
        "test-driven-development"
        "touchdesigner-mcp"
        "weekly-review-planning"
        "weights-and-biases"
        "xlsx"
        "xurl"
      ];

      # Plugin deny-list (declarative replacement for the webui disable button,
      # which can't work on the nix package: the PM dependency resolver wants
      # the source tree's uv.lock, which a built-wheel install doesn't ship).
      # plugins.disabled wins over plugins.enabled AND over bundled auto-load.
      # Kept: web-ddgs (the only keyless web-search provider), the dashboard
      # auth providers (basic/drain/nous/self-hosted -- do not disable), and
      # the default delegation strategy. ntfy is disabled for now but wanted
      # later for daily reminders (see eva wiki) -- remove from this list then.
      plugins.disabled = [
        # Cloud browser backends (browser toolset is disabled anyway)
        "browser-browser-use"
        "browser-browserbase"
        "browser-firecrawl"
        # Image-generation cloud backends
        "deepinfra"
        "fal"
        "krea"
        "meta-ai-image-gen"
        "openai"
        "openai-codex"
        "openrouter"
        "xai"
        # Messaging platform adapters (webui-only agent; remove ntfy when the
        # daily-reminder plan lands)
        "a2a-platform"
        "bluebubbles-platform"
        "buzz-platform"
        "dingtalk-platform"
        "discord-platform"
        "email-platform"
        "feishu-platform"
        "google_chat-platform"
        "irc-platform"
        "line-platform"
        "matrix-platform"
        "mattermost-platform"
        "ntfy-platform"
        "photon-platform"
        "qqbot-platform"
        "raft-platform"
        "signal-platform"
        "simplex-platform"
        "slack-platform"
        "sms-platform"
        "teams-platform"
        "telegram-platform"
        "wecom-platform"
        "weixin-platform"
        "whatsapp-platform"
        "whatsapp_cloud-platform"
        "yuanbao-platform"
        # Web-search providers other than web-ddgs (video-gen backends share
        # their names with the image-gen entries above)
        "web-brave-free"
        "web-exa"
        "web-firecrawl"
        "web-keenable"
        "web-openai-native"
        "web-parallel"
        "web-perplexity"
        "web-searxng"
        "web-tavily"
        "web-xai"
      ];

      gateway.api_server = {
        enabled = true;
        host = "127.0.0.1";
        port = 8642;
      };

      # Vikunja MCP server removed: its tools rode along on every API call
      # (the "(unknown)" bucket in hermes prompt-size) and the gateway polled
      # it every ~30-60s. Re-add via settings.mcp_servers if task management
      # comes back. The VIKUNJA_MCP_TOKEN entry in secrets/hermes-env can be
      # dropped by the user at leisure.
    };

    environmentFiles = [ config.sops.secrets."hermes/env".path ];

    # The agent's PATH is built by the module and never includes the system
    # profile, so systemPackages alone wouldn't reach it. The hermes wrapper
    # already puts rg, node/npm, git, ssh and ffmpeg on the runtime PATH; the
    # module supplies coreutils, find, grep, sed, git and systemd. These fill in
    # the rest of the everyday CLI set.
    extraPackages = [
      pkgs.uv
      pkgs.jq
      pkgs.curl
      pkgs.gawk
      pkgs.diffutils
      pkgs.file
      pkgs.gnutar
      pkgs.gzip
      pkgs.unzip
      pkgs.procps
      pkgs.duckdb
      flake.packages.${pkgs.stdenv.hostPlatform.system}.vja
    ];

    addToSystemPackages = true;
  };

  sops.secrets."hermes/env" = {
    owner = "hermes";
    restartUnits = [ "hermes-agent.service" ];
  };

  # Browser UI for the same agent. Runs as the hermes user so it can read the
  # agent's HERMES_HOME (/var/lib/hermes/.hermes) and reuse its venv/state.
  services.hermes-webui = {
    enable = true;
    user = "hermes";
    group = "hermes";
    host = "127.0.0.1";
    port = 8787;
    hermesHome = "${config.services.hermes-agent.stateDir}/.hermes";
    agent = {
      # hermes-agent exposes passthru.hermesVenv (-> HERMES_WEBUI_PYTHON) but
      # not passthru.hermesAgentDir, so point the WebUI at the agent source tree.
      package = hermes-base;
      dir = "${hermes-base}/share/hermes-agent";
    };
  };

  # Hermes' model is single-user: HERMES_HOME belongs to whoever runs *and*
  # edits the agent, and skill files/dirs it writes are umask-derived (0666/0777
  # & ~umask) — the agent's own unit already sets UMask=0007 for exactly that
  # reason. The WebUI module hardcodes UMask=0077 instead, so anything it
  # created in HERMES_HOME came out drwx--S--- / -rw------- and blocked the rest
  # of the hermes group. Align it with the agent. (Hermes' mkstemp-based atomic
  # writes stay 0600 by design — secret-safety in utils._atomic_write — but those
  # are internal bookkeeping files nobody edits, not skills.)
  systemd.services.hermes-webui.serviceConfig.UMask = lib.mkForce "0007";
  systemd.services.hermes-dashboard.serviceConfig.UMask = lib.mkForce "0007";

  systemd.services.hermes-dashboard = {
    description = "Hermes Agent Web Dashboard";
    after = [
      "hermes-agent.service"
      "network.target"
    ];
    wants = [ "hermes-agent.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "simple";
      User = "hermes";
      ExecStart = "${lib.getExe config.services.hermes-agent.package} dashboard --port 9119";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
