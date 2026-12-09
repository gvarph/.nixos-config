{pkgs, ...}: let
  # nixpkgs ships flask-wtf 1.3.0 (needs wtforms >= 3.3) with wtforms 3.2.1, so it's marked broken.
  # Pin 1.2.2 until wtforms is bumped.
  python = pkgs.python3.override {
    packageOverrides = _: super: {
      flask-wtf = super.flask-wtf.overridePythonAttrs (old: rec {
        version = "1.2.2";
        src = pkgs.fetchPypi {
          pname = "flask_wtf";
          inherit version;
          hash = "sha256-edLuHkNs9XC8y32RZTP6GHV6LxjCkKzP+rG5oLaEZms=";
        };
        meta = old.meta // {broken = false;};
      });
    };
  };
  # Hermes can add arbitrary URLs, so fetches must not reach the LAN.
  privateNets = ["10.0.0.0/8" "172.16.0.0/12" "192.168.0.0/16" "100.64.0.0/10" "169.254.0.0/16" "fc00::/7" "fe80::/10"];
in {
  # Page-change monitor; UI at changedetection.gvarph.com behind oauth2-proxy,
  # Hermes uses its built-in MCP server on loopback (modules/hermes/mcp.nix).
  services.changedetection-io = {
    enable = true;
    package = pkgs.changedetection-io.override {python3Packages = python.pkgs;};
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
