{
  inputs,
  pkgs,
  username,
  ...
}: {
  home.username = username;

  catppuccin.enable = true;
  catppuccin.autoEnable = true;
  programs.home-manager.enable = true;
  imports = [
    inputs.catppuccin.homeModules.catppuccin

    ./shell/fish.nix

    ./shell/starship.nix

    ./shell/eza.nix
    ./shell/bat.nix

    ./shell/aliases.nix

    ./programs/nvim
    ./programs/tmux
    ./programs/direnv
    ./programs/git
    ./programs/zoxide.nix
    ./programs/ssh.nix
    ./programs/vr-wake.nix

    ./programs/claude-code
    #./programs/herdr

    ./mcp
  ];

  programs.tealdeer = {
    enable = true;
    enableAutoUpdates = true;
  };

  programs.nh = {
    enable = true;
    flake = "/home/gvarph/.nixos-config/";
    # NixOS hosts clean up system-wide (modules/nix-maintenance.nix). The Mac
    # has no such job, so it keeps the per-user one.
    clean = {
      enable = pkgs.stdenv.hostPlatform.isDarwin;
      extraArgs = "--keep 5 --keep-since 30d";
    };
  };
  # nh 4.5's rom drops its build tree for raw logs inside tmux; hide tmux from it.
  home.shellAliases.nh = "env -u TMUX -u STY nh";

  home.packages = with pkgs; [
    alejandra
    fd
    ripgrep
    tokei
    fzf
    procs
    prettyping
    gzip
    unzip
    htop
    bottom
    btop
    fastfetch
    tree
    ffmpeg
    k9s
    dust

    (
      google-cloud-sdk.withExtraComponents
      (with pkgs.google-cloud-sdk.components; [
        gke-gcloud-auth-plugin
      ])
    )

    skaffold
    minikube
    # minikube bundles its own bin/kubectl, which conflicts with the
    # standalone kubectl package in buildEnv; prioritize the standalone one.
    (pkgs.lib.hiPrio kubectl)

    wget
    curl

    openssh

    git-crypt
    gdu
    grc

    github-cli

    coreutils

    #lm_sensors
    wakeonlan

    jdupes
  ];

  home.stateVersion = "23.11";
}
