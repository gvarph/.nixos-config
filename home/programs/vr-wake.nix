# `vr-wake [--unlocked]`: wake the desktop and start its Steam Frame streaming
# session (devices/desktop/vr-session.nix). Everything goes through nas1, which
# is always on and shares the desktop's LAN, so it also works away from home.
{pkgs, ...}: let
  mac = "1c:86:0b:34:12:6d"; # enp38s0, the 2.5G NIC
  address = "10.0.1.58";
in {
  home.packages = [
    (pkgs.writeShellApplication {
      name = "vr-wake";
      text = ''
        desktop() {
          ssh -J nas1 -o BatchMode=yes -o ControlPath=none -o ConnectTimeout=5 \
            -o StrictHostKeyChecking=accept-new "$USER@${address}" "$@"
        }

        echo "Waking the desktop..."
        for _ in $(seq 24); do
          ssh nas1 wakeonlan -i 10.0.1.255 ${mac} >/dev/null
          if desktop true 2>/dev/null; then
            desktop vr-session "$@"
            exit
          fi
          sleep 5
        done
        echo "The desktop did not answer on ${address}." >&2
        exit 1
      '';
    })
  ];
}
