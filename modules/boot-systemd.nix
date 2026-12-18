# Standard systemd-boot configuration. Each host picks its own kernel with
# boot.kernelPackages.
{...}: {
  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };
}
