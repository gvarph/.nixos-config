{
  lib,
  pkgs,
  inputs,
  config,
  username,
  ...
}: {
  nixpkgs.config.allowUnfree = true;

  # We use Homebrew to install impure software only (Mac Apps)
  homebrew.enable = true;

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.users.${username}.imports = [../../home];

  users.users.${username} = {
    description = "Filip Krul";
    shell = pkgs.fish;
    home = "/Users/${username}";
    openssh.authorizedKeys.keys = [
    ];
  };
  nix.settings.experimental-features = ["nix-command" "flakes"];

  environment.systemPackages = [
    pkgs.fish
  ];

  nix.enable = false;
  system.primaryUser = "gvarph";

  programs.fish.enable = true;

  system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;

  system.stateVersion = 5;

  nixpkgs.hostPlatform = "aarch64-darwin";
}
