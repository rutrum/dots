{ config, lib, ... }: {
  # openFirewall removed: Caddy-only, reached via paperless.rum.internal

  # NOTE: the PAPERLESS_AI_* settings below are 3.x-only and are ignored while
  # paperless-ngx is pinned to 2.x (see ./pins.nix).
  #
  # 26.11's paperless module references package.tiktokenCacheDir (a 3.x attr the
  # pinned 2.20.15 lacks) whenever PAPERLESS_AI_ENABLED is on, which breaks eval.
  # It's false here so the pin stays: on 2.x this flag is unread, so runtime
  # behavior is unchanged. TODO: set PAPERLESS_AI_ENABLED = true when the 3.x
  # migration lands and the pin is removed.
  services.paperless = {
    enable = true;
    address = "0.0.0.0";
    port = 8000;
    dataDir = "/mnt/raid/services/paperless";
    settings = {
      PAPERLESS_OCR_USER_ARGS = ''{"invalidate_digital_signatures": true}'';

      # --- AI / RAG semantic search via LocalAI ---
      # LocalAI (localai.rum.internal:8089) serves both an OpenAI-compatible
      # chat/LLM channel and embeddings channel from the same /v1 base URL.
      PAPERLESS_AI_ENABLED = false; # flip to true when paperless-ngx 3.x lands (see NOTE above)
      PAPERLESS_AI_LLM_BACKEND = "openai-like";
      PAPERLESS_AI_LLM_ENDPOINT = "http://local-ai.rum.internal/v1";
      PAPERLESS_AI_LLM_API_KEY = "local-ai-dummy-key"; # LocalAI ignores this
      PAPERLESS_AI_LLM_MODEL = "gemma-4-12b-it-qat-q4_0"; # existing LLM for RAG answers
      # Embeddings for semantic search
      PAPERLESS_AI_LLM_EMBEDDING_BACKEND = "openai-like";
      PAPERLESS_AI_LLM_EMBEDDING_MODEL = "nemotron-3-embed-1b-q4";
      PAPERLESS_AI_LLM_EMBEDDING_ENDPOINT = "http://local-ai.rum.internal/v1";
    };
  };

  # 26.11's module pre-start runs `document_index reindex --if-needed` (a
  # 3.x-only flag) on every paperless-scheduler start. On the pinned 2.20.15
  # that aborts the unit, and paperless-web/consumer Requires it, so the whole
  # app stays down. Keep the migrate-on-version-change behavior, drop the 3.x
  # reindex. TODO: remove with the 3.x migration / pin removal (./pins.nix).
  systemd.services.paperless-scheduler.preStart = lib.mkForce ''
    versionFile="${config.services.paperless.dataDir}/src-version"
    version=$(cat "$versionFile" 2>/dev/null || echo 0)
    if [[ $version != ${config.services.paperless.package.version} ]]; then
      ${lib.getExe config.services.paperless.package} migrate
      echo ${config.services.paperless.package.version} > "$versionFile"
    fi
  '';
}
