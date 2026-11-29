{
  config,
  lib,
  pkgs,
  ...
}: {
  # Read-only UniFi Network MCP for Hermes (wired up in mcp.nix), Streamable HTTP
  # on loopback. Same server and login as home/mcp/unifi.nix, but every write is off.
  users.users.unifi-mcp = {
    isSystemUser = true;
    group = "unifi-mcp";
  };
  users.groups.unifi-mcp = {};

  systemd.services.unifi-mcp = {
    description = "UniFi Network MCP server, read-only (Streamable HTTP, loopback)";
    wantedBy = ["multi-user.target"];
    after = ["network-online.target"];
    wants = ["network-online.target"];
    environment = {
      UV_PYTHON = lib.getExe pkgs.python313;
      UV_PYTHON_DOWNLOADS = "never";
      UV_CACHE_DIR = "/var/cache/unifi-mcp-uv";
      HOME = "/var/cache/unifi-mcp-uv";
      UNIFI_HOST = "10.0.1.1";
      UNIFI_USERNAME = "mcp";
      UNIFI_PASSWORD_FILE = "%d/password";
      # Self-signed cert (CN=unifi.local, expires 2027-08-30); re-pin on renewal.
      UNIFI_SSL_FINGERPRINT = "9B:62:13:9C:9E:FE:BD:FE:CD:E6:46:8B:7D:1D:A0:F9:3B:5B:A6:1A:58:18:BD:DD:6C:0D:EA:D7:69:0E:9D:EA";
      UNIFI_POLICY_CREATE = "false";
      UNIFI_POLICY_UPDATE = "false";
      UNIFI_POLICY_DELETE = "false";
      UNIFI_MCP_HTTP_ENABLED = "true";
      # The server only binds HTTP as PID 1 (containers) unless forced.
      UNIFI_MCP_HTTP_FORCE = "true";
      # Otherwise stdio runs too, and its EOF on /dev/null stops the server.
      UNIFI_MCP_STDIO_ENABLED = "false";
      UNIFI_MCP_HOST = "127.0.0.1";
      UNIFI_MCP_PORT = "8435";
    };
    serviceConfig = {
      ExecStart = "${pkgs.uv}/bin/uvx unifi-network-mcp==0.50.3";
      LoadCredential = "password:${config.age.secrets.unifi_mcp_password.path}";
      # Static user: with DynamicUser the cache sits behind root-only
      # /var/cache/private, and uvx can't exec the tool it installed there.
      User = "unifi-mcp";
      Group = "unifi-mcp";
      # Fresh name: the DynamicUser-era /var/cache/unifi-mcp is owned by nobody.
      CacheDirectory = "unifi-mcp-uv";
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
