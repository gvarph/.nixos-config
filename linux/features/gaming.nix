# Gaming-related configuration (gamescope, gamemode, MangoHud).
# Currently imported only by the desktop host.
{pkgs, ...}: let
  # Steam launch-option helper: `gamescope-run <gamescope args> -- %command%`.
  # Fixes two things about running gamescope from Steam launch options:
  #  1. Steam LD_PRELOADs gameoverlayrenderer.so into everything it spawns,
  #     including gamescope itself; the overlay hooking gamescope's Vulkan
  #     present loop degrades frame pacing (lag after ~20 min). Strip it for
  #     gamescope, restore it for the game so the in-game overlay still works.
  #  2. Mesa's RADV builtin-shader cache has a flock self-deadlock when one
  #     process creates two Vulkan instances (hangs gamescope before its
  #     window appears; present in 26.1.5 and git main as of 2026-07).
  #     Disable the cache for gamescope only; the game keeps whatever the
  #     caller set (so `MESA_SHADER_CACHE_DISABLE=true gamescope-run ...`
  #     still propagates to games that need it themselves, like PoE).
  gamescope-run = pkgs.writeShellScriptBin "gamescope-run" ''
    args=() game=() seen=
    for a in "$@"; do
      if [ -n "$seen" ]; then game+=("$a")
      elif [ "$a" = "--" ]; then seen=1
      else args+=("$a"); fi
    done

    # Env to restore for the game: put back the caller's value, or unset the
    # var if the caller didn't have it (so the game never inherits the
    # gamescope-only overrides below). env(1) needs -u options before
    # VAR=VAL assignments, hence two arrays.
    unsets=() sets=()
    if [ -n "''${LD_PRELOAD+x}" ]; then
      sets+=("LD_PRELOAD=$LD_PRELOAD")
    else
      unsets+=(-u LD_PRELOAD)
    fi
    if [ -n "''${MESA_SHADER_CACHE_DISABLE+x}" ]; then
      sets+=("MESA_SHADER_CACHE_DISABLE=$MESA_SHADER_CACHE_DISABLE")
    else
      unsets+=(-u MESA_SHADER_CACHE_DISABLE)
    fi

    unset LD_PRELOAD
    export MESA_SHADER_CACHE_DISABLE=true

    if [ -n "$seen" ]; then
      exec gamescope "''${args[@]}" -- env "''${unsets[@]}" "''${sets[@]}" "''${game[@]}"
    else
      exec gamescope "''${args[@]}"
    fi
  '';
  # Steam launch-option helpers for PoE: `with-apt %command%` (PoE 1, Awakened
  # PoE Trade) and `with-ee2 %command%` (PoE 2, Exiled Exchange 2) run the
  # game with its trade overlay as a sidecar that lives and dies with it.
  #  - The overlay starts only once the actual game window exists (matching
  #    by the steam_app class — the Steam client window is also titled "Path
  #    of Exile", and APT started before the game has been seen to hold a
  #    stale keyboard map and inject wrong keys).
  #  - The overlay must not inherit Steam's library env: the ubuntu12
  #    runtime's libnss3 is too old for its Electron and crashes it on startup.
  #  - When the game exits, the overlay is killed.
  mkTradeSidecar = {
    name, # launcher command
    exe, # overlay executable (store path)
    appId, # Steam app id of the game
    # pgrep -f pattern for a running instance; the [x] keeps pgrep from
    # matching its own command line.
    pattern,
  }:
    pkgs.writeShellScriptBin name ''
      sidecar_job=
      # Skip the sidecar if an instance already runs (Electron enforces a
      # single instance anyway; don't adopt or kill one we didn't start).
      if ! pgrep -f '${pattern}' >/dev/null 2>&1; then
        # setsid: own process group, so the whole Electron tree can be killed
        # as a group when the game exits.
        ${pkgs.util-linux}/bin/setsid bash -c '
          for _ in $(seq 1 180); do
            ${pkgs.xdotool}/bin/xdotool search --class steam_app_${appId} >/dev/null 2>&1 && break
            sleep 1
          done
          exec env -u LD_LIBRARY_PATH -u LD_PRELOAD \
            ${exe}
        ' &
        sidecar_job=$!
      fi
      gamemoderun "$@"
      status=$?
      if [ -n "$sidecar_job" ]; then
        # APT ignores SIGTERM, so give it a short grace then SIGKILL the group.
        kill -TERM -- "-$sidecar_job" 2>/dev/null
        for _ in 1 2 3; do
          kill -0 "$sidecar_job" 2>/dev/null || break
          sleep 1
        done
        kill -KILL -- "-$sidecar_job" 2>/dev/null
      fi
      exit $status
    '';
  with-apt = mkTradeSidecar {
    name = "with-apt";
    exe = "${pkgs.awakened-poe-trade}/bin/awakened-poe-trade";
    appId = "238960";
    pattern = "awakened-poe-[t]rade-[0-9.]*-extracted/awakened-poe-trade";
  };
  with-ee2 = mkTradeSidecar {
    name = "with-ee2";
    exe = "${pkgs.exiled-exchange-2}/bin/exiled-exchange-2";
    appId = "2694490";
    pattern = "exiled-exchange-[2]-[0-9.]*-extracted/exiled-exchange-2";
  };
in {
  # APT bundles an EOL Electron and has no working alternative yet (see
  # overlays/awakened-poe-trade.nix). Bump the version here when nixpkgs does.
  nixpkgs.config.permittedInsecurePackages = ["awakened-poe-trade-3.30.103"];

  # Steam's gamescope micro-compositor session.
  # (Merges with the main programs.steam block in the host config.)
  programs.steam.gamescopeSession.enable = true;

  # Feral GameMode: system-level tuning (CPU governor, scheduling) while a
  # game runs. Activate per-game with `gamemoderun %command%` in Steam.
  # GPU performance-level forcing is intentionally left off: LACT owns the
  # GPU here, and amdgpu's "auto" mode already ramps to max under load.
  programs.gamemode.enable = true;

  # gamemode's polkit rule only grants the cpu-governor helper to members of
  # the "gamemode" group, so the user must be in it — otherwise the governor
  # change silently fails (polkit denies).
  users.users.gvarph.extraGroups = ["gamemode"];
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.policykit.exec" &&
          subject.user == "gvarph") {
        return polkit.Result.YES;
      }
    });
  '';

  environment.systemPackages = with pkgs; [
    gamescope
    gamescope-run
    gamescope-wsi # HDR won't work without this
    with-apt
    with-ee2
    mangohud # FPS/temp/usage overlay; run with `mangohud %command%`
    protonplus
  ];
}
