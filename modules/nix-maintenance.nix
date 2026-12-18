# Automatic Nix garbage collection and store optimization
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

  config.nix = {
    optimise = {
      automatic = config.my.nixMaintenance.optimise;
      dates = ["03:45"];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };
}
