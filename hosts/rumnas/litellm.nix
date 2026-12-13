{
  config,
  lib,
  pkgs,
  ...
}:
{
  # LiteLLM — OpenAI-compatible LLM gateway/proxy.
  # Sits in front of local-ai (and optionally cloud providers) so consumers
  # (hermes, mealie, custom apps) can use one endpoint with routing, fallbacks
  # and spend tracking.
  services.litellm = {
    enable = true;
    host = "127.0.0.1"; # Caddy-only (firewall is locked down anyway)
    port = 4000;
    environmentFile = config.sops.templates."litellm/env".path;

    settings = {
      # Public model name -> backend. Clients request the model_name below.
      model_list = [
        {
          model_name = "gemma-4-12b-it-qat-q4_0";
          litellm_params = {
            model = "openai/gemma-4-12b-it-qat-q4_0";
            api_base = "http://local-ai.rum.internal:8089/v1";
            api_key = "local-ai-dummy-key"; # local-ai does not authenticate
          };
        }
        {
          # rumtower's RTX 4070 instance of Gemma 4 12B (128K single-slot
          # context, all-GPU, ~105 tok/s). Same weights as the fleet default
          # above, but pinned to the tower and *discoverable* (the rumtower/*
          # wildcard below is hidden). Ask for it by this full name to route
          # work to the 4070; the bare name still goes to rumnas.
          model_name = "rumtower/gemma-4-12b-it-qat-q4_0";
          litellm_params = {
            model = "openai/gemma-4-12b-it-qat-q4_0";
            api_base = "http://rumtower.local-ai.rum.internal/v1";
            api_key = "local-ai-dummy-key"; # local-ai does not authenticate
          };
        }
        {
          # PrismML Ternary-Bonsai 2.5 27B — a ternary (1.58-bit / Q2_0)
          # quantization of Qwen3.6-27B hybrid attention, served by rumtower's
          # LocalAI via the PrismML llama.cpp fork backend (stock llama.cpp has
          # no Q1_0/Q2_0 kernels). The `rumtower/*` wildcard below would route
          # this anyway, but a named, discoverable entry puts it in clients'
          # model pickers (e.g. Hermes `/model`). Select it as
          # "rumtower/ternary-bonsai-2.5-27b".
          model_name = "rumtower/ternary-bonsai-2.5-27b";
          litellm_params = {
            model = "openai/ternary-bonsai-2.5-27b";
            api_base = "http://rumtower.local-ai.rum.internal/v1";
            api_key = "local-ai-dummy-key"; # local-ai does not authenticate
          };
        }
        {
          # Everything the rumtower LocalAI serves. Ask for it as
          # "rumtower/<model>" (e.g. "rumtower/qwen3.5-9b-dflash"); LiteLLM
          # strips the "rumtower/" prefix before the upstream call, so a model
          # added in rumtower's WebUI works with no config change here.
          # LiteLLM sorts wildcards by specificity, so this wins over "*".
          model_name = "rumtower/*";
          litellm_params = {
            model = "openai/*";
            api_base = "http://rumtower.local-ai.rum.internal/v1";
            api_key = "local-ai-dummy-key"; # local-ai does not authenticate
          };
          model_info = {
            discoverable = false;
          };
        }
        {
          model_name = "openrouter/*";
          litellm_params = {
            model = "openrouter/*"; # enable them all
            api_key = "os.environ/OPENROUTER_API_KEY";
          };
          # Don't advertise the literal wildcard in /v1/models (clients' model
          # pickers see only the real entries). Requests by name still route.
          model_info = {
            discoverable = false;
          };
        }
        {
          # Catch-all: any model name not matched above (e.g. what pi's built-in
          # openrouter catalog sends) routes to OpenRouter as-is. Lets pi's full
          # built-in catalog work through the gateway. See docs/llm-stack.md.
          model_name = "*";
          litellm_params = {
            model = "openrouter/*";
            api_key = "os.environ/OPENROUTER_API_KEY";
          };
          model_info = {
            discoverable = false;
          };
        }
      ];

      general_settings = {
        # Required to authenticate /chat/completions against the proxy
        master_key = "os.environ/MASTER_KEY";

        # SystemOne/decisions models (e.g. kev-0.8b-vllm-cpp) are not chat
        # models, so they are not model_list entries. LiteLLM has no decisions
        # API, so proxy LocalAI's native endpoint through a pass-through route.
        # Clients POST http://litellm.rum.internal/v1/decisions with an
        # OpenAI-Decisions body (input + questions[]); systemone-shaped calls go
        # to /v1/systemone. See hosts/rumnas/local-ai.nix for the CPU vllm-cpp
        # backend that serves them.
        pass_through_endpoints = [
          {
            path = "/v1/decisions";
            target = "http://local-ai.rum.internal:8089/v1/decisions";
            include_subpath = true;
            methods = [ "POST" ];
          }
          {
            path = "/v1/systemone";
            target = "http://local-ai.rum.internal:8089/v1/systemone";
            include_subpath = true;
            methods = [ "POST" ];
          }
        ];
      };

      # Drop parameters the upstream provider doesn't support (e.g. pi sends
      # reasoning_effort, which local-ai's OpenAI-compatible API rejects).
      litellm_settings = {
        drop_params = true;

        # If rumtower is powered off (or its Gemma is unloaded for gaming),
        # fall back to the fleet default that rumnas always serves, so Hermes
        # degrades in speed rather than failing outright.
        fallbacks = [
          {
            "rumtower/gemma-4-12b-it-qat-q4_0" = [ "gemma-4-12b-it-qat-q4_0" ];
          }
        ];
      };

      # Langfuse tracing is deferred
      # When Langfuse is up, enable one of:
      #   legacy:  callbacks = ["langfuse"]  (env: LANGFUSE_PUBLIC_KEY/SECRET_KEY/HOST)
      #   otel v2: callbacks = ["otel"]      (env: OTEL_EXPORTER=otlp_http, OTEL_OTLP_ENDPOINT=...)
      # litellm_settings = {
      #   callbacks = ["langfuse"];
      # };
    };
  };

  # Subdomain: http://litellm.rum.internal (Caddy reverse proxy)
  services.caddyProxy.services.litellm.port = 4000;

  # Only secret values live here; there are no non-sensitive vars for the
  # LiteLLM service itself.
  sops.secrets."litellm/master-key" = {
    restartUnits = [ "litellm.service" ];
  };
  sops.secrets."litellm/openrouter-api-key" = {
    restartUnits = [ "litellm.service" ];
  };
  sops.templates."litellm/env" = {
    restartUnits = [ "litellm.service" ];
    content = ''
      MASTER_KEY=${config.sops.placeholder."litellm/master-key"}
      OPENROUTER_API_KEY=${config.sops.placeholder."litellm/openrouter-api-key"}
    '';
  };
}
