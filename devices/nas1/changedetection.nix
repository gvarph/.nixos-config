{...}: let
  # Hermes can add arbitrary URLs, so fetches must not reach the LAN.
  privateNets = ["10.0.0.0/8" "172.16.0.0/12" "192.168.0.0/16" "100.64.0.0/10" "169.254.0.0/16" "fc00::/7" "fe80::/10"];
in {
  # Page-change monitor; UI at changedetection.gvarph.com behind oauth2-proxy,
  # Hermes uses its built-in MCP server on loopback (modules/hermes/mcp.nix).
  services.changedetection-io = {
    enable = true;
    port = 5080; # 5000 is the harmonia LAN cache
    baseURL = "https://changedetection.gvarph.com";
    behindProxy = true;
  };

  systemd.services.changedetection-io = {
    # State lives on rpool/flash/changedetection, mounted at the module's path by hand.
    after = ["zfs-mount.service"];
    unitConfig.ConditionPathIsMountPoint = "/var/lib/changedetection-io";
    serviceConfig = {
      IPAddressDeny = privateNets;
      # Loopback for nginx, Hermes and ntfy; the router for DNS.
      IPAddressAllow = ["localhost" "10.0.1.1"];
    };
  };
}
