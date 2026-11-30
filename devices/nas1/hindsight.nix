{
  config,
  pkgs,
  ...
}: {
  # Hindsight long-term memory server for Hermes (modules/hermes/hindsight.nix):
  # API on 127.0.0.1:8436, control-plane UI on 127.0.0.1:8437. Local embeddings
  # and reranker ship in the full image; fact extraction uses DeepSeek.
  age.secrets.hindsight_env.file = ../../secrets/hindsight_env.age;
  # A re-encrypted key keeps the same /run/agenix path, so restart on its content.
  systemd.services.hindsight.restartTriggers = [config.age.secrets.hindsight_env.file];

  virtualisation.quadlet = let
    inherit (config.virtualisation.quadlet) networks containers;
    guard = {
      After = ["zfs-mount.service"];
      # Never write state into rpool/root if the dataset is missing.
      ConditionPathIsMountPoint = "/flash/hindsight";
    };
  in {
    networks.hindsight = {};

    containers.hindsight-db = {
      autoStart = true;
      unitConfig = guard;
      containerConfig = {
        image = "docker.io/pgvector/pgvector:0.8.7-pg17";
        environments = {
          POSTGRES_DB = "hindsight";
          # Only reachable on the private hindsight network.
          POSTGRES_HOST_AUTH_METHOD = "trust";
        };
        networks = [networks.hindsight.ref];
        volumes = ["/flash/hindsight/db:/var/lib/postgresql/data:U"];
        shmSize = "256m";
        userns = "auto";
        noNewPrivileges = true;
        healthCmd = "pg_isready -U postgres -d hindsight";
        healthInterval = "10s";
        healthTimeout = "10s";
        healthStartPeriod = "30s";
        healthRetries = 5;
        notify = "healthy";
      };
      serviceConfig = {
        Restart = "always";
        # Podman won't create a bind-mount source, and tmpfiles refuses the
        # gvarph-owned /flash -> root-owned dataset path. :U then chowns it.
        ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p /flash/hindsight/db";
      };
    };

    containers.hindsight = {
      autoStart = true;
      unitConfig =
        guard
        // {
          Requires = [containers.hindsight-db.ref];
          After = guard.After ++ [containers.hindsight-db.ref];
        };
      containerConfig = {
        image = "ghcr.io/vectorize-io/hindsight:1.3.0";
        environments = {
          HINDSIGHT_API_DATABASE_URL = "postgresql://postgres@hindsight-db:5432/hindsight";
          HINDSIGHT_API_LLM_PROVIDER = "deepseek";
          HINDSIGHT_API_LLM_MODEL = "deepseek-flash"; # = DeepSeek-V4.1-Flash, as Hermes
          HINDSIGHT_API_LLM_BASE_URL = "https://api.deepseek.com";
          # The deepseek-flash alias thinks by default and Hindsight sends no toggle; reasoning
          # was ~70% of its output tokens. Structured JSON calls don't need it.
          HINDSIGHT_API_LLM_EXTRA_BODY = builtins.toJSON {thinking.type = "disabled";};
          # Default is the container hostname, which changes on every restart.
          HINDSIGHT_API_WORKER_ID = "hindsight";
        };
        environmentFiles = [config.age.secrets.hindsight_env.path];
        networks = [networks.hindsight.ref];
        publishPorts = ["127.0.0.1:8436:8888" "127.0.0.1:8437:9999"];
        shmSize = "1g";
        # Tasks can take up to 60 s to drain.
        stopTimeout = 75;
        userns = "auto";
        noNewPrivileges = true;
      };
      serviceConfig.Restart = "always";
    };
  };
}
