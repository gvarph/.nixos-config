{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.services.hermes-agent;
  python = pkgs.python3.withPackages (ps: [ps.mcp]);
in {
  # Lets Hermes manage its own webhook routes (webhook-mcp/server.py) without the
  # full CLI. Runs as hermes because it writes $HERMES_HOME/webhook_subscriptions.json.
  systemd.services.hermes-webhook-mcp = {
    description = "Hermes webhook-subscription MCP server (Streamable HTTP, loopback)";
    wantedBy = ["multi-user.target"];
    after = ["zfs-mount.service"];
    unitConfig.ConditionPathIsMountPoint = cfg.stateDir;
    environment = {
      HERMES_BIN = lib.getExe' cfg.package "hermes";
      HERMES_HOME = "${cfg.stateDir}/.hermes";
      HOME = cfg.stateDir;
      PORT = "8440";
    };
    serviceConfig = {
      ExecStart = "${python}/bin/python ${./webhook-mcp/server.py}";
      User = "hermes";
      Group = "hermes";
      Restart = "on-failure";
      RestartSec = 10;
      ProtectSystem = "strict";
      ReadWritePaths = ["${cfg.stateDir}/.hermes"];
      ProtectHome = true;
      PrivateTmp = true;
      NoNewPrivileges = true;
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
    };
  };
}
