{
  config,
  lib,
  pkgs,
  ...
}: {
  # KARAKEEP_API_KEY: a Karakeep API key from the web UI (Settings -> API Keys).
  age.secrets.karakeep_mcp_env.file = ../../secrets/karakeep_mcp_env.age;

  # Karakeep's MCP is stdio-only; mcp-proxy serves it over HTTP on loopback.
  # Karakeep API keys can't be scoped, so read-only is the tools.include in mcp.nix.
  systemd.services.karakeep-mcp = {
    description = "Karakeep MCP server (Streamable HTTP via mcp-proxy, loopback)";
    wantedBy = ["multi-user.target"];
    after = ["karakeep-web.service"];
    serviceConfig = {
      ExecStart = let
        child = pkgs.writeShellScript "karakeep-mcp-child" ''
          exec env -i KARAKEEP_API_ADDR=http://127.0.0.1:3010 \
            KARAKEEP_API_KEY="$KARAKEEP_API_KEY" HOME="$HOME" ${lib.getExe pkgs.karakeep-mcp}
        '';
      in "${lib.getExe pkgs.mcp-proxy} --transport streamablehttp --host 127.0.0.1 --port 8439 --pass-environment ${child}";
      EnvironmentFile = config.age.secrets.karakeep_mcp_env.path;
      DynamicUser = true;
      RuntimeDirectory = "karakeep-mcp";
      Environment = "HOME=/run/karakeep-mcp";
      Restart = "on-failure";
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      NoNewPrivileges = true;
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
    };
    restartTriggers = [config.age.secrets.karakeep_mcp_env.file];
  };
}
