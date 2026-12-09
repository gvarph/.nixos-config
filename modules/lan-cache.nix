# Peer-to-peer LAN binary cache. Every host serves its own /nix/store with
# harmonia and substitutes from the other hosts first, so a package that one
# machine already downloaded or built is fetched over the LAN instead of
# again from the internet (or rebuilt).
#
# Peers only have what their own systems use; anything missing falls through
# to cache.nixos.org and the other caches. An offline peer costs one connect-timeout
# and a warning, then Nix skips it for 60s.
{
  config,
  lib,
  ...
}: let
  port = 5000;
  lanSubnet = "10.0.1.0/24";

  # Public halves of the harmonia signing keys (privates: secrets/lan_cache_key_<host>.age).
  peers = {
    desktop = "desktop-lan-cache-1:RkJD86voNj6pfj8fJQJXZnaSqdByQel5/2Hef3+dZm8=";
    serv1 = "serv1-lan-cache-1:o+FBfGQ68L2+7nKQ0uROPh5axQUDe1TG4pXg6tCAq20=";
    nas1 = "nas1-lan-cache-1:6Ss9D6imK03mPwUBYv/0Ew9Szf3WWsw6v1UyHezSAX0=";
  };

  self = config.networking.hostName;
  others = lib.filterAttrs (name: _: name != self) peers;
in {
  age.secrets.lan_cache_key.file = ../secrets/lan_cache_key_${self}.age;

  services.harmonia.cache = {
    enable = true;
    signKeyPaths = [config.age.secrets.lan_cache_key.path];
    settings = {
      bind = "0.0.0.0:${toString port}";
      # Ahead of cache.nixos.org (40) and the cachix caches (41).
      priority = 30;
    };
  };

  # LAN only; the port stays closed to everything else (and to IPv6).
  networking.firewall.extraCommands = ''
    iptables -w -A nixos-fw -s ${lanSubnet} -p tcp --dport ${toString port} -j nixos-fw-accept
  '';

  nix.settings = {
    # One attempt per peer: an offline one fails fast instead of 5 retries per path.
    extra-substituters = map (name: "http://${name}:${toString port}?retry-attempts=1") (lib.attrNames others);
    extra-trusted-public-keys = lib.attrValues others;
    # A sleeping peer must not stall every update.
    connect-timeout = 2;
    fallback = true;
  };
}
