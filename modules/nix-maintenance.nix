# Automatic Nix cleanup and store optimization
{
  config,
  lib,
  ...
}: {
  options.my.nixMaintenance.optimise = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Run the nightly nix-optimise timer.";
  };

  config = {
    nix.optimise = {
      automatic = config.my.nixMaintenance.optimise;
      dates = ["03:45"];
    };

    # One weekly cleanup, as root: `nh clean all` drops old generations of
    # every profile (keeping the newest 5 and anything under 30 days), removes
    # stale `result` and direnv GC roots whoever owns them, then collects
    # garbage. It replaces nix.gc plus home-manager's per-user `nh clean user`,
    # which ran back to back: the user one could not remove root-owned roots,
    # and its second collection found nothing left to free.
    programs.nh.clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep 5 --keep-since 30d";
    };
  };
}
