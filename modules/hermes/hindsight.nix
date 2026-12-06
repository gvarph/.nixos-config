{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.hermes-agent;
  # Hindsight memory provider plugin, pinned to the commit Hermes's catalog lists
  # (plugin-catalog/hindsight.yaml, v1.2.4).
  plugin =
    pkgs.runCommand "hindsight" {
      src = pkgs.fetchFromGitHub {
        owner = "vectorize-io";
        repo = "hindsight";
        rev = "f14cc1eb5624b0374cb4d82768eb2e0b9c21ae24";
        sparseCheckout = ["hindsight-integrations/hermes"];
        hash = "sha256-3v9R5b9vLxRFOcfQbqU6e3teMoshwtc8i5hXaU5mTlg=";
      };
    } ''
      cp -r --no-preserve=mode $src/hindsight-integrations/hermes $out
      rm -rf $out/tests $out/docs
    '';
  # Only the HTTP client: local_external needs no hindsight-embed daemon. Its
  # deps (aiohttp, pydantic, ...) are already in the Hermes venv.
  hindsightClient = cfg.package.python.pkgs.buildPythonPackage rec {
    pname = "hindsight_client";
    version = "1.3.0";
    format = "wheel";
    src = pkgs.fetchurl {
      url = "https://files.pythonhosted.org/packages/99/1b/9aeea8e31c7201723ecf59ebf21d97c7d2a56bf6ca94b2f6d6d00f5bbbc3/${pname}-${version}-py3-none-any.whl";
      sha256 = "3d809506e274e38ecd5f16ec351399bb181c6c637bbf73769048c8c7727f7665";
    };
    dontCheckRuntimeDeps = true;
  };
  hindsightConfig = pkgs.writeText "hindsight-config.json" (builtins.toJSON {
    mode = "local_external";
    api_url = "http://127.0.0.1:8436"; # devices/nas1/hindsight.nix
    bank_id = "hermes";
    # Recall returns the least-bad memories even when none is relevant; a floor
    # drops those. Kept low so real recalls survive; raise if junk still shows.
    recall_min_scores = {reranker = 0.15;};
  });
in {
  # Long-term memory through the self-hosted Hindsight server.
  services.hermes-agent = {
    extraPythonPackages = [hindsightClient];
    settings.memory = {
      provider = "hindsight";
      # Built-in MEMORY.md / USER.md caps (defaults 2200 / 1375); full files reject new facts.
      memory_char_limit = 3000;
      user_char_limit = 1800;
    };
  };
  # Memory providers are found by folder name, and extraPlugins links them as
  # nix-managed-<name>, so link it as plugins/hindsight like `hermes plugins install`.
  # The plugin reads $HERMES_HOME/hindsight/config.json only.
  systemd.tmpfiles.rules = [
    "d ${cfg.stateDir}/.hermes/hindsight 0750 hermes hermes -"
    "L+ ${cfg.stateDir}/.hermes/hindsight/config.json - - - - ${hindsightConfig}"
    "L+ ${cfg.stateDir}/.hermes/plugins/hindsight - - - - ${plugin}"
  ];
  systemd.services = lib.genAttrs ["hermes-agent" "hermes-backend"] (_: {
    wants = ["hindsight.service"];
    after = ["hindsight.service"];
    restartTriggers = [hindsightConfig plugin];
  });
}
