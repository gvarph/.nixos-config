# Hibernation, resuming from either a swapfile or a LUKS swap partition.
# Importing this module turns it on. Set exactly one of:
#
# my.hibernation.swapfile = { sizeGiB; resumeDevice; resumeOffset ? null; path ? "/var/lib/swapfile"; }
#   resumeDevice: the filesystem holding the swapfile (by-uuid of the fs, or the
#     /dev/mapper device when root is LUKS).
#   resumeOffset: first physical_offset from `sudo filefrag -v <path>`. Only known
#     after the swapfile exists, so the first deploy goes without it (swap works,
#     resume doesn't); the offset changes if the file is recreated.
#
# my.hibernation.luksPartitionUuid = "<uuid of the crypto_LUKS partition>";
#   Unlocked in the initrd (TPM2 if enrolled, else passphrase) so systemd can
#   resume from it before root is mounted. Enroll the TPM once with
#   `sudo systemd-cryptenroll --tpm2-device=auto /dev/disk/by-uuid/<uuid>`.
{
  config,
  lib,
  ...
}: let
  inherit (config.my.hibernation) swapfile luksPartitionUuid;
  name = "luks-${toString luksPartitionUuid}";
  mapped = "/dev/mapper/${name}";
in {
  options.my.hibernation = {
    swapfile = lib.mkOption {
      default = null;
      type = lib.types.nullOr (lib.types.submodule {
        options = {
          sizeGiB = lib.mkOption {type = lib.types.ints.positive;};
          resumeDevice = lib.mkOption {type = lib.types.str;};
          resumeOffset = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
          };
          path = lib.mkOption {
            type = lib.types.str;
            default = "/var/lib/swapfile";
          };
        };
      });
    };
    luksPartitionUuid = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = (swapfile == null) != (luksPartitionUuid == null);
          message = "my.hibernation: set exactly one of swapfile and luksPartitionUuid.";
        }
      ];
    }
    (lib.mkIf (swapfile != null) {
      swapDevices = [
        {
          device = swapfile.path;
          size = swapfile.sizeGiB * 1024;
        }
      ];
      boot.resumeDevice = swapfile.resumeDevice;
      boot.kernelParams = lib.optional (swapfile.resumeOffset != null) "resume_offset=${toString swapfile.resumeOffset}";
    })
    (lib.mkIf (luksPartitionUuid != null) {
      boot.initrd.luks.devices.${name} = {
        device = "/dev/disk/by-uuid/${luksPartitionUuid}";
        crypttabExtraOpts = ["tpm2-device=auto"];
      };
      swapDevices = [{device = mapped;}];
      boot.resumeDevice = mapped;
    })
  ];
}
