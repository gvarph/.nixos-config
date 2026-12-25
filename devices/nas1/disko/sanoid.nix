{pkgs, ...}: let
  snapshotPolicy = {
    autosnap = true;
    autoprune = true;
    hourly = 48;
    daily = 30;
    monthly = 12;
  };

  datasets = [
    # NVMe app data
    "rpool/flash"
    "rpool/flash/9router"
    "rpool/flash/arr"
    "rpool/flash/audiobookshelf"
    "rpool/flash/ble-scale-sync"
    "rpool/flash/changedetection"
    "rpool/flash/crowdsec-web-ui"
    "rpool/flash/immich"
    "rpool/flash/jellyfin"
    "rpool/flash/karakeep"
    "rpool/flash/music-assistant"
    "rpool/flash/navidrome"
    "rpool/flash/ntfy"
    "rpool/flash/paperless"
    "rpool/flash/pocket-id"
    "rpool/flash/shelfarr"
    "rpool/flash/sparkyfitness"
    "rpool/flash/dawarich"
    "rpool/flash/grafana"
    "rpool/flash/trek"
    "rpool/flash/hevy2garmin"
    "rpool/flash/hermes"
    "rpool/flash/hindsight"

    # HDD datasets
    "tank/immich"
    "tank/storage"
    "tank/paperless"
    "tank/media"
    "tank/ha-backups"
  ];
in {
  services.sanoid = {
    enable = true;

    datasets =
      builtins.listToAttrs (map (name: {
          inherit name;
          value = snapshotPolicy;
        })
        datasets)
      // {
        # syncoid replication target: syncoid delivers the snapshots, sanoid
        # only expires them. Without this they accumulate forever.
        "tank/snapshots/flash" =
          snapshotPolicy
          // {
            autosnap = false;
            recursive = true;
          };
      };
  };

  # Off-machine copies of the irreplaceable datasets go to a Hetzner
  # Storage Box via restic (see ../restic.nix). TODO: buddy-NAS
  # replication with a friend's NAS as a second off-site leg.
  services.syncoid = {
    enable = true;

    commands = {
      "backup-flash" = {
        source = "rpool/flash";
        target = "tank/snapshots/flash";
        recursive = true;
        sendOptions = "Pb";
        recvOptions = "u";
        # Log and metrics stores: disposable, and not in the sanoid list above either.
        # @restic comes and goes under one name, which breaks incremental sends.
        extraArgs = ["--exclude-datasets=victoria(logs|metrics)" "--exclude-snaps=^restic$"];
      };
    };
  };
}
