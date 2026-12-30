{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [inputs.look.homeModules.default];

  config = lib.mkIf (config.launcher == "look") {
    programs.lookapp = {
      enable = true;
      # nixpkgs' build, linked against our Mesa (see flake.nix), patched so
      # picking an app always launches it instead of raising a running window.
      # 0.7.6 has no setting for that (upstream main adds a Ctrl+N "new
      # instance" action, but Enter can't be bound to it: chords need a
      # modifier). Single-instance apps (Discord, Steam) still just raise
      # their own window. Alt+1..9 (running apps) keeps focusing. Built
      # locally now; --replace-fail breaks the build when an update moves the
      # code, so check upstream for a setting then.
      package = pkgs.lookapp.overrideAttrs (old: {
        postPatch =
          (old.postPatch or "")
          + ''
            substituteInPlace apps/linows/backend/src/launch.rs \
              --replace-fail '&& try_focus_existing(real_path)' \
                             '&& false && try_focus_existing(real_path)'
          '';
      });
      # Built-in preset; it is Catppuccin Mocha. catppuccin/nix has no Look module.
      theme = "catppuccin";
      settings = {
        # Look otherwise writes ~/.config/autostart/look.desktop pinned to a
        # store path. It is started by Hyprland via uwsm below instead.
        launch_at_login = false;
      };
    };

    # Keep the hotkey at its default (Alt+Space). On startup Look unbinds
    # ALT+space and binds its own toggle there via `hyprctl eval`;
    # `launcher_hotkey=none` would only unbind it and leave the key dead.
    # Binding it here too is safe: a config reload clears all binds first,
    # so the two never stack.
    wayland.windowManager.hyprland.extraLuaFiles.launcher = ''
      -- Launcher: Look (home/ui/wayland/launcher/look.nix)

      -- LOOK_MOTION_SCALE multiplies every Look animation duration
      -- (motion.rs; documented as a dev knob, honoured in release builds).
      -- 0.4 = 2.5x faster. It is read once at startup, so it is set on every
      -- command that may be the one starting Look; for a running instance
      -- the CLI only forwards the toggle over D-Bus.
      local look = "env LOOK_MOTION_SCALE=0.4 lookapp"

      hl.on("hyprland.start", function()
      	hl.exec_cmd("uwsm app -- " .. look .. " --hidden")
      end)

      -- `--toggle` talks to the running instance over D-Bus, and starts one
      -- if there is none.
      hl.bind("SUPER + R", hl.dsp.exec_cmd(look .. " --toggle"))
      hl.bind("ALT + SPACE", hl.dsp.exec_cmd(look .. " --toggle"))
      -- Clipboard history (text and images); Look records it itself.
      hl.bind("SUPER + V", hl.dsp.exec_cmd(look .. " clipboard"))

      -- Look animates its own fade/rise; without this Hyprland's layer fade
      -- (the `fade` speed in theme.lua) runs on top of it and dominates.
      hl.layer_rule({
      	name = "lookapp",
      	match = { namespace = "lookapp" },
      	no_anim = true,
      })
    '';
  };
}
