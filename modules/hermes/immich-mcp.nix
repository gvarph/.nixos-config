{
  config,
  lib,
  pkgs,
  ...
}: {
  # Read-only photo-location MCP for Hermes (overlays/immich-places-mcp), Streamable
  # HTTP on loopback. The Immich API key carries only asset.read, so it can't change anything.
  age.secrets.immich_mcp_api_key.file = ../../secrets/immich_mcp_api_key.age;

  systemd.services.immich-places-mcp = {
    description = "Immich photo-location MCP server, read-only (Streamable HTTP, loopback)";
    wantedBy = ["multi-user.target"];
    after = ["immich-server.service"];
    environment.IMMICH_API_KEY_FILE = "%d/api_key";
    serviceConfig = {
      ExecStart = lib.escapeShellArgs [
        (lib.getExe pkgs.immich-places-mcp)
        "--immich-url=http://127.0.0.1:2283"
        "--public-url=https://immich.gvarph.com"
        "--port=8438"
      ];
      LoadCredential = "api_key:${config.age.secrets.immich_mcp_api_key.path}";
      DynamicUser = true;
      Restart = "on-failure";
      RestartSec = 10;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      NoNewPrivileges = true;
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
    };
  };
}
