{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  zfsCompatibleKernelPackages =
    lib.filterAttrs (
      name: kernelPackages:
        (builtins.match "linux_[0-9]+_[0-9]+" name)
        != null
        && (builtins.tryEval kernelPackages).success
        && (!kernelPackages.${config.boot.zfs.package.kernelModuleAttribute}.meta.broken)
    )
    pkgs.linuxKernel.packages;
  latestKernelPackage = lib.last (
    lib.sort (a: b: (lib.versionOlder a.kernel.version b.kernel.version)) (
      builtins.attrValues zfsCompatibleKernelPackages
    )
  );

  # TODO: drop the Linux 7.2 pin once ZFS supports a newer kernel.
  # nixpkgs removed 7.2 (EOL upstream, final release 7.2.15) while ZFS 2.4.4
  # still tops out at 7.2, so the rule above would fall back to the 6.18 LTS.
  # 7.2 gets no more fixes, so this is only a bridge until ZFS 2.4.5 (7.3 support,
  # openzfs/zfs#19838) reaches nixpkgs. Then the pin stops applying and a rebuild
  # prints a warning. Then delete: `pinnedKernelPackage`, `kernelNeedsPin`, the
  # warning below, and `nixpkgs-linux-7-2` in flake.nix; set boot.kernelPackages
  # to `latestKernelPackage` again.
  pinnedKernelPackage = inputs.nixpkgs-linux-7-2.legacyPackages.${pkgs.stdenv.hostPlatform.system}.linuxPackages_7_2;
  # False once our own nixpkgs has a ZFS-compatible kernel newer than the pin.
  kernelNeedsPin = lib.versionOlder latestKernelPackage.kernel.version pinnedKernelPackage.kernel.version;
in {
  warnings = lib.optional (!kernelNeedsPin) "nas1: nixpkgs now has ZFS-compatible Linux ${latestKernelPackage.kernel.version}; remove the Linux 7.2 pin (see the TODO in devices/nas1/default.nix and flake.nix).";

  # When a build runs the box out of memory, kill the build, not services or sessions.
  systemd.services.nix-daemon.serviceConfig.OOMScoreAdjust = 500;

  imports = [
    ./hardware-configuration.nix
    ./afterg3.nix
    ./disko
    ./nginx.nix
    ./crowdsec.nix
    ./crowdsec-web-ui.nix
    ./ddns.nix
    ./ntfy.nix
    ./navidrome.nix
    ./logs.nix
    ./metrics.nix
    ./grafana.nix
    ./db-exporters.nix
    ./podman.nix
    ./trek.nix
    ./hindsight.nix
    ./9router.nix
    ./hevy2garmin.nix
    ./audiobookshelf.nix
    ./paperless.nix
    ./sparkyfitness.nix
    ./karakeep.nix
    ./changedetection.nix
    ./jellyfin.nix
    ./immich.nix
    ./ble-scale-sync.nix
    ./music-assistant.nix
    ./arr.nix
    ./jellyseerr.nix
    ./shelfarr.nix
    ./zram.nix
    # ./dawarich.nix # migrated and tested 2026-09-28; kept off until wanted
    ./restic.nix
    ./nfs.nix

    ../../modules/hermes

    # Until the last compose stack has moved to podman (./podman.nix).
    ../../linux/features/docker.nix
    ../../modules/common.nix
    ../../modules/nix-maintenance.nix
    ../../modules/lan-cache.nix
    ../../modules/boot-systemd.nix
    #../../linux/features/kubernetes.nix
  ];

  boot.kernelPackages =
    if kernelNeedsPin
    then pinnedKernelPackage
    else latestKernelPackage;

  networking.hostName = "nas1";
  networking.networkmanager.enable = true;
  networking.hostId = "f531fbde"; # 8 hex characters, stable

  environment.systemPackages = with pkgs; [
    smartmontools
    powertop
    lm_sensors
    intel-gpu-tools

    nvtop

    audible-rs # Audible library downloads, see overlays/audible-rs.nix
  ];

  powerManagement.powertop.enable = true;

  # WoL on the 2.5G NIC; runs after powertop, whose auto-tune turns WoL off.
  systemd.services.wake-on-lan = {
    wantedBy = ["multi-user.target"];
    after = ["powertop.service" "network.target"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.ethtool}/bin/ethtool -s enp129s0 wol g";
    };
  };
  boot.supportedFilesystems = ["zfs"];

  nixpkgs.hostPlatform = "x86_64-linux";

  networking.firewall = {
    enable = true;
    allowPing = true;
    allowedTCPPorts = [
      80 # HTTP (general device APIs / fallback)
      443 # HTTPS (general device APIs / fallback)

      1400 # Sonos control API
      8008 # Chromecast HTTP control
      8009 # Chromecast HTTPS/control

      # Music Assistant's own ports come from its module (openFirewall) and
      # music-assistant.nix. slskd's peer port now arrives through its VPN.
    ];
    allowedUDPPorts = [
      5353 # mDNS (multicast discovery for Chromecast, AirPlay, some Sonos features)
      1900 # SSDP/UPnP (Sonos discovery)
    ];
  };

  services.xserver.videoDrivers = ["modesetting"];

  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      # Required for modern Intel GPUs (Xe iGPU and ARC)
      intel-media-driver # VA-API (iHD) userspace
      vpl-gpu-rt # oneVPL (QSV) runtime

      # Optional (compute / tooling):
      intel-compute-runtime # OpenCL (NEO) + Level Zero for Arc/Xe
      # NOTE: 'intel-ocl' also exists as a legacy package; not recommended for Arc/Xe.
      # libvdpau-va-gl       # Only if you must run VDPAU-only apps
      intel-vaapi-driver
      libva
      libva-utils
    ];
  };

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD"; # Prefer the modern iHD backend
  };

  # May help if FFmpeg/VAAPI/QSV init fails (esp. on Arc with i915):
  hardware.enableRedistributableFirmware = true;

  # Arrow Lake-S iGPU (8086:7d67). i915 supports it fine, but udev never
  # autoloads the module here, so nothing binds 00:02.0 and there is no
  # /dev/dri. Loading it explicitly (boot.kernelModules below) is the whole
  # fix. Do not force xe: it declines 7d67 as "not officially supported".
  boot.kernelParams = ["i915.enable_guc=3"];

  boot.initrd.supportedFilesystems = ["zfs"];

  # wireguard: qbittorrent's VPN container needs wg0 and can't modprobe itself.
  # i915: udev does not autoload it for the Arrow Lake iGPU (see above).
  boot.kernelModules = ["wireguard" "i915"];

  # The agenix identity (/home/gvarph/.ssh/id_ed25519) lives on the home
  # dataset. Mount it in the initrd so secrets — including the login password
  # hash — decrypt during boot-time activation; otherwise the account comes up
  # locked after a reboot (mutableUsers = false).
  fileSystems."/home".neededForBoot = true;

  age.secrets.cloudflare_dns_api_token.file = ../../secrets/cloudflare_dns_api_token.age;
  age.secrets.pocket-id_encryption_key.file = ../../secrets/pocket-id_encryption_key.age;
  age.secrets.oauth2-proxy_client_secret.file = ../../secrets/oauth2-proxy_client_secret.age;
  age.secrets.oauth2-proxy_cookie_secret.file = ../../secrets/oauth2-proxy_cookie_secret.age;
  # Read by the grafana MCP server, which runs as user gvarph (not a system
  # service), so it needs to be user-readable rather than the default root-only.
  age.secrets.grafana_mcp_token = {
    file = ../../secrets/grafana_mcp_token.age;
    owner = "gvarph";
  };
  # Read by the claude wrapper in home/mcp/home-assistant.nix, which runs as
  # user gvarph, so it needs to be user-readable rather than the default
  # root-only.
  age.secrets.ha_mcp_token = {
    file = ../../secrets/ha_mcp_token.age;
    owner = "gvarph";
  };
  # Read by the unifi MCP server (user gvarph) and unpoller (metrics.nix).
  age.secrets.unifi_mcp_password = {
    file = ../../secrets/unifi_mcp_password.age;
    owner = "gvarph";
    group = "unpoller-exporter";
    mode = "0440";
  };
  # Read by the personal-gmail MCP server, which runs as user gvarph.
  age.secrets."personal-gmail-oauth-keys" = {
    file = ../../secrets/personal-gmail-oauth-keys.age;
    owner = "gvarph";
  };

  hardware.bluetooth = {
    enable = true;
  };
}
