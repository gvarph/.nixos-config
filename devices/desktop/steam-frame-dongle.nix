# Steam Frame wireless adapter (USB 28de:2432, driver rtw89_8852cu).
#
# Plugged in but not connected to the headset, it made the whole desktop
# stutter: rtw89 idles on a 2.4 GHz channel although that band is disabled for
# this adapter, and mac80211 printed a kernel stack trace for each frame
# received there (28,700 in one afternoon). Fixed upstream for Linux 7.5; until
# then the two commits are applied to a separately built copy of the driver.
{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.boot.kernelPackages) kernel kernelModuleMakeFlags;

  upstreamFix = commit: hash:
    pkgs.fetchpatch {
      url = "https://github.com/torvalds/linux/commit/${commit}.patch";
      relative = "drivers/net/wireless/realtek/rtw89";
      inherit hash;
    };

  # Only this driver is rebuilt, so the kernel still comes from the cache.
  rtw89-patched = kernel.stdenv.mkDerivation {
    pname = "rtw89-patched";
    inherit (kernel) version;

    dontUnpack = true;
    prePatch = ''
      cp -r ${kernel.src}/drivers/net/wireless/realtek/rtw89 rtw89
      chmod -R u+w rtw89
      cd rtw89
    '';
    patches = [
      (upstreamFix "a6f038c9753d5157ca38228c7351903b27d471db" "sha256-hbu4O3Fk5AncATwGmVrxHJW35eUNjLq3mX78NYi+D/M=")
      (upstreamFix "6c0f828b904de5a107084b5d38abc6bda7f8fcc5" "sha256-ZCuI/JfHhkkVm9oukxIgfUFeSGKLjFWdwQVv18dO4LE=")
    ];

    nativeBuildInputs = kernel.moduleBuildDependencies;
    hardeningDisable = ["pic" "format"];
    enableParallelBuilding = true;
    makeFlags =
      kernelModuleMakeFlags
      ++ [
        "-C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
        "M=$(PWD)"
        "INSTALL_MOD_PATH=$(out)"
        # depmod prefers updates/ over the kernel's own copy.
        "INSTALL_MOD_DIR=updates"
      ];
    buildFlags = ["modules"];
    installTargets = ["modules_install"];
  };
in {
  boot.extraModulePackages = lib.optional (lib.versionOlder kernel.version "7.5") rtw89-patched;

  # Power saving makes the link to the headset drop and stutter.
  boot.extraModprobeConfig = ''
    options rtw89_core disable_ps_mode=Y
  '';
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="28de", ATTR{idProduct}=="2432", TEST=="power/control", ATTR{power/control}="on"
  '';

  # A new random MAC per scan takes the interface down and up each time, which
  # re-initialises the adapter and blocks all network configuration meanwhile.
  networking.networkmanager.settings = {
    device-steam-frame = {
      match-device = "driver:rtw89_8852cu";
      "wifi.scan-rand-mac-address" = false;
    };
    connection-steam-frame = {
      match-device = "driver:rtw89_8852cu";
      "wifi.cloned-mac-address" = "permanent";
      "wifi.powersave" = 2;
    };
  };
}
