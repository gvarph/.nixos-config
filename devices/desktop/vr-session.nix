# Remote start of a Steam session for streaming to the Steam Frame.
#
# `vr-session` over SSH (or `vr-wake` from any host, see
# home/programs/vr-wake.nix) logs in to Hyprland without the greeter's password
# prompt, locks the screen and starts Steam and SteamVR. An ordinary boot
# still stops at tuigreet: autologin applies to a single greetd start, and only
# when /run/vr-session exists.
{
  config,
  lib,
  pkgs,
  username,
  ...
}: let
  flag = "/run/vr-session";
  runfile = "/run/greetd-vr.run";

  toml = pkgs.formats.toml {};
  inherit (config.services.greetd) settings;
  normalConfig = toml.generate "greetd.toml" settings;
  vrConfig = toml.generate "greetd-vr.toml" (lib.recursiveUpdate settings {
    general.runfile = runfile;
    initial_session = {
      command = "uwsm start hyprland-uwsm.desktop";
      user = username;
    };
  });

  greetdStart = pkgs.writeShellScript "greetd-start" ''
    if [ -e ${flag} ]; then
      # greetd skips initial_session when its runfile already exists.
      rm -f ${flag} ${runfile}
      exec ${lib.getExe config.services.greetd.package} --config ${vrConfig}
    fi
    exec ${lib.getExe config.services.greetd.package} --config ${normalConfig}
  '';

  # uwsm, steam and hyprlock come from the user's PATH, so they are the same
  # ones the normal session runs.
  vr-session = pkgs.writeShellApplication {
    name = "vr-session";
    runtimeInputs = [pkgs.systemd pkgs.procps pkgs.coreutils pkgs.gnugrep];
    text = ''
      lock=1
      case "''${1-}" in
        "") ;;
        --unlocked) lock=0 ;;
        *) echo "usage: vr-session [--unlocked]" >&2; exit 2 ;;
      esac

      session_ready() {
        systemctl --user is-active --quiet graphical-session.target &&
          systemctl --user show-environment | grep -q '^WAYLAND_DISPLAY='
      }

      if session_ready; then
        echo "Already logged in; using the running session."
      else
        # SSH answers before the greeter is up; let the boot finish first.
        timeout 90 systemctl is-system-running --wait >/dev/null || true
        echo "Logging in..."
        systemctl start vr-login.service
        for _ in $(seq 60); do
          session_ready && break
          sleep 1
        done
        session_ready || { echo "The session did not come up; see: journalctl -b -u greetd" >&2; exit 1; }

        if [ "$lock" = 1 ]; then
          uwsm app -t service -- hyprlock
          sleep 2
          pgrep -u "$UID" hyprlock >/dev/null ||
            echo "WARNING: the screen did not lock; the desktop is open to anyone at the PC." >&2
        fi
      fi

      # SteamVR (app 250820) has to be up before the headset asks for a VR game:
      # on Linux, launching one from the headset doesn't start it and the game
      # opens flat (https://wiki.nixos.org/wiki/Steam_Frame). A Steam that is
      # already running takes the URL over from the new process.
      if pgrep -u "$UID" -x vrserver >/dev/null; then
        echo "SteamVR is already running."
      else
        uwsm app -t service -- steam -silent steam://rungameid/250820
        echo "Steam and SteamVR are starting; connect from the headset in a minute."
      fi
    '';
  };
in {
  systemd.services.greetd.serviceConfig.ExecStart = lib.mkForce greetdStart;

  systemd.services.vr-login = {
    description = "Log ${username} in to the graphical session once, without the greeter";
    serviceConfig.Type = "oneshot";
    path = [config.systemd.package];
    script = ''
      # Restarting greetd ends whatever session it runs.
      if systemctl --user --machine=${username}@ is-active --quiet graphical-session.target; then
        echo "${username} already has a graphical session" >&2
        exit 1
      fi
      touch ${flag}
      systemctl restart greetd.service
    '';
  };

  # An SSH session can't answer a polkit prompt.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "vr-login.service" &&
          action.lookup("verb") == "start" &&
          subject.user == "${username}") {
        return polkit.Result.YES;
      }
    });
  '';

  environment.systemPackages = [vr-session];
}
