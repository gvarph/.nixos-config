{pkgs, ...}: {
  environment.systemPackages = [pkgs.openssh];

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PubkeyAuthentication = true;
      X11Forwarding = false;
    };
  };

  #services.fail2ban.enable = true;
}
